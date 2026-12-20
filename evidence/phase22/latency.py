"""Test the transport only. Return no decisions and no receipts."""
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
import json, subprocess, threading, time, hashlib, zipfile

folder=Path("evidence/phase22")
apk=Path("dist/Phase2.2/MountainTraveler-Phase2.2.apk")
pack=Path("tmp/ph22/latency.zip")
pack.parent.mkdir(exist_ok=True,parents=True)
with zipfile.ZipFile(apk) as src, zipfile.ZipFile(pack,"w") as z:
    for n in src.namelist():
        if n.startswith("assets/"): z.writestr(n[7:],src.read(n))
    z.write(folder/"latency.gd","latency.gd")
prior=json.loads((folder/"first/model/ledger.json").read_text(encoding="utf8"))
delays=[prior["usage"][1]["elapsed_ms"]/1000,11.5]
intervals=iter(delays)
class Empty(BaseHTTPRequestHandler):
    def log_message(self,*args): pass
    def do_POST(self):
        self.rfile.read(int(self.headers["Content-Length"]))
        time.sleep(next(intervals))
        try:
            self.send_response(204)
            self.end_headers()
        except OSError:
            pass

with ThreadingHTTPServer(("127.0.0.1",0),Empty) as server:
    th=threading.Thread(target=server.serve_forever,daemon=True)
    th.start()
    try:
        test=subprocess.run(["tmp/android/engine/Godot_v4.5.1-stable_win64_console.exe","--headless","--main-pack",str(pack),"--script","latency.gd","--",str(server.server_port)],capture_output=True,timeout=36)
    finally:
        server.shutdown()
        th.join()
log=f"Local transport only. No provider, no credentials, no model decisions. Delay seconds {delays}. APK assets {hashlib.sha256(apk.read_bytes()).hexdigest()}\n"+(test.stdout+test.stderr).decode("utf8").replace("\r","")
print(log)
(folder/"latency.txt").write_text(log,encoding="utf8")
assert test.returncode==0 and "PASS delayed transport" in log and "ERROR:" not in log
