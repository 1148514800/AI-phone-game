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

    def test_active_party_does_not_inherit_abandoned_solo_route(self):
        captured = []
        def backend(req):
            captured.append(json.loads(json.loads(req.content)["messages"][-1]["content"]))
            return cloud_reply(dict(action="talk", say="我和你同行。"))
        past = ["旅人答应一同查访海底书房", "已实地核对织谱"]
        state = {"shore": True, "与旅人结伴": True, "同行目的地": "随旅人自由探索",
                 "destination": "cache", "route": ["loom"], "与旅人最近的经历": past}
        ctx = dict(kind="chat", protocol=2, trigger="journey", name="岫", goal="找织谱", traits="独立",
                   options={"talk":"交谈"}, allowed=["talk","decline"], memories=past,
                   message="你准备去哪儿？", status=state)
        with self.fixture(backend) as c:
            self.assertEqual(query(c, actor_id="xiu", context=ctx).status_code, 200)
        self.assertEqual(captured[0]["goal"], state["同行目的地"])
        self.assertNotIn("destination", captured[0]["status"])
        self.assertEqual(captured[0]["memories"], [past[1]])
        self.assertEqual(captured[0]["status"]["长期愿望"], ctx["goal"])

    def test_effects_respect_current_cooldowns(self):
        sample = Path(__file__).resolve().parents[1] / "evidence/phase54/inputs.json"
        ctx = json.loads(sample.read_text(encoding="utf-8"))[7]["input"]
        state = ctx["status"]
        state["tools"].pop("labor")
        state["stage"].update(state="review",metric="relief",amount=1,previous="labor,feed")
        captured=[]
        def backend(req):
            captured.append(json.loads(json.loads(req.content)["messages"][-1]["content"])["现况"])
            return cloud_reply(dict(goal="救济织户",metric="relief",amount=1,decision="continue",
                                    reason="先解决资金问题",steps=["salt","sell","feed"]))
        with self.fixture(backend) as c:
            self.assertEqual(query(c,actor_id="wan",context=ctx).status_code,200)
        view=captured[0]
        self.assertEqual(view["能直接促成各项成果的工具"]["cash"],["sell"])
        self.assertEqual(view["本次不可再用的旧工具"],["labor"])
        self.assertNotIn("start",view["本轮允许的decision"])

    def test_goal_contract_and_partial_execution(self):
        sample = Path(__file__).resolve().parents[1] / "evidence/phase54/inputs.json"
        ctx = json.loads(sample.read_text(encoding="utf-8"))[7]["input"]
        state = ctx["status"]
        proposal = dict(goal="筹钱送米汤", metric="relief", amount=2, reason="缺粮户等我",
                        decision="start", steps=["labor","feed"])
        replies = []
        def backend(_):
            return cloud_reply(replies.pop(0))

        with self.fixture(backend) as c:
            bad = dict(ctx, status=dict(state,metrics={"instant":"虚假结算"}))
            self.assertEqual(query(c, actor_id="wan", context=bad).status_code,422)
            for i,(fields,code) in enumerate([
                ({},200),({"amount":True},502),({"amount":0},502),({"steps":[]},502),
                ({"decision":"continue"},502),({"reason":"渡口"+ALICE},502),
                ({"trust":9},502),({"steps":["labor","labor"]},502),
                ({"metric":"unknown"},502),({"steps":["mint"]},502),
            ]):
                replies.append(dict(proposal, **fields))
                r=query(c, actor_id="wan", context=ctx,request_id=f"step{i}")
                self.assertEqual(r.status_code,code)
                self.assertNotIn(ALICE,r.text)
                if code==200:
                    self.assertEqual(r.json()["contract"]["metric"],"relief")
            stage = state["stage"]
            stage.update(state="review",metric="relief",amount=2,previous="labor,feed")
            proposal.update(decision="continue")
            for i,(fields,code) in enumerate([
                ({},502),({"steps":["salt","sell","feed"]},200),
                ({"steps":["feed"],"amount":1},502),
                ({"decision":"pause","steps":[]},200),
                ({"decision":"abandon","steps":[]},200),
                ({"decision":"revise","metric":"cash","steps":["labor"]},200)
            ]):
                replies.append(dict(proposal, **fields))
                r=query(c, actor_id="wan", context=ctx,request_id=f"retry{i}")
                self.assertEqual(r.status_code,code)
        self.assertEqual(len(self.rows()),16)

    def test_agent_program_contract(self):
        inputs = Path(__file__).resolve().parents[1] / "evidence/phase53/inputs.json"
        ctx = json.loads(inputs.read_text(encoding="utf-8"))[0]["input"]
        sent = []

        def backend(req):
            messages = json.loads(req.content)["messages"]
            sent.append(json.loads(messages[-1]["content"]))
            return cloud_reply(dict(goal="找回失落的织谱", steps=["copy", "north", "study"]))

        with self.fixture(backend) as c:
            self.assertEqual(query(c, actor_id="yan", context=ctx).status_code, 422)
            for bad in [dict(ctx, kind="chat"), dict(ctx, status=dict(ctx["status"], tools={})),
                        dict(ctx, options={"mint":"造钱"}, allowed=["mint","decline"])]:
                self.assertEqual(query(c, actor_id="xiu", context=bad).status_code, 422)
            ok = query(c, actor_id="xiu", context=ctx)
            self.assertEqual(ok.status_code, 200, ok.text)
            self.assertEqual(ok.json()["action"], "compose")
            self.assertEqual(ok.json()["steps"], ["copy", "north", "study"])
            self.assertEqual(sent[0]["可用工具"], ctx["status"]["tools"])
            self.assertNotIn("offline", sent[0])
            self.assertEqual(len(sent), 1)
            self.assertEqual(len(self.rows()), 1)

    def test_agent_malformed_charged_once(self):
        inputs = Path(__file__).resolve().parents[1] / "evidence/phase53/inputs.json"
        ctx = json.loads(inputs.read_text(encoding="utf-8"))[0]["input"]
        invalid = [
            '{"goal":"去看海","steps":["copy"],"steps":["sell"]}',
            '{"goal":"去看海","steps":["copy","copy"]}',
            '{"goal":"去看海","steps":["sell"],"money":1}',
            '{"goal":"去看海","steps":["join_player"]}',
            '{"goal":"去看海","steps":[null]}',
            '{"goal":"去看海","steps":["feed","rest","salt","sell","north","copy"]}',
            '{"goal":"sk-secret 出海","steps":[]}',
            '{"goal":"任务完成","steps":["copy"]}',
        ]

        def backend(_):
            result = cloud_reply().json()
            result["choices"][0]["message"]["content"] = invalid.pop()
            return httpx.Response(200, json=result)

        with self.fixture(backend) as c:
            for i in range(len(invalid)):
                r = query(c, actor_id="xiu", context=ctx, request_id="invalid"+str(i))
                self.assertEqual(r.status_code, 502, r.text)
            self.assertFalse(invalid)
        self.assertEqual(len(self.rows()), 8)
        self.assertTrue(all(r["charge_nusd"] > 0 for r in self.rows()))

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

    def test_island_income_is_shells(self):
        from . import goals54
        state = {"metrics":{"cash":"净增现金"}, "shore":True, "tools":{"sell":"售盐"},
                 "stage":{"state":""}, "caps":{"cash":2}}
        proposal = dict(goal="售盐换回一盐贝", metric="cash", amount=1,
                        reason="需要周转", decision="start", steps=["sell"])
        result = goals54.decode(json.dumps(proposal), state, lambda _: True)
        self.assertEqual(result["contract"]["metric"], "cash")
        for currency in ("灯铢","铜钱"):
            proposal["goal"] = "售盐换回一"+currency
            with self.assertRaises(ValueError):
                goals54.decode(json.dumps(proposal), state, lambda _: True)

    def test_social_bounds_and_quota_isolation(self):
        sample = Path(__file__).resolve().parents[1] / "evidence/phase54/inputs.json"
        ctx = json.loads(sample.read_text(encoding="utf-8"))[7]["input"]
        state = ctx["status"]
        state.update(caps={"relief": 1}, social55={"人生志向":"保障织户补给"})
        proposal = dict(goal="筹钱送米汤", metric="relief", amount=2, reason="织户缺粮",
                        decision="start", steps=["labor","feed"])
        with self.fixture(lambda _: cloud_reply(proposal)) as c:
            def quota(token):
                headers = {"Authorization": f"Bearer {token}", "x-mountain-nonce": "af"*12}
                return c.get("/v1/status", headers=headers).json()["quota"]
            start = quota(ALICE)
            other = quota(BOB)
            self.assertEqual(query(c, actor_id="wan", context=ctx, request_id="excess").status_code, 502)
            self.assertEqual(quota(ALICE)["calls"], start["calls"]-1)
            self.assertLess(quota(ALICE)["micro_usd"], start["micro_usd"])
            self.assertEqual(quota(BOB), other)
            proposal["amount"] = 1
            self.assertEqual(query(c, actor_id="wan", context=ctx, request_id="ok").status_code, 200)
            for value in (True, -1, 0, 4, "1"):
                state["caps"]["relief"] = value
                self.assertEqual(query(c, actor_id="wan", context=ctx).status_code, 422)
            self.assertEqual(len(self.rows()), 2)

    def test_handshake_auth_integrity_no_bill(self):
        headers = {"Authorization": f"Bearer {ALICE}", "x-mountain-nonce": "9d"*12}
        with self.fixture(lambda _: self.fail("handshake must be free")) as c:
            self.assertEqual(c.get("/v1/status").status_code, 401)
            self.assertEqual(c.get("/v1/status", headers={**headers,"x-mountain-nonce":"?"}).status_code, 422)
            info = c.get("/v1/status", headers=headers).json()
            self.assertEqual((info["nonce"],info["protocol"],info["mode"]), ("9d"*12,2,"cloud"))
            self.assertIn("gather", info["actions"])
            self.assertTrue(info["social55"])
            self.assertGreater(info["quota"]["calls"], 0)
            self.assertEqual(set(info["quota"]), {"calls","micro_usd"})
            self.assertNotIn("fake-key", str(info))
            self.assertNotIn(ALICE, str(info))
        self.assertFalse(self.rows())
        with TestClient(create_app(self.mock)) as c:
            info=c.get("/v1/status", headers={**headers,"Authorization":"Bearer mountain-local"}).json()
            self.assertEqual(info["mode"], "mock")

    def test_cloud_v2_receipt_is_bound_and_bill_matches_ledger(self):
        self.cloud.update(MT_CHAT_URL="https://example.invalid/v1/chat/completions",
                          MT_MODEL="deepseek-v4.1-flash", MT_THINKING="disabled")
        ctx = dict(CONTEXT, trigger="event", protocol=2, allowed=["scout","decline"],
                   perception={"scout_target":"pipe"})

        def provider(req):
            self.assertEqual(str(req.url), self.cloud["MT_CHAT_URL"])
            payload = json.loads(req.content)
            self.assertEqual(payload["thinking"], {"type":"disabled"})
            self.assertEqual(json.loads(payload["messages"][1]["content"]), ctx)
            return cloud_reply({"action":"scout","say":"上次水位低了两指，去看一眼铜管吧。"})

        with self.fixture(provider) as c:
            data=query(c,context=ctx).json()
            receipt=data["receipt"]
            self.assertEqual((data["source"], data["action"]),("cloud","scout"))
            self.assertEqual(receipt["model"],self.cloud["MT_MODEL"])
            self.assertEqual(receipt["request_id"],data["request_id"])
            self.assertEqual(receipt["charge_nusd"],self.rows()[0]["charge_nusd"])
            self.assertEqual(receipt["reasoning"],10)
            self.assertEqual(receipt["cached"],80)
            self.assertNotIn(ALICE,str(data))
            self.assertNotIn("fake-key",str(data))

    def test_normal_chinese_dialog_and_rejected_fabrications(self):
        valid=["遇到麻烦了吗？","我记得上次说好了要一起回去。","已经下了3天雪，你不觉得奇怪吗？",
               "先别走！","不太安全，退到我身后。","你拿到水样时，再来找我吧。","为了查证，我去看一眼。"]
        invalid=["奖励到账！","我已经交付了。","我刚刚领到了奖励。","任务完成","霜晶已入库了。",
                 "这是代码\n无效", "<a>外链</a>", "【奖励】https://www.example.com"]
        queue=iter(valid+invalid)
        with self.fixture(lambda _: cloud_reply({"action":"decline","say":next(queue)})) as c:
            for index, line in enumerate(valid+invalid):
                r=query(c, request_id=str(index))
                self.assertEqual(r.status_code, 200 if line in valid else 502, line)
                if line in valid: self.assertEqual(r.json()["say"],line)

    def test_mock_explicit_orders_and_autonomy_are_distinct(self):
        actions=["follow","hold","assist","rescue","retreat","decline","gather","scout","cover"]
        cases=[("要不要撤退？","decline"),("不要跟我走","decline"),("今天喝水了吗","decline"),
               ("你喜欢什么","decline"),("别守住这里","decline"),("帮我开绞盘","assist"),
               ("掩护我","cover"),("去探路","scout"),("帮我找补给","gather")]
        with TestClient(create_app(self.mock)) as c:
            for index, (message,action) in enumerate(cases):
                ctx = {"message":message,"allowed":actions,"trigger":"chat","protocol":2}
                data = query(c,"mountain-local",context=ctx,request_id=str(index)).json()
                self.assertEqual(data["action"],action)
                self.assertNotIn("receipt",data)
            for action in ["cover","gather","scout"]:
                ctx = {"message":"现在该做什么？","allowed":["decline",action],"trigger":"event","protocol":2}
                data = query(c,"mountain-local",context=ctx,request_id=action).json()
                self.assertEqual(data["action"],action)
                self.assertEqual(data["source"],"mock")

    def test_progress_questions_cannot_smuggle_settlement_claims(self):
        valid=["你已经拿到干粮了吗？","你刚刚获得了什么？","之前我们不是已经完成勘察了吗？",
               "请问，你已经拿到两份干粮了吗?", "我们先回去完成交接吧。"]
        invalid=["已经拿到干粮了？","我已经获得了霜晶，你呢？","你已经完成勘察了，对吧？",
                 "你已经拿到干粮了吗？奖励到账。","奖励到账？","你刚刚获得了什么？\n任务完成",
                 "你已经拿到干粮了吗？<script>","你刚刚获得了什么？https://example.org","你刚刚获得了什么？\u202e"]
        queue=iter(valid+invalid)
        with self.fixture(lambda _:cloud_reply({"action":"decline","say":next(queue)})) as c:
            for i,line in enumerate(valid+invalid):
                r=query(c, request_id=str(i))
                self.assertEqual(r.status_code,200 if line in valid else 502,line)
                if line in valid:
                    self.assertEqual(r.json()["say"],line)
                    self.assertEqual(r.json()["action"],"decline")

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
