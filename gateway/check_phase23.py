"""Offline tests. Provider calls are intercepted. The real listener only handles free probes."""
from contextlib import closing
import json
import os
from pathlib import Path
import shutil
import socket
import sqlite3
import ssl
import subprocess
import sys
import tempfile
import time
import unittest

import httpx
from fastapi.testclient import TestClient

from . import test_app as fixture
from .app import JourneyContext, Query, create_app, messages, timeout_seconds
from .check_phase20 import context
from .probe_https import probe
from .serve_https import service_environment


def settings():
    return dict(MT_CHAT_URL="https://example.invalid/v1/chat/completions", MT_MODEL="fixture",
                MT_PROVIDER_KEY="fixture-only", MT_INPUT_USD="0.5", MT_OUTPUT_USD="2",
                MT_ACCOUNTS={"tester": dict(token=fixture.ALICE, calls=30, budget_micro_usd=50000)})


class Phase23(unittest.TestCase):
    def setUp(self):
        work = tempfile.TemporaryDirectory()
        self.addCleanup(work.cleanup)
        self.folder = Path(work.name)
        self.credential = self.folder / "cloud.json"
        self.credential.write_text(json.dumps(settings()), encoding="utf-8")
        self.db = self.folder / "ledger.sqlite3"
        self.env = dict(MT_CLOUD_FILE=str(self.credential), MT_DB=str(self.db))

    def client(self, handler):
        app = create_app(service_environment(self.env), transport=httpx.MockTransport(handler))
        return TestClient(app)

    def rows(self):
        with closing(sqlite3.connect(self.db)) as db:
            return db.execute("SELECT status,charge_nusd FROM calls ORDER BY rowid").fetchall()

    def test_reject_service_overrides(self):
        for change in ({"MT_DB": "bad"}, {"MT_MODE": "mock"}, {"MT_PROVIDER_KEY": ""}):
            self.credential.write_text(json.dumps(settings() | change), encoding="utf-8")
            with self.assertRaises(ValueError):
                service_environment(self.env)

    def test_optional_fast_profile(self):
        self.credential.write_text(json.dumps(settings() | {"MT_REASONING_EFFORT":"none","MT_THINKING":"disabled"}), encoding="utf8")
        def handler(req):
            fields = json.loads(req.content)
            self.assertEqual(fields["reasoning_effort"], "none")
            self.assertNotIn("thinking", fields)
            return fixture.cloud_reply()
        with self.client(handler) as c:
            self.assertEqual(fixture.query(c).status_code, 200)
        self.credential.write_text(json.dumps(settings() | {"MT_REASONING_EFFORT":"unknown"}), encoding="utf8")
        with self.assertRaises(ValueError):
            create_app(service_environment(self.env))

    def test_invite_choice_and_refusal_are_preserved(self):
        sample = context()
        sample["status"].update(nearby_people=[], conversation=[], engagement={}, stock_personal=1,
                                xp=0, with_player=False, recent_outcomes=["旅人拒绝结伴"], last_team="无结伴记录")
        sample["options"]["invite_survey"] = "先邀请旅人，再调查北门"
        sample["allowed"].append("invite_survey")
        ctx = JourneyContext.model_validate(sample)
        system, body = messages(ctx)
        payload = json.loads(body["content"])
        self.assertIn("invite_", system["content"])
        self.assertIn("尊重拒绝", system["content"])
        self.assertNotIn("stock_personal", payload["status"])
        for key in ("food", "xp", "with_player", "recent_outcomes", "last_team"):
            self.assertEqual(payload["status"][key], sample["status"][key])
        for key in ("allowed", "options", "memories", "traits", "goal"):
            self.assertEqual(payload[key], sample[key])
        decisions = iter(("invite_survey", "survey", "decline"))
        def provider(req):
            return fixture.cloud_reply({"action":next(decisions), "say":"我想往北门看看。"})
        with self.client(provider) as client:
            for choice in ("invite_survey", "survey", "decline"):
                res = fixture.query(client, actor_id="shi", request_id=choice, context=sample)
                self.assertEqual(res.json()["action"], choice)
        for ttl, expected in [(2, 2), (10, 8), (13, 11), (60, 11)]:
            query = Query(**(fixture.BOUND | dict(actor_id="shi", context=ctx, ttl=ttl)))
            self.assertEqual(timeout_seconds(query, True), expected)
            self.assertEqual(timeout_seconds(query, False), min(ttl, 8))

    def test_redacted_failures_preserve_accounting(self):
        secret = "private-dialogue"
        truncated = fixture.cloud_reply().json()
        truncated["choices"][0]["finish_reason"] = "length"
        cases = [
            ("upstream_auth", httpx.Response(403, text=secret)),
            ("upstream_rate", httpx.Response(429, text=secret)),
            ("upstream_http", httpx.Response(500, text=secret)),
            ("upstream_timeout", httpx.ReadTimeout(secret)),
            ("upstream_network", httpx.ConnectError(secret)),
            ("bad_response", httpx.Response(200, text=secret)),
            ("bad_usage", httpx.Response(200, json={"usage": {}})),
            ("model_truncated", httpx.Response(200, json=truncated)),
            ("model_action", fixture.cloud_reply(dict(action="invent", say="你好"))),
            ("model_format", fixture.cloud_reply({"bogus": secret})),
            ("model_text", fixture.cloud_reply(dict(action="assist", say="你好"+fixture.ALICE))),
        ]
        values = iter(cases)
        def provider(req):
            _, response = next(values)
            if isinstance(response, Exception):
                raise response
            return response
        with self.client(provider) as c, self.assertLogs("uvicorn.error", "WARNING") as logs:
            for code, _ in cases:
                response = fixture.query(c, request_id=code, context=dict(fixture.CONTEXT, message=secret))
                self.assertEqual(response.json()["code"], code)
                self.assertEqual(set(response.json()), {"code", "detail"})
                self.assertIn("code="+code+" ", logs.output[-1])
                for private in (secret, fixture.ALICE, "fixture-only", fixture.BOUND["world_id"]):
                    self.assertNotIn(private, logs.output[-1]+response.text)
        for (status, charge), (code, _) in zip(self.rows(), cases, strict=True):
            self.assertEqual(charge is not None, code.startswith("model_"))

    @unittest.skipUnless(shutil.which("openssl"), "OpenSSL required for local test certificate")
    def test_standalone_tls_service(self):
        cert, key = self.folder / "local.pem", self.folder / "private.pem"
        config = self.folder / "test.cnf"
        config.write_text("[req]\ndistinguished_name=dn\n[dn]\n", encoding="ascii")
        subprocess.run(["openssl", "req", "-newkey", "rsa:2048", "-x509", "-nodes", "-days", "1",
                        "-config", str(config), "-subj", "/CN=localhost", "-addext",
                        "subjectAltName=IP:127.0.0.1", "-keyout", str(key), "-out", str(cert)],
                       capture_output=True, check=True, timeout=20)
        with socket.socket() as sock:
            sock.bind(("127.0.0.1", 0))
            port = sock.getsockname()[1]
        env = {k: v for k, v in os.environ.items() if not k.startswith("MT_")}
        env.update(self.env, MT_TLS_CERT_FILE=str(cert), MT_TLS_KEY_FILE=str(key),
                   MT_PORT=str(port), MT_BIND="127.0.0.1")
        url = f"https://127.0.0.1:{port}"
        tls = ssl.create_default_context(cafile=str(cert))
        proc = subprocess.Popen([sys.executable, "-B", "-m", "gateway.serve_https"], env=env,
                                cwd=Path(__file__).resolve().parents[1], stdout=subprocess.PIPE,
                                stderr=subprocess.STDOUT)
        try:
            deadline = time.monotonic() + 10
            while True:
                try:
                    probe(url, fixture.ALICE, verify=tls)
                    break
                except httpx.ConnectError:
                    if proc.poll() is not None or time.monotonic() > deadline:
                        self.fail("TLS listener failed to start")
                    time.sleep(.1)
            with self.assertRaises(httpx.ConnectError):
                probe(url, fixture.ALICE)
            with self.assertRaises(httpx.HTTPStatusError) as err:
                probe(url, fixture.BOB, verify=tls)
            self.assertEqual(err.exception.response.status_code, 401)
            self.assertEqual(self.rows(), [])
        finally:
            proc.terminate()
            out, _ = proc.communicate(timeout=8)
        self.assertIn(b"code=auth", out)
        self.assertNotIn(fixture.ALICE.encode(), out)
        self.assertNotIn(fixture.BOB.encode(), out)
        self.assertNotIn(b"fixture-only", out)


if __name__ == "__main__":
    unittest.main()
