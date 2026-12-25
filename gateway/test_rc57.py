"""RC gateway regressions. No live model calls or public listener."""
import stat
import tempfile
import unittest
from pathlib import Path

from . import private57
from . import test_app as fixture


class RCTests(unittest.TestCase):
    def setUp(self):
        self.suite = fixture.GatewayTests()
        self.suite.setUp()
        self.addCleanup(self.suite.doCleanups)

    def test_mixed_clue(self):
        # Replay the old-save response at frame 12605. Do not retry or bill twice.
        scene = {"人在": "鸣铃林", "同行": True, "个人线索": ["亲见蓝沙脚印", "与旅人共研浮灯归巢"]}
        ctx = dict(kind="chat", protocol=2, trigger="journey", name="岫", goal="研究织谱",
                   traits="独立", allowed=["talk", "decline"], options={"talk": "交谈"},
                   status={"shore": True, "同行现场": scene}, memories=["已实地核对盐封织谱"],
                   message="你准备去哪儿？")
        answers = iter(["蓝沙脚印指向盐封织谱，我先沿它走。", "蓝沙脚印与盐封织谱是两回事。", "我想看看附近的钟。"])
        with self.suite.fixture(lambda _: fixture.cloud_reply(dict(action="talk", say=next(answers)))) as c:
            r = fixture.query(c, actor_id="xiu", context=ctx)
            self.assertEqual(r.json().get("code"), "model_text")
            for i in (2, 3):
                r = fixture.query(c, actor_id="xiu", request_id=f"r{i}", context=ctx)
                self.assertEqual(r.status_code, 200)
            self.assertEqual(len(self.suite.rows()), 3)
            self.assertGreater(self.suite.rows()[0]["charge_nusd"], 0)

    def test_budget_header(self):
        with self.suite.fixture() as c:
            r = fixture.query(c, fixture.BOB)
            self.assertEqual(r.status_code, 200)
            left = r.headers["X-Mountain-Left"]
            status = c.get("/v1/status", headers={"Authorization": "Bearer "+fixture.BOB,
                                                  "X-Mountain-Nonce": "4a"*12}).json()["quota"]
            self.assertEqual(left, f"0/{status['micro_usd']}")
            self.assertEqual(fixture.query(c, fixture.BOB, request_id="r2").status_code, 429)
            self.assertEqual(len(self.suite.rows()), 1)

    def test_private_pair(self):
        for address in ["0.0.0.0", "::1", "172.32.0.0", "169.254.0.2", "203.0.113.8"]:
            with self.assertRaises(ValueError):
                private57.endpoint(address)
        self.assertEqual(private57.endpoint("127.0.0.1"), "10.0.2.2")
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            path = root/"pair"
            app = private57.server(self.suite.cloud, "192.168.1.10", root, path, "a")
            self.assertEqual(app.config.host, "192.168.1.10")
            self.assertEqual(stat.S_IMODE(path.stat().st_mode), 0o600)
            host, token, ca = path.read_text().split()
            self.assertEqual(host, "https://192.168.1.10:18157")
            self.assertEqual(len(token), 48)
            self.assertGreater(len(ca), 200)
            self.assertNotIn(self.suite.cloud["MT_PROVIDER_KEY"], path.read_text())
            self.assertNotIn(fixture.ALICE, path.read_text())
            self.assertFalse((root/"root.key").exists())
