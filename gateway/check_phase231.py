"""Phase 2.3.1. Intercept every upstream call, including official-host fixtures."""
import asyncio
from concurrent.futures import ThreadPoolExecutor
from contextlib import closing
import json
from pathlib import Path
import sqlite3
import tempfile
import threading
import unittest

import httpx
from fastapi.testclient import TestClient

from . import test_app as fixture
from .app import CAST, JourneyContext, create_app, messages
from .check_phase20 import context
from .check_phase23 import settings


def trip(actor="shi"):
    data = context()
    data["name"] = CAST[actor]
    data["kind"] = "plan"
    data["status"].update(traveller={"task": "西桥采药", "unaccompanied": True},
                          food=0, stock_personal=0, with_player=False,
                          recent_outcomes=["旅人拒绝结伴"])
    data["options"].update(invite_forage="先当面邀旅人，再与园艺师结伴去西桥；被拒仍可独行",
                           invite_survey="只在北门安全时才邀旅人")
    data["allowed"].extend(["invite_forage", "invite_survey"])
    return data


class Phase231(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.db = Path(temp.name, "ledger.db")
        self.cfg = settings()
        self.cfg.update(MT_MODE="cloud", MT_DB=str(self.db), MT_MODEL="deepseek-flash",
                        MT_CHAT_URL="https://api.deepseek.com/chat/completions",
                        MT_ACCOUNTS=json.dumps(self.cfg["MT_ACCOUNTS"]))

    def client(self, provider, **updates):
        return TestClient(create_app(self.cfg | updates, transport=httpx.MockTransport(provider)))

    def test_official_default_and_explicit_dual_controls(self):
        def provider(request):
            fields = json.loads(request.content)
            self.assertEqual(fields["model"], "deepseek-flash")
            self.assertEqual(fields["thinking"], {"type": "disabled"})
            self.assertEqual(fields["reasoning_effort"], "low")
            self.assertEqual(fields["response_format"], {"type": "json_object"})
            return fixture.cloud_reply()

        explicit = dict(MT_CHAT_URL="https://api.deepseek.com/v1/chat/completions",
                        MT_THINKING="disabled", MT_REASONING_EFFORT="low")
        for index, updates in enumerate([{}, explicit]):
            with self.client(provider, **updates) as client:
                result = fixture.query(client, request_id=str(index))
                self.assertEqual(result.status_code, 200)

    def test_compatible_host_keeps_effort_precedence(self):
        def provider(request):
            fields = json.loads(request.content)
            self.assertEqual(fields["reasoning_effort"], "low")
            self.assertNotIn("thinking", fields)
            return fixture.cloud_reply()

        with self.client(provider, MT_THINKING="disabled", MT_REASONING_EFFORT="low",
                         MT_CHAT_URL="https://api.deepseek.com.example.invalid/chat/completions") as client:
            self.assertEqual(fixture.query(client).status_code, 200)

    def test_shared_task_preserves_choices_and_conditions(self):
        data = trip()
        ctx = JourneyContext.model_validate(data)
        system, user = messages(ctx)
        sent = json.loads(user["content"])
        self.assertIn("traveller.task", system["content"])
        self.assertIn("尊重拒绝", system["content"])
        self.assertIn("独行", system["content"])
        self.assertEqual(sent["allowed"], data["allowed"])
        self.assertEqual(sent["options"].keys(), data["options"].keys())
        self.assertEqual(sent["options"]["invite_survey"], data["options"]["invite_survey"])
        self.assertLess(len(sent["options"]["invite_forage"]), len(data["options"]["invite_forage"]))
        self.assertEqual(ctx.options, data["options"])
        for key in ("traveller", "food", "with_player", "recent_outcomes"):
            self.assertEqual(sent["status"][key], data["status"][key])
        decisions = iter(["invite_forage", "forage", "decline", "invite_other"])

        def provider(_):
            return fixture.cloud_reply({"action": next(decisions), "say": "我想去西桥。"})

        with self.client(provider) as client:
            for action in ("invite_forage", "forage", "decline"):
                result = fixture.query(client, request_id=action, actor_id="shi", context=data)
                self.assertEqual(result.json()["action"], action)
            invalid = fixture.query(client, request_id="bad", actor_id="shi", context=data)
            self.assertEqual(invalid.json()["code"], "model_action")

    def test_two_distinct_journeys_busy_before_charge(self):
        entered = threading.Event()
        release = threading.Event()

        async def provider(_):
            entered.set()
            while not release.is_set():
                await asyncio.sleep(.01)
            return fixture.cloud_reply({"action": "decline", "say": "今天想休息。"})

        with self.client(provider) as client, ThreadPoolExecutor(2) as pool:
            def plan(actor, request_id):
                return fixture.query(client, request_id=request_id, actor_id=actor,
                                     context=trip(actor), ttl=13)

            try:
                first = pool.submit(plan, "shi", "1")
                self.assertTrue(entered.wait(5))
                self.assertEqual(plan("shi", "2").json()["code"], "busy")
                entered.clear()
                second = pool.submit(plan, "mi", "3")
                self.assertTrue(entered.wait(5))
                self.assertEqual(plan("wu", "4").json()["code"], "busy")
            finally:
                release.set()
            for result in (first.result(), second.result()):
                self.assertEqual(result.json()["action"], "decline")
        with closing(sqlite3.connect(self.db)) as db:
            self.assertEqual(db.execute("SELECT request_id,status FROM calls ORDER BY request_id").fetchall(),
                             [("1", "ok"), ("3", "ok")])


if __name__ == "__main__":
    unittest.main()
