"""Offline schema, prompt and reply checks. No HTTP or provider calls."""
import json
import unittest

from pydantic import ValidationError

from .app import ModelError, Query, messages, parse_choice


class CareerReview(unittest.TestCase):
    def query(self, **changes):
        ctx = dict(trigger="journey", protocol=2, kind="field", name="夏芒",
                   traits="重证据", goal="查清水路", memories=["上次路上缺粮"],
                   status={"horizon": {"轮次": 1, "进度": "研究 1/2", "已交运单": 0},
                           "society": "暂未入会", "food": 0},
                   options={"career_trade": "承运", "career_research": "研究",
                            "career_venture": "探路"})
        ctx.update(changes)
        ctx["allowed"] = list(ctx["options"]) + ["decline"]
        return Query(world_id="test", actor_id="xia", save_epoch="e", request_id="r",
                     plan_id="1", version=1, ttl=6, context=ctx)

    def test_decide_within_existing_protocol(self):
        ctx = self.query().context
        system, user = messages(ctx)
        self.assertIn("长期方向", system["content"])
        self.assertNotIn("上次路上缺粮", system["content"])
        prompt = json.loads(user["content"])
        self.assertEqual(prompt["options"], ctx.options)
        self.assertEqual(prompt["status"], ctx.status)
        for action in ctx.allowed + ["issue_cash", "agree", "career_order_4"]:
            decision = {"action": action, "say": "之前缺粮，我得想想开销。"}
            reply = {"choices": [{"finish_reason": "stop", "message": {"content": json.dumps(decision)}}]}
            if action in ctx.allowed:
                self.assertEqual(parse_choice(reply, ctx.allowed), decision)
            else:
                with self.assertRaises(ModelError):
                    parse_choice(reply, ctx.allowed)

    def test_no_mixed_authority(self):
        for changes in [
            dict(kind="plan"), dict(status={}), dict(status={"horizon": {}}),
            dict(status={"horizon": {"轮次": 2}, "negotiation": {"阶段": "应邀"}}),
            dict(options={"career_trade": "商贸", "agree": "接下运单"}),
            dict(options={"career_mint": "领款"}),
            dict(kind="chat", message="要承运吗？", options={"talk": "交谈", "career_trade": "承运"}),
        ]:
            with self.subTest(changes=changes), self.assertRaises(ValidationError):
                self.query(**changes)

    def test_shipments_and_negotiations_are_separate(self):
        ctx = self.query(kind="chat", message="运到哪里了？", options={"talk": "回答"},
                         status={"career": "商贸 0/2", "shipment": {"总运费": 4, "进度": "运货途中"}}).context
        system, user = messages(ctx)
        self.assertIn("总运费不等于个人收入", system["content"])
        self.assertNotIn("长期方向", system["content"])
        self.assertEqual(json.loads(user["content"])["status"], ctx.status)
        ctx = self.query(options={"agree": "接受原分配"},
                         status={"negotiation": {"固定领队": "陶茵", "对方原话": "我来带队。"}}).context
        prompt = messages(ctx)[0]["content"]
        self.assertIn("固定领队", prompt)
        self.assertIn("decline结束协商", prompt)
        self.assertNotIn("我来带队", prompt)
