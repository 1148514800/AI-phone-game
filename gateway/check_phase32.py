"""Offline contracts. No API requests, canned interactions or simulated gameplay."""
import json
import unittest

from .app import JourneyContext, ModelError, messages, parse_choice


class Negotiation(unittest.TestCase):
    def context(self):
        return JourneyContext(
            trigger="journey", protocol=2, kind="field", name="弥朔",
            traits="谨慎", goal="保住种子", memories=["与陶茵换过口粮"],
            status={"growth": {"法术": "冰锥 2/3"}, "food": 0, "actual_partner": "无",
                    "negotiation": {"阶段": "应邀表态", "发言对象": "陶茵", "当前条件": "一份换一钱",
                                    "对方原话": "我带了粮食，你缺一份吗？", "对方干粮": 4}},
            options={"counter": "改议分配", "agree": "按原条件"},
            allowed=["agree", "counter", "decline"])

    def test_keep_terms_and_roles(self):
        ctx = self.context()
        system, user = messages(ctx)
        self.assertIn("当面协商", system["content"])
        self.assertNotIn("我带了粮食", system["content"])
        received = json.loads(user["content"])
        self.assertEqual(received["status"], ctx.status)
        self.assertEqual(received["allowed"], ctx.allowed)
        self.assertEqual(received["options"], ctx.options)
        self.assertNotIn("message", received)

    def test_reply_has_no_authority_to_invent_a_new_price(self):
        ctx = self.context()
        for action in ctx.allowed + ["barter", "give_100_food"]:
            response = {"action": action, "say": "等一下，我要先算算路费。"}
            raw = {"choices": [{"finish_reason": "stop", "message": {"content": json.dumps(response)}}]}
            if action in ctx.allowed:
                self.assertEqual(parse_choice(raw, ctx.allowed), response)
            else:
                with self.assertRaises(ModelError):
                    parse_choice(raw, ctx.allowed)

    def test_speaking_to_player_is_separate(self):
        ctx = self.context()
        ctx.kind = "chat"
        ctx.status["team_history"] = "和陶茵同行过"
        self.assertNotIn("当面协商", messages(ctx)[0]["content"])
        self.assertIn("team_history", messages(ctx)[0]["content"])
