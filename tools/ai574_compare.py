"""Offline island prompt and gateway error checks. Requires gateway/requirements.txt."""
import argparse
import json
import logging
import os
from pathlib import Path
import subprocess
import sys
import tempfile

import httpx

from prompt_compare572 import ROOT, canonical, normalize, run_godot

sys.path.insert(0, str(ROOT))
os.environ.update(MT_MODE="mock", MT_MOCK_DELAY_MS="0")
from gateway import app, test_app


def field_examples(engine, game):
    with tempfile.TemporaryDirectory(prefix="mt574-island-") as folder:
        path = Path(folder) / "examples.json"
        args = [engine, "--headless", "--path", game, "--log-file", Path(folder) / "game.log",
                "--script", ROOT / "tools/ai574.gd", "--", path.as_posix()]
        proc = subprocess.run(args, capture_output=True, timeout=90, encoding="utf-8", errors="replace")
        if proc.returncode or "ERROR:" in proc.stderr or " failures=0" not in proc.stdout:
            raise SystemExit(proc.stdout + proc.stderr)
        print(proc.stdout.strip().splitlines()[-1])
        return json.loads(path.read_text(encoding="utf-8"))


def compare(engine, examples, suite):
    direct = run_godot(engine, {"prompts": examples, "contexts": {}, "replies": []})
    suite.assertEqual(len(examples), 4)
    expected = {}
    for actor, example, pair in zip(("lian", "wan", "xiu", "yan"), examples, direct["messages"], strict=True):
        parsed = app.JourneyContext(**example)
        before = canonical(parsed.status)
        suite.assertEqual(canonical(normalize(app.messages(parsed))), canonical(normalize(pair)))
        suite.assertEqual(before, canonical(parsed.status))
        expected[actor] = normalize(pair)
    print("PASS all four island prompts match between direct and gateway codecs, including current route examples.")

    seen = []

    def provider(request):
        seen.append(normalize(json.loads(request.content)["messages"]))
        return test_app.cloud_reply(dict(goal="试着运盐", amount=1, decision="start", metric="sale",
                                         reason="供给盐栈", steps=["rest", "salt", "sell"]))

    with suite.fixture(provider) as client:
        for actor, example in zip(expected, examples, strict=True):
            response = test_app.query(client, actor_id=actor, context=example, request_id=f"plan-{actor}")
            suite.assertEqual(response.status_code, 200)
            suite.assertEqual(response.json()["steps"], ["rest", "salt", "sell"])
            suite.assertEqual(canonical(seen[-1]), canonical(expected[actor]))
    suite.assertEqual(len(seen), 4)
    print("PASS all four examples pass the gateway route, use the same model messages and yield separate receipts.")


def errors(suite):
    private = "never-return-this"
    cases = [
        (429, "57", "upstream_rate", "57"),
        (429, private, "upstream_rate", None),
        (503, "12", "upstream_http", None),
        (401, "11", "upstream_auth", None),
        (200, "10", "bad_usage", None),
        (None, "", "upstream_network", None),
    ]
    seen = []

    def provider(_):
        status, delay = cases[len(seen)][:2]
        seen.append(status)
        if status is None:
            raise httpx.ConnectError(private)
        return httpx.Response(status, headers={"Retry-After": delay, "X-Provider-Private": private},
                              json={"error": private})

    with suite.fixture(provider) as client:
        for i, (status, _, code, after) in enumerate(cases):
            request_id = f"error-{i}"
            result = test_app.query(client, request_id=request_id)
            suite.assertEqual(result.status_code, 502)
            suite.assertEqual(result.json()["code"], code)
            suite.assertEqual(result.headers.get("X-Mountain-Upstream"), str(status) if status else None)
            suite.assertEqual(result.headers.get("Retry-After"), after)
            suite.assertNotIn(private, result.text + str(result.headers))
            duplicate = test_app.query(client, request_id=request_id)
            suite.assertEqual(duplicate.status_code, 409)
            suite.assertNotIn("X-Mountain-Upstream", duplicate.headers)
            suite.assertEqual(duplicate.headers["X-Mountain-Left"], result.headers["X-Mountain-Left"])
            suite.assertEqual(len(seen), i + 1)
    print("PASS six private provider failures, six duplicate IDs rejected without upstream replay or extra debit.")
    print("PASS gateway exposes only numeric upstream status and allowed Retry-After seconds. No network provider.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", type=Path, required=True)
    parser.add_argument("--game", type=Path, default=ROOT / "game", help="Imported game folder for field samples")
    args = parser.parse_args()
    engine = args.godot.resolve(strict=True)
    samples = field_examples(engine, args.game.resolve(strict=True))
    logging.getLogger("uvicorn.error").setLevel(logging.ERROR)
    fixture = test_app.GatewayTests()
    fixture.setUp()
    try:
        compare(engine, samples, fixture)
        errors(fixture)
    finally:
        fixture.doCleanups()
