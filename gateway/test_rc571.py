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

    def test_malformed_requests_are_throttled_without_charges(self):
        with self.g.fixture() as c:
            for i in range(24):
                self.assertEqual(fix.query(c,ttl=0).status_code,422)
            self.assertEqual(fix.query(c).status_code,429)
            self.assertEqual(fix.query(c,fix.BOB).status_code,200)
            status=c.get("/v1/status",headers={"Authorization":"Bearer "+fix.ALICE,"X-Mountain-Nonce":"4b"*12})
            self.assertEqual(status.json()["quota"]["calls"],100)
        self.assertEqual(len(self.g.rows()),1)

    def test_unsettled_restart(self):
        from .ledger import Account, Ledger
        account=Account.model_validate(self.g.accounts["a"])
        Ledger(self.g.path).reserve("a",account,"r1","fixture",100000)
        with self.g.fixture() as c:
            duplicate=fix.query(c)
            self.assertEqual(duplicate.status_code,409)
            self.assertEqual(duplicate.headers["X-Mountain-Left"],"99/29900")
            self.assertEqual(duplicate.headers["X-Mountain-Revision"],"1")
        self.assertEqual(len(self.g.rows()),1)

    def test_owner_files(self):
        import tempfile
        from pathlib import Path
        from unittest.mock import patch
        from . import owner571 as owner
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp)
            path=root/"account"
            owner.create(path)
            account=owner.read(path)[owner.NAME]
            self.assertEqual(account["calls"],40)
            self.assertEqual(path.stat().st_mode & 0o777,0o600)
            with self.assertRaises(FileExistsError):
                owner.create(path)
            with patch.object(owner,"probe",return_value={"calls":40,"micro_usd":25000}):
                owner.pair(path,root/"pair","https://example.invalid")
                self.assertEqual((root/"pair").read_text().split(),["https://example.invalid",account["token"]])
            path.chmod(0o644)
            with self.assertRaises(ValueError):
                owner.read(path)

    def test_owner_credential_loading(self):
        import tempfile
        from pathlib import Path
        from unittest.mock import patch
        from . import owner571 as owner
        from .serve_https import service_environment
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            path, output = root / "owner", root / "cloud"
            owner.create(path)
            with patch.object(owner.sys.stdin, "isatty", return_value=True), \
                    patch.object(owner.getpass, "getpass", return_value="fixture-only"):
                owner.configure(path, output)
            env = service_environment({"MT_CLOUD_FILE": str(output)})
            cfg = owner.Config(env)
            self.assertTrue(cfg.cloud)
            self.assertEqual(cfg.model, "deepseek-flash")
            self.assertEqual(cfg.accounts[owner.NAME].budget_micro_usd, 25000)
            self.assertEqual(output.stat().st_mode & 0o777, 0o600)
            self.assertNotIn("fixture-only", path.read_text())

    def test_research_memory(self):
        self.assertEqual(self.chat("浮灯归巢我们没研究过。").status_code,502)
