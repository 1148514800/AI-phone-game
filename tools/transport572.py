"""Offline synthetic HTTPS test. Run with Python 3, cryptography and Godot 4.5.1.

python tools/transport572.py --godot /path/to/godot [--record]
"""

import argparse
from collections import Counter
from datetime import datetime, timedelta, timezone
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from ipaddress import ip_address
import json
from pathlib import Path
import shutil
import socket
import ssl
import subprocess
from tempfile import TemporaryDirectory, gettempdir
from threading import Thread
import time

from cryptography import x509
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import ec


ROOT = Path(__file__).resolve().parents[1]
SCRIPTS = ("ai", "direct_client", "direct_meter", "direct_prompt", "secure_link",
           "registry", "request_pool", "goals54", "facts58", "memory575", "voice511")
BEARER = "synthetic-transport-572-only"
# Counts are checked by the HTTP server independently of Godot's client counters.
# Each ordinary case first posts a connection test, then one gameplay prompt.
POSTS = {"success": 2, "redirect": 2, "unauthorized": 2, "limited": 2, "dropped": 2,
         "timeout": 2, "bad_usage": 2, "invalid": 4, "quota": 2, "cancel": 2,
         "parallel": 3, "pause": 2, "expired": 2, "world": 2, "bad_probe": 1}


def make_tls(directory, project):
    """Create a temporary local CA and leaf. Neither is installed in the OS."""
    start = datetime.now(timezone.utc) - timedelta(minutes=1)

    def cert(name, key, issuer=None, issuer_key=None):
        subject = x509.Name([x509.NameAttribute(x509.NameOID.COMMON_NAME, name)])
        ca = issuer is None
        builder = (x509.CertificateBuilder()
                   .subject_name(subject).issuer_name(subject if ca else issuer.subject)
                   .public_key(key.public_key()).serial_number(x509.random_serial_number())
                   .not_valid_before(start).not_valid_after(start + timedelta(minutes=30))
                   .add_extension(x509.BasicConstraints(ca=ca, path_length=0 if ca else None), True))
        if not ca:
            builder = builder.add_extension(x509.SubjectAlternativeName([
                x509.DNSName("localhost"), x509.IPAddress(ip_address("127.0.0.1"))]), False)
        return builder.sign(issuer_key or key, hashes.SHA256())

    ca_key = ec.generate_private_key(ec.SECP256R1())
    ca = cert("MT572 temporary loopback CA", ca_key)
    leaf_key = ec.generate_private_key(ec.SECP256R1())
    leaf = cert("localhost", leaf_key, ca, ca_key)
    pem = serialization.Encoding.PEM
    (project / "test-ca.pem").write_bytes(ca.public_bytes(pem))
    chain = directory / "server.pem"
    chain.write_bytes(leaf.public_bytes(pem) + leaf_key.private_bytes(
        pem, serialization.PrivateFormat.PKCS8, serialization.NoEncryption()))
    context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    context.load_cert_chain(chain)
    chain.unlink()
    return context


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass  # No headers, bodies or credentials in the report.

    def do_GET(self):
        self.server.errors.append("unexpected GET (redirect followed)")
        self.respond(404, {})

    def do_POST(self):
        try:
            self.post()
        except (BrokenPipeError, ConnectionResetError, ConnectionAbortedError, ssl.SSLError):
            # The cancellation and timeout fixtures return after the client has gone.
            if self.path not in ("/cancel/chat/completions", "/timeout/chat/completions"):
                self.server.errors.append("unexpected write failure")
        except Exception as exc:
            self.server.errors.append(type(exc).__name__)

    def post(self):
        case = self.path.split("/")[1]
        self.server.posts[case] += 1
        if case not in POSTS or self.path != f"/{case}/chat/completions":
            self.server.errors.append("unexpected POST path or redirect")
            return self.respond(404, {})
        body = self.rfile.read(int(self.headers["Content-Length"]))
        data = json.loads(body)
        probe = self.server.posts[case] == 1
        if not (self.headers.get_all("Authorization") == ["Bearer " + BEARER]
                and self.headers.get_content_type() == "application/json"
                and BEARER.encode() not in body
                and set(data) == {"model", "messages", "response_format", "max_tokens"}
                and data["model"] == "synthetic-chat"
                and data["response_format"] == {"type": "json_object"}
                and [m["role"] for m in data["messages"]] == ["system", "user"]
                and data["max_tokens"] == (32 if probe else 240)):
            self.server.errors.append("incorrect HTTP headers or Chat Completions payload")
            return self.respond(400, {})
        usage = {"prompt_tokens": 10, "completion_tokens": 4, "total_tokens": 14,
                 "prompt_cache_hit_tokens": 3, "completion_tokens_details": {"reasoning_tokens": 1}}
        if probe:
            content = '{"ok":0}' if case == "bad_probe" else '{"ok":1}'
        else:
            if case == "redirect":
                return self.respond(302, {}, f"https://127.0.0.1:{self.server.server_port}/destination")
            if case in ("unauthorized", "limited"):
                return self.respond(401 if case == "unauthorized" else 429, {"error": "synthetic"})
            if case == "dropped":
                self.connection.shutdown(socket.SHUT_RDWR)
                return
            if case == "timeout":
                time.sleep(9)  # The real gameplay request timeout is 7.5 seconds.
            if case == "cancel":
                (self.server.project / "received").touch()
                time.sleep(0.35)
            if case == "parallel" and json.loads(data["messages"][1]["content"])["message"] == "first":
                time.sleep(0.45)
            if case == "bad_usage":
                usage["total_tokens"] += 1
            content = "invalid JSON" if case == "invalid" else '{"action":"hold","say":"我在这里等你。"}'
        self.respond(200, {"model": data["model"], "usage": usage, "choices": [
            {"finish_reason": "stop", "message": {"role": "assistant", "content": content}}]})

    def respond(self, status, data, location=None):
        body = json.dumps(data, ensure_ascii=False).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        if location:
            self.send_header("Location", location)
        self.end_headers()
        self.wfile.write(body)


