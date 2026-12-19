"""Run opt-in live integration scenarios through a temporary loopback-only server."""
import argparse
import datetime
import getpass
import json
import os
from pathlib import Path
import secrets
import socket
import sqlite3
import subprocess
import sys
import time

root=Path(__file__).resolve().parents[1]
os.chdir(root)
out=Path("evidence/phase11")
tmp=Path("tmp/ph11")
out.mkdir(exist_ok=True,parents=True)
tmp.mkdir(exist_ok=True,parents=True)

def run():
    parser=argparse.ArgumentParser()
    parser.add_argument("--url", required=True)
    parser.add_argument("--model", required=True)
    parser.add_argument("--cases",nargs="+",choices=["scout","gather","autonomy"],required=True)
    parser.add_argument("--thinking",default="disabled")
    args=parser.parse_args()
    if not args.url.startswith("https://") or not sys.stdin.isatty():
        raise SystemExit("HTTPS and a non-echoing interactive console required")
    provider=getpass.getpass("Enter provider key: ")
    if not provider: raise SystemExit("Missing key")
    # The game process only ever receives a short-lived local test-account token.
    login=secrets.token_urlsafe(32)
    db=tmp/"real.sqlite3"
    with socket.socket() as sock:
        sock.bind(("127.0.0.1",0))
        port=sock.getsockname()[1]
    test_env={k:v for k,v in os.environ.items() if not k.startswith("MT_")}
    env=dict(test_env, MT_MODE="cloud",MT_CHAT_URL=args.url,MT_MODEL=args.model,MT_DB=str(db),
             MT_PROVIDER_KEY=provider,MT_THINKING=args.thinking,MT_INPUT_USD="0.5",MT_OUTPUT_USD="2",
             MT_ACCOUNTS=json.dumps({"field":{"token":login,"calls":6,"budget_micro_usd":50000}}))
    proc=subprocess.Popen([sys.executable,"-m","uvicorn","app:app","--app-dir","gateway",
                          "--host","127.0.0.1","--port",str(port),"--log-level","error"],
                          env=env,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
    test_env.update(MT_TEST_URL=f"http://127.0.0.1:{port}",MT_TEST_TOKEN=login)
    failed=False
    try:
        for i in range(100):
            if proc.poll() is not None: raise SystemExit("Local gateway could not start")
            try:
                with socket.create_connection(("127.0.0.1",port),timeout=0.2): break
            except OSError: time.sleep(0.1)
        else: raise SystemExit("Local startup timeout")
        for case in args.cases:
            script="tests/cloud_live.gd" if case!="autonomy" else "tests/field_live.gd"
            result=subprocess.run(["tmp/android/engine/Godot_v4.5.1-stable_win64_console.exe",
                    "--headless","--path","game","--script",script,"--",case,"chat" if case=="gather" else "event"],
                    env=test_env,timeout=45,capture_output=True)
            stamp=datetime.datetime.now().astimezone().isoformat()
            report=(result.stdout+result.stderr).decode("utf8","replace").replace(provider,"*").replace(login,"*")
            line=f"{stamp} {args.model} / {case} exit={result.returncode}\n"+report.replace("\r","")
            with (out/"cloud-live.txt").open("a",encoding="utf8") as f: f.write(line+"\n")
            print(line,flush=True)
            if result.returncode or "PASS " not in report or "ERROR:" in report:
                failed=True
                break
    finally:
        time.sleep(1)
        proc.terminate()
        proc.wait(timeout=10)
        if db.exists():
            with sqlite3.connect(db) as conn:
                conn.row_factory=sqlite3.Row
                rows=[dict(r) for r in conn.execute("SELECT request_id, model, created_utc, status, prompt, cached, completion, reasoning, elapsed_ms FROM calls ORDER BY rowid")]
            (out/"usage.json").write_text(json.dumps(rows,indent=2),encoding="utf8")
    sys.exit(1 if failed else 0)

if __name__=="__main__":
    run()
