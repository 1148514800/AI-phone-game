"""Phase 4.1 loopback transport faults. Run with python -B tools/race41.py."""
from collections import Counter
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import os
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import threading
import time


ROOT = Path(__file__).resolve().parents[1]
ENGINE = Path(os.environ.get("GODOT", ROOT / "tmp/android/engine/Godot_v4.5.1-stable_win64_console.exe"))
TMP = ROOT / "tmp/net41"
ACTORS = ["shi", "mi", "wu", "tao", "xia", "xiu", "lian", "yan", "wan"]
lock = threading.Lock()
counts = Counter()
requests = set()
errors = []


class Mock(BaseHTTPRequestHandler):
    def log_message(self, *_):
        pass

    def emit(self, data):
        body = json.dumps(data, ensure_ascii=False).encode()
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        self.emit(dict(protocol=2, nonce=self.headers["X-Mountain-Nonce"], mode="mock",
                       actions="follow hold assist rescue retreat decline scout gather cover".split(),
                       journey=ACTORS, journey_kinds=["plan", "field", "chat"]))

    def do_POST(self):
        q = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
        ctx = q.pop("context")
        message = ctx["message"]
        case = message.split("/", 1)[0] if "/" in message else "order"
        with lock:
            if (set(q) != {"world_id", "actor_id", "request_id", "plan_id", "save_epoch", "version", "ttl"}
                    or q["request_id"] in requests or q["actor_id"] not in ACTORS):
                errors.append("invalid envelope or repeated request")
            requests.add(q["request_id"])
            counts[case] += 1
        if case == "drop":
            # Close an established connection after reading the complete POST.
            self.close_connection = True
            return
        if case == "slow":
            time.sleep(1.04)
        if case in ("background", "load") and q["actor_id"] in ("shi", "mi"):
            (work / f"{case}-{q['actor_id']}").touch()
            end = time.monotonic() + 4
            while not (work / f"{case}-release").exists():
                if time.monotonic() > end:
                    errors.append("unreleased server barrier")
                    return
                time.sleep(0.01)
        action = "talk" if ctx["trigger"] == "journey" else ("follow" if message == "跟我走" else "hold")
        if action not in ctx["allowed"]:
            errors.append("unexpected action")
        try:
            self.emit(dict(q, action=action, source="mock", say="我会留意周围的动静。"))
        except OSError:
            if case != "background":
                errors.append("unexpected socket error")
        finally:
            if case == "background":
                (work / f"done-{q['actor_id']}").touch()


TMP.mkdir(exist_ok=True, parents=True)
with tempfile.TemporaryDirectory(dir=TMP) as folder, ThreadingHTTPServer(("127.0.0.1", 0), Mock) as server:
    work = Path(folder)
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    try:
        p = subprocess.run([ENGINE, "--headless", "--path", "game", "--script", "tests/race41_test.gd",
                            "--", str(server.server_port), work.as_posix()], cwd=ROOT,
                           stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=90)
    finally:
        server.shutdown()
        thread.join()
output = p.stdout.decode("utf-8", "replace").replace("\r", "")
print(output)
print("Mock POST counts", dict(counts), "unique", len(requests), "errors", errors)
expected = {"order": 14, "orphan": 2, "drop": 1, "background": 2, "load": 5, "island": 4, "slow": 1}
if (p.returncode or errors or dict(counts) != expected or "RACE41 failures=0" not in output
        or any(word in output for word in ("FAIL ", "ERROR:", "WARNING:"))):
    sys.exit(1)
print("PASS Race41 loopback only")