def run(godot, temp):
    project = temp / "project"
    project.mkdir()
    (project / "project.godot").write_text(
        'config_version=5\n[application]\nconfig/name="MT572Synthetic"\n', encoding="utf-8")
    for name in SCRIPTS:
        shutil.copyfile(ROOT / "game" / f"{name}.gd", project / f"{name}.gd")
    shutil.copyfile(ROOT / "tools/transport572.gd", project / "transport572.gd")
    tls = make_tls(temp, project)
    with ThreadingHTTPServer(("127.0.0.1", 0), Handler) as server:
        server.socket = tls.wrap_socket(server.socket, server_side=True)
        server.posts, server.errors, server.project = Counter(), [], project
        worker = Thread(target=server.serve_forever, daemon=True)
        worker.start()
        try:
            proc = subprocess.run(
                [str(godot), "--headless", "--path", str(project), "--log-file", str(temp / "run.log"),
                 "--script", "res://transport572.gd", "--", str(server.server_port)],
                capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=85)
        finally:
            server.shutdown()
            worker.join()
    results = [line[5:] for line in proc.stdout.splitlines() if line.startswith("T572 ")]
    if proc.returncode or "SCRIPT ERROR" in proc.stderr or "DONE" not in results:
        print((proc.stdout + proc.stderr).replace(BEARER, "[fixture]"))
        raise SystemExit("Godot transport checks failed")
    if server.errors or server.posts != POSTS:
        raise SystemExit(f"Unexpected HTTP traffic: {server.errors}, counts={dict(server.posts)}")
    return [
        "Phase 5.7.2 | Synthetic offline HTTPS integration | Desktop Godot",
        "Synthetic requests and responses only. No external API, Android device or real credentials.",
        "A temporary localhost certificate is valid for 30 minutes. The OS trust store is unchanged.",
        "The positive cases use a test-only CA in make_http. Production scripts were copied unchanged.",
        "Reproduce with Python 3 + cryptography and python tools/transport572.py --godot <path>",
        "UTC " + datetime.now(timezone.utc).isoformat(timespec="seconds"),
        *[line for line in results if line != "DONE"],
        "Observed HTTP POST counts including the initial connection test",
        " ".join(f"{key}={server.posts[key]}" for key in ["untrusted", "budget", *POSTS]),
        "PASS server observed only the expected POSTs, no HTTP redirect target, GET or replay",
        "PASS synthetic authorization header, JSON body without bearer, model, roles and output limits",
    ]


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", type=Path, default=Path(gettempdir()) /
                        "MT572Kit/Godot_v4.5.1-stable_win64_console.exe")
    parser.add_argument("--record", action="store_true", help="write the passing synthetic report")
    args = parser.parse_args()
    with TemporaryDirectory(prefix="mt572-synthetic-") as temporary:
        report = "\n".join(run(args.godot.resolve(strict=True), Path(temporary))) + "\n"
    print(report, end="")
    if args.record:
        output = ROOT / "evidence/phase572/transport-test.txt"
        output.parent.mkdir(parents=True, exist_ok=True)
        output.write_text(report, encoding="utf-8")
