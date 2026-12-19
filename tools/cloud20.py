"""Local Mock by default. --live runs a limited, opt-in provider probe on a fresh save."""
import argparse
import datetime
import getpass
import hashlib
import json
import os
from pathlib import Path
import secrets
import socket
import sqlite3
import subprocess
import sys
import tempfile
import threading
import time

ROOT = Path(__file__).resolve().parents[1]
PYTHON = ROOT / "tmp/gateway/.venv/Scripts/python.exe"
GODOT = ROOT / "tmp/android/engine/Godot_v4.5.1-stable_win64_console.exe"
HOST = "https://www.sub-coco.org/v1/chat/completions"
MODEL = "deepseek-v4.1-flash"


def run_script(script, case, port, token, key=""):
    # Never forward provider credentials or server configuration to the game process.
    env = {k: os.environ[k] for k in os.environ if not k.startswith("MT_")}
    env.update(MT_TEST_TOKEN=token, MT_TEST_URL=f"http://127.0.0.1:{port}")
    cmd = [str(GODOT), "--headless", "--path", "game", "--script", "tests/"+script+".gd", "--", case]
    result = subprocess.run(cmd, env=env, timeout=125, capture_output=True)
    data = (result.stdout + result.stderr).decode("utf8", "replace").replace(token, "[redacted]")
    if key:
        data = data.replace(key, "[redacted]")
    print(f"{datetime.datetime.now().astimezone().isoformat()} {script} {case} exit={result.returncode}")
    print(data.replace("\r", ""), flush=True)
    return not result.returncode and "PASS " in data and "ERROR:" not in data and "FAIL " not in data


def probe(folder, case, key):
    import uvicorn
    from gateway.app import create_app

    live = case == "live"
    token = secrets.token_urlsafe(32) if live else "mountain-local"
    db = folder / f"{case}.sqlite3"
    env = {"MT_MODE": "mock", "MT_DB": str(db), "MT_MOCK_DELAY_MS": "350",
           "MT_MOCK_FAULT": "decline" if case == "decline" else ""}
    if live:
        env.update(MT_MODE="cloud", MT_CHAT_URL=HOST, MT_MODEL=MODEL, MT_THINKING="disabled",
                   MT_PROVIDER_KEY=key, MT_INPUT_USD="0.5", MT_OUTPUT_USD="2",
                   MT_ACCOUNTS=json.dumps({"field": dict(token=token, calls=3, budget_micro_usd=25000)}))
    with socket.socket() as sock:
        sock.bind(("127.0.0.1", 0))
        port = sock.getsockname()[1]
        server = uvicorn.Server(uvicorn.Config(create_app(env), log_level="error", access_log=False))
        thread = threading.Thread(target=server.run, kwargs={"sockets": [sock]}, daemon=True)
        thread.start()
        try:
            end = time.monotonic() + 8
            while not server.started:
                if not thread.is_alive() or time.monotonic() > end:
                    raise SystemExit("Could not start local gateway")
                time.sleep(0.05)
            ok = run_script("cloud20_field", case, port, token, key)
            if case == "mock":
                ok = run_script("cloud20_guard", case, port, token) and ok
        finally:
            server.should_exit = True
            thread.join(12)
            if thread.is_alive():
                raise SystemExit("Gateway shutdown did not finish")
            if db.is_file():
                with sqlite3.connect(db) as conn:
                    conn.row_factory = sqlite3.Row
                    rows = [dict(r) for r in conn.execute(
                        "SELECT request_id, model, created_utc, status, prompt, cached, completion, "
                        "reasoning, elapsed_ms FROM calls ORDER BY rowid")]
                    print("Server usage", json.dumps(rows), flush=True)
                conn.close()
    return ok


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--live", action="store_true", help="Provider test. Up to 3 billable requests.")
    args = parser.parse_args()
    os.chdir(ROOT)
    sys.path.insert(0, str(ROOT))
    if Path(sys.executable).resolve() != PYTHON.resolve():
        if not PYTHON.exists():
            raise SystemExit("Prepare tmp/gateway/.venv first (gateway/README.md)")
        allowed = {"MT_PROVIDER_KEY"} if args.live else set()
        env = {k: os.environ[k] for k in os.environ if not k.startswith("MT_") or k in allowed}
        return subprocess.call([str(PYTHON), __file__, *sys.argv[1:]], env=env)
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    key = ""
    if args.live:
        print("Opt-in live test", HOST, MODEL, "up to 3 provider requests, example rates only.", flush=True)
        key = os.environ.pop("MT_PROVIDER_KEY", "").strip()
        if not key and sys.stdin.isatty():
            key = getpass.getpass("Provider key for temporary gateway (hidden) ").strip()
        if not key:
            raise SystemExit("No provider authorization, skipped")
    for name in tuple(os.environ):
        if name.startswith("MT_"):
            del os.environ[name]
    for path in ("game/ai.gd", "game/guild.gd", "game/tests/cloud20_field.gd", "gateway/app.py"):
        print(hashlib.sha256(Path(path).read_bytes()).hexdigest(), path)
    with tempfile.TemporaryDirectory(prefix="cloud20-") as temp:
        if args.live:
            return int(not probe(Path(temp), "live", key))
        print("Offline testing only. No live provider.", flush=True)
        unit = subprocess.run([sys.executable, "-m", "unittest", "gateway.check_phase20", "-v"],
                              env={**os.environ, "MT_TLS_GODOT_TEST": "1", "PYTHONUTF8": "1"})
        ok = probe(Path(temp), "mock", "")
        refused = probe(Path(temp), "decline", "")
        passed = ok and refused and unit.returncode == 0
        print("PASS Cloud20 offline" if passed else "FAIL Cloud20 offline")
        return int(not passed)


if __name__ == "__main__":
    raise SystemExit(main())
