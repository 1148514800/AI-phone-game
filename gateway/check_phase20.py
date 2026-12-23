"""Tests with local TLS and intercepted upstream traffic. Never contact a provider."""
import json
import os
from pathlib import Path
import shutil
import socket
import ssl
import subprocess
import tempfile
import threading
import time
import unittest

import httpx
import uvicorn
from fastapi.testclient import TestClient

from .app import CAST, create_app
from .serve_https import configuration
from . import test_app as fixtures


def context():
    return dict(trigger="journey", protocol=2, name="石遥", traits="熟路的采集者", goal="为驿站带回草药",
                status=dict(food=1, gear="短斧", near_danger=False, bonds={"mi": 2}),
                memories=["上次弥朔在西桥救我"], options={"forage": "与园艺师结伴去西桥", "survey": "调查北门"},
                allowed=["decline", "forage", "survey"])


class Journeys(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.folder = Path(temp.name)
        self.mock = {"MT_DB": str(self.folder / "example.sqlite3")}
        self.config = dict(self.mock, MT_MODE="cloud", MT_PROVIDER_KEY="fixture-only",
                           MT_CHAT_URL="https://example.invalid/v1/chat/completions",
                           MT_ACCOUNTS=json.dumps({"tester": dict(token=fixtures.ALICE, calls=4,
                                                                  budget_micro_usd=30000)}),
                           MT_INPUT_USD="0.5", MT_OUTPUT_USD="2", MT_MODEL="provider/model-a",
                           MT_JSON_OBJECT="0", MT_OUTPUT_FIELD="max_completion_tokens")

    def test_provider_fields_context_and_binding(self):
        def handler(req):
            payload = json.loads(req.content)
            self.assertNotIn("response_format", payload)
            self.assertNotIn("thinking", payload)
            self.assertNotIn("max_tokens", payload)
            self.assertEqual(payload["max_completion_tokens"], 240)
            self.assertEqual(json.loads(payload["messages"][1]["content"]), context())
            self.assertNotIn("夏芒", payload["messages"][0]["content"])
            return fixtures.cloud_reply({"action": "forage", "say": "弥朔熟悉草药，我去找她结伴。"})
        with TestClient(create_app(self.config, transport=httpx.MockTransport(handler))) as client:
            data = fixtures.query(client, actor_id="shi", context=context()).json()
            self.assertEqual(data["actor_id"], "shi")
            self.assertEqual(data["action"], "forage")
            self.assertEqual(data["receipt"]["model"], self.config["MT_MODEL"])

    def test_forged_actor_or_plan_never_billed(self):
        bad = [dict(name="夏芒"), dict(protocol=1), dict(allowed=["forage","survey"]),
               dict(allowed=["decline","forage","survey","pay"]),
               dict(options={"decline": "move", "survey": "report"}),
               dict(allowed=["decline","<script>"], options={"<script>":"foo"}),
               dict(trigger="event"), dict(extra="model override")]
        stub = httpx.MockTransport(lambda _: self.fail("bad binding reached upstream"))
        with TestClient(create_app(self.config, transport=stub)) as c:
            for changed in bad:
                response = fixtures.query(c, actor_id="shi", context={**context(), **changed})
                self.assertEqual(response.status_code, 422, changed)
            self.assertEqual(fixtures.query(c, actor_id="stranger", context=context()).status_code, 422)

    def test_unavailable_response_and_refusal(self):
        actions = iter(["garden", "decline"])
        stub = httpx.MockTransport(lambda _: fixtures.cloud_reply({"action": next(actions), "say": "今天别赶路。"}))
        with TestClient(create_app(self.config, transport=stub)) as c:
            self.assertEqual(fixtures.query(c, actor_id="shi", context=context()).status_code, 502)
            result = fixtures.query(c, actor_id="shi", context=context(), request_id="refusal")
            self.assertEqual(result.json()["action"], "decline")

    def test_no_secrets_or_config_injection(self):
        for kw in (dict(MT_OUTPUT_FIELD="messages"), dict(MT_JSON_OBJECT="x"),
                   dict(MT_MODEL="fixture-only"), dict(MT_MODEL=fixtures.ALICE)):
            with self.assertRaises(ValueError):
                create_app(self.config | kw)

    def test_mock_public_bind_refused(self):
        with self.assertRaisesRegex(ValueError, "loopback"):
            configuration({"MT_BIND": "0.0.0.0"})

    @unittest.skipUnless(shutil.which("openssl"), "OpenSSL executable unavailable")
    def test_tls_authenticated_loopback(self):
        cert = str(self.folder / "local-chain.pem")
        key = str(self.folder / "local-key.pem")
        settings = self.folder / "test.cnf"
        settings.write_text("[req]\ndistinguished_name=dn\n[dn]\n", encoding="ascii")
        subprocess.run(["openssl", "req", "-newkey", "rsa:2048", "-x509", "-nodes", "-days", "1",
                        "-config", str(settings), "-subj", "/CN=localhost", "-addext", "subjectAltName=DNS:localhost,IP:127.0.0.1",
                        "-keyout", key, "-out", cert], capture_output=True, check=True, timeout=20)
        conf = configuration(dict(self.mock, MT_TLS_CERT_FILE=cert, MT_TLS_KEY_FILE=key))
        with socket.socket() as sock:
            sock.bind(("127.0.0.1", 0))
            url = f"https://127.0.0.1:{sock.getsockname()[1]}"
            server = uvicorn.Server(conf)
            thread = threading.Thread(target=server.run, kwargs={"sockets": [sock]}, daemon=True)
            thread.start()
            try:
                end = time.monotonic() + 5
                while not server.started and time.monotonic() < end:
                    time.sleep(0.05)
                self.assertTrue(server.started)
                with httpx.Client(verify=ssl.create_default_context(cafile=cert), trust_env=False,
                                  base_url=url, timeout=5) as client:
                    self.assertEqual(client.get("/v1/status").status_code, 401)
                    h = {"Authorization": "Bearer mountain-local", "x-mountain-nonce": "af" * 12}
                    info = client.get("/v1/status", headers=h).json()
                    self.assertEqual(info["mode"], "mock")
                    self.assertCountEqual(info["journey"], CAST.keys())
                    data = fixtures.query(client, "mountain-local", actor_id="shi", context=context()).json()
                    self.assertIn(data["action"], context()["allowed"])
                    self.assertNotIn("receipt", data)
                if os.environ.get("MT_TLS_GODOT_TEST") == "1":
                    root = Path(__file__).resolve().parents[1]
                    engine = root / "tmp/android/engine/Godot_v4.5.1-stable_win64_console.exe"
                    result = subprocess.run([engine, "--headless", "--path", "game",
                                             "--script", "tests/cloud20_tls.gd", "--",
                                             str(sock.getsockname()[1]), cert], cwd=root, timeout=25,
                                            env={k: os.environ[k] for k in os.environ if not k.startswith("MT_")},
                                            capture_output=True)
                    output = (result.stdout + result.stderr).decode("utf8", "replace")
                    print(output, flush=True)
                    self.assertEqual(result.returncode, 0)
                    self.assertIn("PASS Godot HTTPS", output)
            finally:
                server.should_exit = True
                thread.join(5)
                self.assertFalse(thread.is_alive())
