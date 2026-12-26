"""No real upstream traffic. Tests include previously observed contradictory replies."""
from concurrent.futures import ThreadPoolExecutor
import asyncio
import threading
import unittest

from . import test_app as fix


class RC571(unittest.TestCase):
    def setUp(self):
        self.g = fix.GatewayTests()
        self.g.setUp()
        self.addCleanup(self.g.doCleanups)

    def chat(self, answer):
        scene = {"个人线索":["亲见蓝沙脚印","亲见沉船肋骨","与旅人共研浮灯归巢"],
                 "刚说过":["我想找回母亲的织谱。"], "同行":True, "人在":"沉书礁"}
        ctx = dict(kind="chat", protocol=2, trigger="journey", name="岫", goal="研究织谱",
                   traits="独立", allowed=["talk","decline"], options={"talk":"交谈"},
                   status={"shore":True,"同行现场":scene}, memories=[], message="我们查过蓝沙脚印吗？")
        with self.g.fixture(lambda _: fix.cloud_reply(dict(action="talk", say=answer))) as c:
            return fix.query(c, actor_id="xiu", context=ctx)

    def test_negative_witness(self):
        self.assertEqual(self.chat("我们共研过浮灯，蓝沙脚印没查过，不知指向哪。").status_code,502)

    def test_qualified_memory(self):
        self.assertEqual(self.chat("见过蓝沙脚印，可我没见过盐封织谱。").status_code,200)

    def test_mixed(self):
        self.assertEqual(self.chat("循着蓝沙脚印，就能找到盐封织谱。").status_code,502)

    def test_repeat(self):
        self.assertEqual(self.chat("我想找回母亲的织谱！").status_code,502)

    def test_charged_error_and_duplicate(self):
        with self.g.fixture(lambda _: fix.cloud_reply(dict(action="unknown", say="坏输出"))) as c:
            r=fix.query(c)
            self.assertEqual(r.status_code,502)
            self.assertTrue(r.headers.get("X-Mountain-Left","").startswith("99/"))
        with self.g.fixture() as c:
            duplicate=fix.query(c)
            self.assertEqual(duplicate.status_code,409)
            self.assertEqual(duplicate.headers["X-Mountain-Left"],r.headers["X-Mountain-Left"])
            self.assertEqual(duplicate.headers["X-Mountain-Revision"],r.headers["X-Mountain-Revision"])
        self.assertEqual(len(self.g.rows()),1)

    def test_concurrent_world_cap(self):
        entered=threading.Event()
        release=threading.Event()
        async def upstream(_):
            entered.set()
            while not release.is_set():
                await asyncio.sleep(.01)
            return fix.cloud_reply()
        with self.g.fixture(upstream) as c, ThreadPoolExecutor(2) as pool:
            try:
                futures=[]
                for i in range(2):
                    entered.clear()
                    futures.append(pool.submit(fix.query,c,world_id=f"w{i}",request_id=f"s{i}"))
                    self.assertTrue(entered.wait(2))
                # Release the blocked stub even before implementation of the cap.
                timer=threading.Timer(.25,release.set)
                timer.start()
                self.assertEqual(fix.query(c,world_id="w3",request_id="r3").status_code,409)
            finally:
                release.set()
            self.assertTrue(all(f.result().status_code==200 for f in futures))
