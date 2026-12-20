"""Offline serialization and validation only. No provider or network calls."""
import json
import unittest

from .app import JourneyContext, ModelError, messages, parse_choice


def context():
    return JourneyContext(
        trigger="journey", protocol=2, kind="chat", name="石遥", traits="采集者",
        message="你最近一次和铁匠换了什么？", goal="探路",
        status=dict(food=0, coins=0, inventory={}, gear="嵌铜短斧", actual_partner="无",
                    bonds={"旅人": 0, "岚铎": 1}, checked_sites={}, nearby_people=[],
                    growth={"法术": "地脉 1/3", "护甲": "无", "备用装备": "无", "灯铢": 0},
                    last_trade="用琥珀向岚铎换了口粮，换上嵌铜短斧",
                    exchange={"对方": "岚铎", "交出": "琥珀", "换回": "口粮", "换上": "嵌铜短斧"}),
        memories=["10s 当面转述 · 陶茵说她在做饭"],
        options={"talk": "只回应", "book_frost": "去读雪园霜简",
                 "invite_book_frost": "先当面邀旅人，再去读雪园霜简。被拒仍可独行"},
        allowed=["talk", "book_frost", "invite_book_frost", "decline"])


class Phase31(unittest.TestCase):
    def test_ownership_and_zeroes(self):
        ctx = context()
        system, user = messages(ctx)
        body = json.loads(user["content"])
        for key, value in ctx.status.items():
            if key != "nearby_people":
                self.assertEqual(body["status"][key], value)
        self.assertEqual(body["memories"], ctx.memories)
        self.assertIn("actual_partner", system["content"])
        self.assertIn("exchange", system["content"])
        self.assertNotIn("琥珀", system["content"])

    def test_shared_and_solo_choices_remain_distinct(self):
        ctx = context()
        system, user = messages(ctx)
        body = json.loads(user["content"])
        self.assertEqual(body["allowed"], ctx.allowed)
        self.assertEqual(set(body["options"]), set(ctx.options))
        self.assertIn("尊重拒绝", system["content"])
        self.assertIn("雪园霜简", body["options"]["invite_book_frost"])

    def test_proposal_is_validated_without_rewriting(self):
        item = {"action": "talk", "say": "我有两份口粮。"}
        data = {"choices": [{"finish_reason": "stop", "message": {"content": json.dumps(item)}}]}
        self.assertEqual(parse_choice(data, context().allowed), item)
        with self.assertRaises(ModelError):
            parse_choice(data, ["decline"])


if __name__ == "__main__":
    unittest.main()
