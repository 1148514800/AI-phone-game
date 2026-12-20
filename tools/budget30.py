"""Run with tmp/gateway/.venv/Scripts/python.exe -B tools/budget30.py. Loopback only."""
import asyncio
from contextlib import closing
import json
import os
from pathlib import Path
import socket
import sqlite3
import subprocess
import sys
import tempfile
import threading
import time

ROOT = Path(__file__).resolve().parents[1]
ENGINE = ROOT / "tmp/android/engine/Godot_v4.5.1-stable_win64_console.exe"
sys.path.insert(0, str(ROOT))
for name in list(os.environ):
    if name.startswith("MT_"):
        del os.environ[name]

import httpx
import uvicorn
from gateway.app import Query, create_app, timeout_seconds
from gateway.check_phase231 import trip
from gateway.test_app import BOUND, CONTEXT, cloud_reply


def budgets():
    for ttl, expected in [(6, 4), (8, 6), (9, 7), (10, 8), (13, 11)]:
        q = Query(**(BOUND | dict(actor_id="shi", context=trip(), ttl=ttl)))
        assert timeout_seconds(q, True) == expected < ttl - .5
    assert timeout_seconds(Query(**(BOUND | dict(context=CONTEXT, ttl=8))), True) == 6
    print("PASS Cloud budgets for field, legacy, chat, planning and earlier clients")


async def provider(request):
    # MockTransport intercepts every request before any socket or DNS access.
    payload = json.loads(request.content)
    assert payload["model"] == "deepseek-flash"
    assert payload["thinking"] == {"type": "disabled"} and payload["reasoning_effort"] == "low"
    ctx = json.loads(payload["messages"][1]["content"])
    if ctx["kind"] == "plan" and not ctx["status"].get("destination"):
        action = next(key for key in ctx["options"] if key.startswith("east_"))
        return cloud_reply({"action": action, "say": "我想去东边走一趟。"})
    assert ctx["status"]["destination"] == "east_pump"
    if ctx["kind"] == "field":
        await asyncio.sleep(10)
        raise AssertionError("provider deadline missing")
    if ctx.get("message") == "限流样本":
        return httpx.Response(429)
    choice = "talk" if ctx["kind"] == "chat" else "invite_east_pump"
    assert choice in ctx["options"] and choice in ctx["allowed"]
    return cloud_reply({"action": choice, "say": "想和我一起去灯河镇吗？"})


def main():
    budgets()
    work = ROOT / "tmp/budget30"
    work.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=work) as folder, socket.socket() as sock:
        db = Path(folder, "test.sqlite3")
        account = dict(token="budget30-loopback-fixture-only", calls=10, budget_micro_usd=50000)
        cfg = dict(MT_MODE="cloud", MT_DB=str(db), MT_PROVIDER_KEY="fixture-only",
                   MT_CHAT_URL="https://api.deepseek.com/chat/completions", MT_MODEL="deepseek-flash",
                   MT_INPUT_USD="0.5", MT_OUTPUT_USD="2", MT_ACCOUNTS=json.dumps({"test": account}))
        app = create_app(cfg, transport=httpx.MockTransport(provider))
        sock.bind(("127.0.0.1", 0))
        port = sock.getsockname()[1]
        server = uvicorn.Server(uvicorn.Config(app, log_level="error", access_log=False))
        thread = threading.Thread(target=server.run, kwargs={"sockets": [sock]}, daemon=True)
        thread.start()
        try:
            until = time.monotonic() + 6
            while not server.started:
                if not thread.is_alive() or time.monotonic() >= until:
                    raise SystemExit("Loopback server did not start")
                time.sleep(.04)
            result = subprocess.run([ENGINE, "--headless", "--path", "game", "--script",
                                     "tests/budget30_test.gd", "--", str(port), Path(folder, "journey")],
                                    cwd=ROOT, timeout=32,
                                    stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
            output = result.stdout.decode("utf8", errors="replace").replace("\r", "")
            print(output)
            if result.returncode or "ERROR:" in output or "BUDGET30 failures=0" not in output:
                raise SystemExit("Godot budget tests failed")
        finally:
            server.should_exit = True
            thread.join(6)
            if thread.is_alive():
                raise SystemExit("Loopback server did not close")
        with closing(sqlite3.connect(db)) as conn:
            rows = conn.execute("SELECT status, elapsed_ms, charge_nusd FROM calls ORDER BY rowid").fetchall()
        print("Simulated ledger (status, elapsed_ms, charge_nusd)", rows)
        # The first two requests race across independent HTTP connections.
        assert sorted(row[0] for row in rows) == ["ok"] * 8 + ["timeout", "unconfirmed"]
        assert all((status == "ok") == (charge is not None) for status, _, charge in rows)
        print("PASS Budget30 loopback only, 10 simulated ledger rows, no external requests")


if __name__ == "__main__":
    main()
