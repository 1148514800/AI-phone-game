"""All cloud tests intercept HTTP on the server side. No billable calls."""
import asyncio
from concurrent.futures import ThreadPoolExecutor
import json
from pathlib import Path
import socket
import sqlite3
import tempfile
import threading
import unittest

import httpx
import uvicorn
from fastapi.testclient import TestClient

if __package__:
    from .app import create_app
else:
    from app import create_app


ALICE = "fixture-token-for-user-A-not-a-real-token"
BOB = "fixture-token-for-user-B-not-a-real-token"
BOUND = dict(world_id="w1", save_epoch="e1", actor_id="xia", request_id="r1",
             plan_id="p1", ttl=5, version=2)
CONTEXT = dict(goal="查明缺水原因", status={"danger": False}, memories=["看过水印"],
               agreement="署名共享", message="帮我看一下机关", allowed=["assist", "follow", "decline"])


def query(client, token=ALICE, **changes):
    return client.post("/v1/plan", headers={"Authorization": f"Bearer {token}"},
                       json={**BOUND, "context": CONTEXT, **changes})


def cloud_reply(proposal=None):
    content = {"action": "assist", "say": "我想先看看阀门上的水印。"} if proposal is None else proposal
    return httpx.Response(200, json={
        "usage": {"prompt_tokens": 300, "completion_tokens": 60, "prompt_cache_hit_tokens": 80,
                  "completion_tokens_details": {"reasoning_tokens": 10}, "total_tokens": 360},
        "choices": [{"message": {"content": json.dumps(content)}, "finish_reason": "stop"}],
    })


class GatewayTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.path = str(Path(temp.name, "costs.db"))
        self.mock = {"MT_DB": self.path}
        self.accounts = {
            "a": dict(token=ALICE, calls=100, budget_micro_usd=30000),
            "b": dict(token=BOB, calls=1, budget_micro_usd=30000),
        }
        self.cloud = dict(self.mock, MT_MODE="cloud", MT_PROVIDER_KEY="fake-key",
                          MT_CHAT_URL="https://api.deepseek.com/chat/completions",
                          MT_MODEL="fixture", MT_INPUT_USD="0.5", MT_CACHED_USD="0.1",
                          MT_OUTPUT_USD="2", MT_ACCOUNTS=json.dumps(self.accounts))

    def fixture(self, handler=None):
        if handler is None:
            handler = lambda _: cloud_reply()
        return TestClient(create_app(self.cloud, transport=httpx.MockTransport(handler)))

    def rows(self):
        db = sqlite3.connect(self.path)
        db.row_factory = sqlite3.Row
        try:
            return db.execute("SELECT * FROM calls ORDER BY rowid").fetchall()
        finally:
            db.close()

    def test_mock_actions_and_binding(self):
        with TestClient(create_app(self.mock)) as client:
            for i, (message, action) in enumerate([("跟我走", "follow"), ("守住这里", "hold"),
                                                   ("扶我", "rescue"), ("撤退", "retreat"),
                                                   ("帮忙", "assist"), ("送钱", "decline")]):
                ctx = dict(message=message, allowed=["follow", "hold", "rescue", "retreat", "assist", "decline"])
                r = query(client, "mountain-local", context=ctx, request_id=str(i))
                self.assertEqual(r.status_code, 200, r.text)
                data = r.json()
                self.assertTrue(0 < len(data.pop("say")) <= 80)
                self.assertEqual(data, {**BOUND, "request_id": str(i), "action": action, "source": "mock"})
        self.assertTrue(all(r["charge_nusd"] == 0 for r in self.rows()))

    def test_auth_and_validation_before_charge(self):
        with self.fixture() as c:
            self.assertEqual(query(c, "mountain-local").status_code, 401)
            for changes in ({"ttl": 0}, {"version": -1}, {"foo": "bar"}, {"request_id": ""},
                            {"context": {"allowed": ["add_item"]}}, {"context": {"allowed": []}},
                            {"context": dict(CONTEXT, message="a" * 513)}):
                self.assertEqual(query(c, **changes).status_code, 422)
            r = query(c, context=dict(CONTEXT, memories=["a" * 17000]))
            self.assertEqual(r.status_code, 413)
        self.assertEqual(self.rows(), [])

    def test_cloud_contract_and_usage(self):
        def upstream(req):
            self.assertEqual(req.headers["authorization"], "Bearer fake-key")
            self.assertEqual(self.rows()[0]["status"], "reserved")
            sent = json.loads(req.content)
            self.assertEqual(sent["thinking"]["type"], "disabled")
            self.assertEqual(sent["response_format"]["type"], "json_object")
            self.assertEqual(json.loads(sent["messages"][1]["content"]), CONTEXT)
            return cloud_reply()

        with self.fixture(upstream) as c:
            r = query(c)
            self.assertEqual(r.status_code, 200, r.text)
            self.assertEqual(r.json(), dict(BOUND, source="cloud", action="assist", say="我想先看看阀门上的水印。"))
        row = self.rows()[0]
        self.assertEqual((row["prompt"], row["cached"], row["completion"], row["reasoning"]), (300, 80, 60, 10))
        self.assertEqual(row["charge_nusd"], 220 * 500 + 80 * 100 + 60 * 2000)
        self.assertGreater(row["reserve_nusd"], row["charge_nusd"])
        self.assertNotIn(ALICE, str(list(row)))
        self.assertNotIn(CONTEXT["message"], str(list(row)))

    def test_invalid_model_output_is_charged_but_never_executed(self):
        proposals = [
            {"action": "retreat", "say": "我们先回去。"},
            {"action": "add_item", "say": "我想回去。"},
            {"action": "follow", "say": "我想说我已经交付了。"},
            {"action": "follow", "say": "我想回去。", "inventory": {"coin": 99}},
            {"action": "follow", "say": "完成交接"},
            {"action": "assist", "say": "我来[url]点击"},
            {"action": "follow", "say": "我想" + "去" * 79},
            {},
        ]
        replies = iter(proposals)
        with self.fixture(lambda _: cloud_reply(next(replies))) as c:
            for i in range(len(proposals)):
                r = query(c, request_id=str(i))
                self.assertEqual(r.status_code, 502, r.text)
                self.assertEqual(r.json()["detail"], "invalid")
        self.assertTrue(all(row["charge_nusd"] > 0 for row in self.rows()))

    def test_duplicate_account_limit_and_restart(self):
        with self.fixture() as c:
            self.assertEqual(query(c).status_code, 200)
            self.assertEqual(query(c, BOB).status_code, 200)
        self.accounts["b"]["token"] = BOB + "-rotated"
        self.cloud["MT_ACCOUNTS"] = json.dumps(self.accounts)
        with self.fixture() as c:
            self.assertEqual(query(c, save_epoch="e2").status_code, 409)
            self.assertEqual(query(c, BOB + "-rotated", request_id="r2").status_code, 429)
            self.assertEqual(query(c, request_id="r2").status_code, 200)
        self.assertEqual(len(self.rows()), 3)

    def test_timeout_and_unknown_usage_preserve_budget(self):
        errors = [httpx.ReadTimeout("fixture timeout"), httpx.Response(503),
                  httpx.Response(200, json={"usage": {}}), httpx.Response(200, json={"usage": {
                      "prompt_tokens": 100, "completion_tokens": -1}})]

        def upstream(_):
            r = errors.pop(0)
            if isinstance(r, Exception):
                raise r
            return r

        with self.fixture(upstream) as c:
            for i, status in enumerate([504, 502, 502, 502]):
                self.assertEqual(query(c, request_id=str(i)).status_code, status)
        self.assertTrue(all(not r["charge_nusd"] and r["reserve_nusd"] > 0 for r in self.rows()))
        self.accounts["a"]["budget_micro_usd"] = self.rows()[0]["reserve_nusd"] // 1000 * 2
        self.cloud["MT_ACCOUNTS"] = json.dumps(self.accounts)
        with self.fixture() as c:
            self.assertEqual(query(c, request_id="r2").status_code, 429)
        self.assertEqual(len(self.rows()), 4)

    def test_world_actor_and_account_concurrency(self):
        occupied = threading.Event()
        release = threading.Event()

        async def upstream(_):
            occupied.set()
            while not release.is_set():
                await asyncio.sleep(.01)
            return cloud_reply()

        with self.fixture(upstream) as c, ThreadPoolExecutor(2) as pool:
            first = pool.submit(query, c)
            try:
                self.assertTrue(occupied.wait(2))
                self.assertEqual(query(c, request_id="r2").status_code, 409)
                occupied.clear()
                second = pool.submit(query, c, request_id="r3", actor_id="y")
                self.assertTrue(occupied.wait(2))
                self.assertEqual(query(c, request_id="r4", actor_id="z").status_code, 409)
            finally:
                release.set()
            self.assertEqual(first.result().status_code, 200)
            self.assertEqual(second.result().status_code, 200)
        self.assertEqual(len(self.rows()), 2)

    def test_cloud_disabled_without_config(self):
        with self.assertRaises(KeyError):
            create_app({"MT_MODE": "cloud"})
        with self.assertRaises(ValueError):
            create_app(dict(self.cloud, MT_CHAT_URL="http://example.org"))
        with self.assertRaises(ValueError):
            create_app(dict(self.cloud, MT_ACCOUNTS=self.cloud["MT_ACCOUNTS"].replace(ALICE, BOB)))

    def test_budget_reserved_before_simultaneous_dispatch(self):
        occupied = threading.Event()
        release = threading.Event()

        async def upstream(_):
            occupied.set()
            while not release.is_set():
                await asyncio.sleep(.01)
            return cloud_reply()

        # One active reservation fits, two would exceed 2,000 micro USD.
        self.accounts["a"]["budget_micro_usd"] = 2000
        self.cloud["MT_ACCOUNTS"] = json.dumps(self.accounts)
        with self.fixture(upstream) as c, ThreadPoolExecutor(1) as pool:
            first = pool.submit(query, c)
            try:
                self.assertTrue(occupied.wait(2))
                self.assertEqual(query(c, world_id="w2", request_id="r2").status_code, 429)
            finally:
                release.set()
            self.assertEqual(first.result().status_code, 200)
            self.assertEqual(query(c, request_id="r2").status_code, 200)
        self.assertEqual(len(self.rows()), 2)

    def test_uvicorn_loopback_mock(self):
        async def exercise():
            with socket.socket() as sock:
                sock.bind(("127.0.0.1", 0))
                config = uvicorn.Config(create_app(self.mock), log_level="error")
                server = uvicorn.Server(config)
                task = asyncio.create_task(server.serve(sockets=[sock]))
                try:
                    async with asyncio.timeout(5):
                        while not server.started:
                            await asyncio.sleep(.01)
                    async with httpx.AsyncClient(trust_env=False) as client:
                        url = f"http://127.0.0.1:{sock.getsockname()[1]}/v1/plan"
                        headers = {"Authorization": "Bearer mountain-local"}
                        r = await client.post(url, json=dict(BOUND, context=CONTEXT), headers=headers)
                        self.assertEqual(r.status_code, 200, r.text)
                        proposal = r.json()
                        self.assertEqual(proposal["source"], "mock")
                        self.assertEqual(proposal["action"], "assist")
                        self.assertIn("机关", proposal["say"])
                finally:
                    server.should_exit = True
                    await task

        asyncio.run(exercise())

    def test_mock_timeout_and_recovery(self):
        with TestClient(create_app(dict(self.mock, MT_MOCK_DELAY_MS="1111"))) as c:
            self.assertEqual(query(c, "mountain-local", ttl=1).status_code, 504)
            self.assertEqual(query(c, "mountain-local", request_id="r2").status_code, 200)


if __name__ == "__main__":
    unittest.main()
