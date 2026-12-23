"""Offline-only API fixtures. All upstream requests are intercepted by MockTransport."""
import json
from pathlib import Path
import sqlite3
import tempfile
import unittest

import httpx
from fastapi.testclient import TestClient

from .app import CAST, create_app
from .check_phase20 import context
from . import test_app as fixture


class Decisions(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.path = Path(temp.name) / "guard.sqlite3"
        self.accounts = {
            "a": dict(token=fixture.ALICE, calls=30, budget_micro_usd=30000),
            "b": dict(token=fixture.BOB, calls=30, budget_micro_usd=30000, profile="light"),
        }
        self.profile = dict(model="provider/mini", input_usd="0.00003", output_usd="0.0002")
        self.cfg = dict(MT_MODE="cloud", MT_DB=str(self.path),
                        MT_CHAT_URL="https://example.invalid/v1/chat/completions",
                        MT_MODEL="provider/default", MT_PROVIDER_KEY="fixture-only",
                        MT_INPUT_USD="1", MT_OUTPUT_USD="2",
                        MT_ACCOUNTS=json.dumps(self.accounts),
                        MT_PROFILES=json.dumps({"light": self.profile}))

    def logs(self):
        with sqlite3.connect(self.path) as db:
            rows = list(db.execute("select account,model,charge_nusd,status from calls order by rowid"))
        db.close()
        return rows

    def no_upstream(self, _):
        self.fail("Invalid request should stop before billing")

    def test_personal_dialogue_and_compatibility(self):
        messages = []
        def provider(request):
            payload = json.loads(request.content)
            messages.append(json.loads(payload["messages"][1]["content"]))
            self.assertIn("talk", payload["messages"][0]["content"])
            return fixture.cloud_reply({"action": "talk", "say": "上回你帮我挡过一箭，我记得。"})
        with TestClient(create_app(self.cfg, transport=httpx.MockTransport(provider))) as client:
            for actor, who in CAST.items():
                speech = dict(context(), name=who, kind="chat", message="还记得上次的事吗？",
                              options={"talk": "说说记得的事，保持当前计划"}, allowed=["talk", "decline"])
                result = fixture.query(client, actor_id=actor, request_id=actor, context=speech)
                self.assertEqual(result.status_code, 200)
                self.assertEqual(messages[-1], speech)
                self.assertEqual(result.json()["action"], "talk")
                self.assertEqual(result.json()["actor_id"], actor)
        self.assertEqual(len(self.logs()), len(CAST))
        self.assertNotIn("上回你帮我", str(self.logs()))

    def test_field_selection_or_decline(self):
        entries = iter(["aid", "decline", "unauthorized"])
        def provider(request):
            payload = json.loads(request.content)
            self.assertIn("途中", payload["messages"][0]["content"])
            ctx = json.loads(payload["messages"][1]["content"])
            self.assertEqual(ctx["kind"], "field")
            return fixture.cloud_reply({"action": next(entries), "say": "前方有危险，让我来支援吧。"})
        data = dict(context(), kind="field", status={"danger": True, "mate": "mi"},
                    options={"aid": "护送弥朔", "camp": "退回火塘"}, allowed=["aid", "camp", "decline"])
        with TestClient(create_app(self.cfg, transport=httpx.MockTransport(provider))) as client:
            for n, expected in enumerate(["aid", "decline", None]):
                result = fixture.query(client, actor_id="shi", request_id=str(n), context=data)
                self.assertEqual(result.status_code, 200 if expected else 502)
                self.assertEqual(result.json().get("action"), expected)
        self.assertEqual([row[3] for row in self.logs()], ["ok", "ok", "invalid"])

    def test_invalid_options_and_inputs_never_billed(self):
        bad = [
            dict(kind="chat", message="还记得吗？"),
            dict(kind="field", message="迁移计划"),
            dict(kind="chat", message="  ", allowed=["talk","decline"], options={"talk":"问候"}),
            dict(kind="field", allowed=["talk","decline"], options={"talk":"问候"}),
            dict(kind="other"),
            dict(kind="chat", message="太长"*300, allowed=["talk","decline"], options={"talk":"问候"}),
            dict(kind="plan", model="provider/mini"),
            dict(kind="field", name="弥朔"),
        ]
        with TestClient(create_app(self.cfg, transport=httpx.MockTransport(self.no_upstream))) as client:
            for update in bad:
                self.assertEqual(fixture.query(client, actor_id="shi",
                                              context={**context(), **update}).status_code, 422)
            self.assertEqual(fixture.query(client, actor_id="wu", context=dict(
                trigger="event", protocol=2, allowed=["hold"])).status_code, 422)
        self.assertEqual(self.logs(), [])

    def test_game_token_binds_model_and_ledger_rate(self):
        upstream = []
        def provider(request):
            upstream.append(json.loads(request.content)["model"])
            return fixture.cloud_reply({"action": "forage", "say": "还有口粮，我想去西桥。"})
        with TestClient(create_app(self.cfg, transport=httpx.MockTransport(provider))) as client:
            for token, model, charge in [(fixture.ALICE, "provider/default", 420000),
                                         (fixture.BOB, "provider/mini", 360)]:
                headers = {"authorization": "Bearer "+token, "x-mountain-nonce": "ad"*12}
                hello = client.get("/v1/status", headers=headers).json()
                self.assertEqual(hello["model"], model)
                self.assertEqual(hello["journey_kinds"], ["plan","field","chat"])
                self.assertNotIn(token, json.dumps(hello))
                reply = fixture.query(client, token, actor_id="shi", context=context()).json()
                self.assertEqual(upstream[-1], model)
                self.assertEqual(reply["receipt"]["model"], model)
                self.assertEqual(reply["receipt"]["charge_nusd"], charge)
                self.assertEqual(self.logs()[-1][1:], (model, charge, "ok"))

    def test_invalid_model_profiles(self):
        for profile in (dict(model=fixture.ALICE), dict(model="fixture-only"), dict(input_usd="-1"),
                        dict(model="invalid url"), dict(unknown=1)):
            with self.assertRaises(ValueError):
                create_app(self.cfg | {"MT_PROFILES": json.dumps({"light": {**self.profile, **profile}})})
        with self.assertRaises(ValueError):
            create_app(self.cfg | {"MT_PROFILES": "{}"})

    def test_timeout_not_mistaken_for_accepted_choice(self):
        def drop(request):
            raise httpx.ReadTimeout("intercepted", request=request)
        with TestClient(create_app(self.cfg, transport=httpx.MockTransport(drop))) as client:
            response = fixture.query(client, actor_id="shi", context=context())
            self.assertEqual(response.status_code, 504)
            self.assertNotIn("receipt", response.json())
            self.assertEqual(self.logs(), [("a", "provider/default", None, "timeout")])
