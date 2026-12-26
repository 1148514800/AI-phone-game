"""Loopback TLS recovery test. Requires Godot 4.5.1 and cryptography."""
import argparse
import json
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
import shutil
import socket
import ssl
import subprocess
from tempfile import TemporaryDirectory
from threading import Thread
import time

from transport572 import ROOT, SCRIPTS, make_tls


class Fixture(BaseHTTPRequestHandler):
    def log_message(self, *_):
        pass

    def do_GET(self):
        self.server.failures.append("unexpected GET")
        self.send_error(405)

    def do_POST(self):
        if self.path != "/chat/completions" or self.headers.get("Authorization") != "Bearer synthetic-local-574":
            self.server.failures.append("unexpected credentials or endpoint")
            self.send_error(400)
            return
        request = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
        check = request["max_tokens"] == 32
        turn = "check" if check else json.loads(request["messages"][1]["content"])["message"]
        self.server.turns.append(turn)
        if turn == "delayed":
            time.sleep(self.server.delay)
        if turn == "drop":
            self.connection.shutdown(socket.SHUT_RDWR)
            return
        body = json.dumps({
            "usage": {"prompt_tokens": 24, "completion_tokens": 8, "total_tokens": 32},
            "choices": [{"finish_reason": "stop", "message": {
                "content": '{"ok":1}' if check else '{"action":"hold","say":"我在这里等。"}'
            }}],
        }).encode()
        try:
            self.send_response(200)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)
        except (OSError, ssl.SSLError):
            if turn != "delayed":
                self.server.failures.append("unexpected socket close")


def run(engine, temp, delay):
    project = temp / "project"
    project.mkdir()
    context = make_tls(temp, project)
    (project / "project.godot").write_text(
        'config_version=5\n[application]\nconfig/name="MT574Synthetic"\n'
        '[network]\ntls/certificate_bundle_override="res://test-ca.pem"\n', encoding="utf-8")
    for name in (*SCRIPTS, "link_session"):
        shutil.copyfile(ROOT / "game" / f"{name}.gd", project / f"{name}.gd")
    shutil.copyfile(ROOT / "tools/ai574_tls.gd", project / "ai574_tls.gd")
    with ThreadingHTTPServer(("127.0.0.1", 0), Fixture) as server:
        server.socket = context.wrap_socket(server.socket, server_side=True)
        server.delay = delay
        server.turns, server.failures = [], []
        worker = Thread(target=server.serve_forever, daemon=True)
        worker.start()
        try:
            proc = subprocess.run(
                [engine, "--headless", "--path", project, "--log-file", temp / "run.log",
                 "--script", "res://ai574_tls.gd", "--", str(server.server_port)],
                capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=80)
        finally:
            server.shutdown()
            worker.join()
    if proc.returncode or "SCRIPT ERROR" in proc.stderr or " failures=0" not in proc.stdout:
        raise SystemExit(proc.stdout + proc.stderr)
    if server.failures or server.turns != ["check", "delayed", "drop", "fresh"]:
        raise SystemExit(f"Unexpected loopback traffic: {server.failures}, turns={server.turns}")
    print(f"Local HTTPS only, delay={delay} s. Temporary project CA. No external connection or real model.")
    print(proc.stdout.strip())
    print("PASS server received exactly 4 POSTs in order: check, delayed, drop, fresh. No GET or replay.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True, type=Path)
    parser.add_argument("--delay", type=int, choices=(9, 20), default=20)
    args = parser.parse_args()
    with TemporaryDirectory(prefix="mt574-https-") as folder:
        run(args.godot.resolve(strict=True), Path(folder), args.delay)
