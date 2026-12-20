"""Run an opt-in parallel field comparison. Use the project gateway venv."""
from pathlib import Path
import datetime, getpass, hashlib, json, os, secrets, socket, sqlite3, subprocess, sys, tempfile, threading, time

ROOT = Path(__file__).resolve().parents[1]
os.chdir(ROOT)
sys.path.insert(0,str(ROOT))
from gateway.app import create_app
import uvicorn
from zipfile import ZipFile

APK=Path("dist/Phase2.3/MountainTraveler-Phase2.3.apk")
PACK=Path("tmp/ph23/field.zip")
DRIVER=Path("game/tests/valley23.gd")

def package():
    PACK.parent.mkdir(exist_ok=True,parents=True)
    with ZipFile(APK) as src, ZipFile(PACK, "w") as replay:
        assets=[n for n in src.namelist() if n.startswith("assets/") and not n.endswith("/")]
        assert "assets/project.binary" in assets and not any(k.startswith("assets/tests/") for k in assets)
        for n in assets: replay.writestr(n[7:], src.read(n))
        replay.write(DRIVER,"tests/valley23.gd")
    with ZipFile(APK) as src, ZipFile(PACK) as replay:
        assert all(replay.read(n[7:])==src.read(n) for n in assets)
    return len(assets)

def main():
    live = "--live" in sys.argv
    limit = int(os.environ.get("MT_TRIAL_LIMIT","20"))
    assert 1 <= limit <= 20
    count=package()
    out=ROOT/("evidence/phase23/model" if live else "tmp/ph23/comparison-mock")
    out.mkdir(exist_ok=True,parents=True)
    key=""
    token=secrets.token_urlsafe(27) if live else "mountain-local"
    if live:
        print("Live field comparison. sub-coco.org, deepseek-v4.1-flash. Maximum",limit,flush=True)
        key=os.environ.pop("MT_PROVIDER_KEY","").strip()
        if not key and sys.stdin.isatty():
            key=getpass.getpass("Temporary provider credential (hidden) ").strip()
        if not key: raise SystemExit("No authorization")
    started=datetime.datetime.now().astimezone().isoformat()
    inputs=[p for p in Path("game").glob("*.gd")]+[APK,DRIVER,Path("tools/valley23.py"),Path("gateway/app.py"),Path("gateway/ledger.py")]
    hashes={str(p.as_posix()):hashlib.sha256(p.read_bytes()).hexdigest() for p in inputs}
    with tempfile.TemporaryDirectory(prefix="valley23-") as td, socket.socket() as sock:
        db=Path(td)/"field.sqlite3"
        config={"MT_MODE":"mock","MT_DB":str(db)}
        if live:
            config.update(MT_MODE="cloud",MT_CHAT_URL="https://www.sub-coco.org/v1/chat/completions",MT_MODEL="deepseek-v4.1-flash",
                MT_THINKING="disabled",MT_PROVIDER_KEY=key,MT_INPUT_USD="0.5",MT_OUTPUT_USD="2",
                MT_ACCOUNTS=json.dumps({"valley":dict(token=token,calls=limit,budget_micro_usd=30000)}))
        sock.bind(("127.0.0.1",0))
        port=sock.getsockname()[1]
        server=uvicorn.Server(uvicorn.Config(create_app(config),log_level="error",access_log=False))
        thread=threading.Thread(target=server.run,kwargs={"sockets":[sock]},daemon=True)
        thread.start()
        end=time.monotonic()+12
        try:
            while not server.started and time.monotonic()<end: time.sleep(0.05)
            assert server.started
            env={k:v for k,v in os.environ.items() if not k.startswith("MT_")}
            env.update(MT_TEST_URL=f"http://127.0.0.1:{port}",MT_TEST_TOKEN=token,MT_TRIAL_LIMIT=str(limit))
            cmd=["tmp/android/engine/Godot_v4.5.1-stable_win64_console.exe","--headless","--main-pack",str(PACK),"--script","tests/valley23.gd","--","live" if live else "mock"]
            with subprocess.Popen(cmd,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,env=env) as game, (out/"engine.txt").open("w",encoding="utf8") as logs:
                for line in game.stdout:
                    text=line.decode("utf8","replace").strip().replace(token,"[redacted]")
                    if key: text=text.replace(key,"[redacted]")
                    if not text: continue
                    logs.write(text+"\n")
                    logs.flush()
                    if text.startswith("TRACE "):
                        event=json.loads(text[6:])
                        if event["kind"] in ("request","accepted","join","return","outcome"):
                            print(event["game_s"],event["kind"],event["actor"],event.get("choice",event.get("reason","")),flush=True)
                    elif "ERROR" in text or "PASS " in text: print(text[:140],flush=True)
                status=game.wait(timeout=15)
        finally:
            server.should_exit=True
            thread.join(15)
        assert not thread.is_alive()
        with sqlite3.connect(db) as conn:
            conn.row_factory=sqlite3.Row
            usage=[dict(row) for row in conn.execute("SELECT request_id,model,created_utc,status,prompt,completion,reasoning,cached,elapsed_ms FROM calls ORDER BY rowid")]
        conn.close()
        meta=dict(assets_verified=count,start=started,mode=config["MT_MODE"],exit=status,command=cmd,limit=limit,files=hashes,usage=usage)
        (out/"ledger.json").write_text(json.dumps(meta,ensure_ascii=False,indent=2),encoding="utf8")
        print("Gateway stopped. Calls",len(usage),"successful",sum(i["status"]=="ok" for i in usage),flush=True)
        return status

if __name__=="__main__":
    sys.exit(main())
