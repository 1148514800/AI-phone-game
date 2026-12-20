"""Local uneven-latency fixture. No cloud API or keys."""
import json, threading, time, subprocess, sys
from http.server import BaseHTTPRequestHandler,ThreadingHTTPServer
from pathlib import Path
import os
os.chdir(Path(__file__).resolve().parents[1])
active=set()
overlap=[]
duplicates=[]
lock=threading.Lock()

class Mock(BaseHTTPRequestHandler):
    def log_message(self,*_): pass
    def emit(self,r):
        try:
            body=json.dumps(r,ensure_ascii=False).encode()
            self.send_response(200)
            self.send_header("Content-Type","application/json")
            self.send_header("Content-Length",str(len(body)))
            self.end_headers()
            self.wfile.write(body)
        except OSError: pass
    def do_GET(self):
        self.emit(dict(protocol=2,nonce=self.headers["X-Mountain-Nonce"],mode="mock",
            actions="follow hold assist rescue retreat decline scout gather cover".split(),
            journey="shi mi wu xia tao".split(),journey_kinds=["plan","field","chat"]))
    def do_POST(self):
        q=json.loads(self.rfile.read(int(self.headers["Content-Length"])))
        ctx=q.pop("context")
        who=q["actor_id"]
        with lock:
            if who in active: duplicates.append(who)
            active.add(who)
            if len(active)>1: overlap.append(sorted(active))
        try:
            time.sleep(2.8 if who=="shi" else 0.09)
            # The slow request has a known destination so the client can check
            # that the faster responses never replace it.
            choice="survey" if who=="shi" else next(iter(ctx["options"]))
            action="talk" if ctx["kind"]=="chat" else choice
            assert action in ctx["options"]
            q.update(action=action,source="mock",say="我再看看北门的水槽。")
            self.emit(q)
        finally:
            with lock: active.remove(who)

with ThreadingHTTPServer(("127.0.0.1",0),Mock) as server:
    thread=threading.Thread(target=server.serve_forever,daemon=True)
    thread.start()
    try:
        p=subprocess.run(["tmp/android/engine/Godot_v4.5.1-stable_win64_console.exe","--headless","--path","game","--script","tests/pool231.gd","--",str(server.server_port)],timeout=30,capture_output=True)
    finally:
        server.shutdown()
        thread.join()
msg=(p.stdout+p.stderr).decode("utf8","replace")
print(msg)
print("Mock simultaneous actors",overlap,"duplicates",duplicates)
if not p.returncode and "PASS scheduling" in msg and overlap and max(map(len,overlap))==2 and not duplicates and "ERROR:" not in msg:
    print("PASS independent loopback requests")
else:
    sys.exit(1)
