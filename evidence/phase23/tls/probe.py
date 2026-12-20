"""One untargeted planning request per fresh game. Local TLS, no public deployment."""
import json, sys, subprocess, ssl, os, socket, threading, time, tempfile, hashlib, secrets, sqlite3, getpass
from pathlib import Path
from zipfile import ZipFile
folder=Path(__file__).resolve().parent
root=folder.parents[2]
os.chdir(root)
sys.path.insert(0,str(root))
import uvicorn
from gateway.serve_https import configuration

apk=Path("dist/Phase2.3/MountainTraveler-Phase2.3.apk")
pack=Path("tmp/ph23/first-trip.zip")
pack.parent.mkdir(exist_ok=True,parents=True)
with ZipFile(apk) as src, ZipFile(pack,"w") as z:
    for n in src.namelist():
        if n.startswith("assets/"): z.writestr(n[7:],src.read(n))
    z.write("game/tests/valley23.gd","tests/valley23.gd")
    z.write(folder/"journey.gd","tests/journey.gd")
with ZipFile(apk) as src, ZipFile(pack) as z:
    assets=[f for f in src.namelist() if f.startswith("assets/")]
    assert all(src.read(f)==z.read(f[7:]) for f in assets)
live="--live" in sys.argv
fixture="--fixture-invite" in sys.argv
if fixture:
    if live: raise SystemExit("Fixture cannot run with a provider")
    # Explicit offline contract test. Only the Mock endpoint is substituted.
    import importlib
    module=importlib.import_module("gateway.app")
    def test_invitation(ctx):
        assert "invite_survey" in ctx.options
        return {"action":"invite_survey","say":"我去北门查水槽，一起吗？"}
    module.mock_choice=test_invitation
    print("SCRIPTED MOCK invitation. No provider.")
limit=5 if live else 1
key=""
token="mountain-local"
out=folder/("fast" if live else "invite-fixture" if fixture else "mock")
out.mkdir(exist_ok=True)
if live:
    token=secrets.token_urlsafe(30)
    print("One decision per new journey. At most",limit,"requests. Stop after confirmed shared report.")
    key=os.environ.pop("MT_PROVIDER_KEY","").strip()
    if not key and sys.stdin.isatty(): key=getpass.getpass("Temporary provider credential (hidden) ").strip()
    if not key: raise SystemExit("Missing authorization")
with tempfile.TemporaryDirectory(prefix="walk23-") as td, socket.socket() as sock:
    work=Path(td)
    sock.bind(("127.0.0.1",0))
    port=sock.getsockname()[1]
    cert=work/"server.crt"
    pem=work/"server.key"
    cfg=work/"req.cnf"
    cfg.write_text("[req]\ndistinguished_name=dn\n[dn]\n")
    subprocess.run(["openssl","req","-newkey","rsa:2048","-x509","-nodes","-days","1","-config",str(cfg),"-subj","/CN=localhost","-addext","subjectAltName=IP:127.0.0.1","-keyout",str(pem),"-out",str(cert)],capture_output=True,timeout=25,check=True)
    db=work/"calls.sqlite3"
    config=dict(MT_MODE="mock",MT_TLS_KEY_FILE=str(pem),MT_TLS_CERT_FILE=str(cert),MT_PORT=str(port),MT_DB=str(db))
    if live:
        config.update(MT_MODE="cloud",MT_CHAT_URL="https://www.sub-coco.org/v1/chat/completions",MT_MODEL="deepseek-v4.1-flash",MT_PROVIDER_KEY=key,
                      MT_REASONING_EFFORT="none",MT_INPUT_USD="0.5",MT_OUTPUT_USD="2",
                      MT_ACCOUNTS=json.dumps({"expedition":dict(token=token,calls=limit,budget_micro_usd=22000)}))
    conf=configuration(config)
    conf.log_level="error"
    server=uvicorn.Server(conf)
    th=threading.Thread(target=server.run,kwargs={"sockets":[sock]},daemon=True)
    th.start()
    results=[]
    then=time.monotonic()
    try:
        while not server.started and time.monotonic()-then<12: time.sleep(.05)
        assert server.started
        env={k:v for k,v in os.environ.items() if not k.startswith("MT_")}
        env.update(MT_TEST_CERT=str(cert),MT_TEST_URL=f"https://127.0.0.1:{port}",MT_TEST_TOKEN=token)
        for attempt in range(limit):
            if attempt: time.sleep(max(0,12.2-(time.monotonic()-then)))
            then=time.monotonic()
            cmd=["tmp/android/engine/Godot_v4.5.1-stable_win64_console.exe","--headless","--main-pack",str(pack),"--script","tests/journey.gd","--","live" if live else "mock"]
            p=subprocess.run(cmd,env=env,capture_output=True,timeout=100)
            log=(p.stdout+p.stderr).decode("utf8","replace").replace("\r","").replace(str(work),"[temporary]").replace(token,"[redacted]")
            if key: log=log.replace(key,"[redacted]")
            (out/f"journey-{attempt+1:02}.txt").write_text(log,encoding="utf8")
            rows=[json.loads(x[6:]) for x in log.splitlines() if x.startswith("TRACE ")]
            if "ERROR:" in log or p.returncode not in (0,1) or not rows:
                print("Driver stopped",p.returncode)
                break
            result=next((x for x in rows if x['kind']=="outcome"),{})
            with sqlite3.connect(db) as c:
                c.row_factory=sqlite3.Row
                usage=[dict(x) for x in c.execute("SELECT request_id,created_utc,model,status,prompt,completion,reasoning,cached,elapsed_ms FROM calls ORDER BY rowid")]
            c.close()
            assert len(usage)<=limit
            turn=next((r for r in rows if r["kind"]=="decision"),{})
            if turn:
                assert turn["id"]==result["id"]==usage[-1]["request_id"] and usage[-1]["status"]=="ok"
                if live:
                    assert turn["source"]=="cloud" and turn["receipt"]["request_id"]==turn["id"]
                    assert all(turn["receipt"][k]==usage[-1][k] for k in ("model","prompt","completion","reasoning","cached"))
                else: assert turn["source"]=="mock" and not turn["receipt"]
            row=dict(index=attempt+1,exit=p.returncode,reason=result.get("reason"),action=turn.get("choice"),ended=rows[-1]["kind"],shared=rows[-1].get("shared_reports",0),finished=rows[-1].get("finished",False))
            print(row,flush=True)
            results.append(row)
            (out/"summary.json").write_text(json.dumps({"apk":hashlib.sha256(apk.read_bytes()).hexdigest(),"assets":len(assets),"temporary_loopback_tls":True,"scripted_invite":fixture,"mode":config["MT_MODE"],"effort":config.get("MT_REASONING_EFFORT"),"attempts":results,"usage":usage},ensure_ascii=False,indent=2),encoding="utf8")
            if (row["shared"] and row["finished"]) or row["reason"] in ("auth","upstream_auth","quota","upstream_rate","upstream_http"): break
    finally:
        server.should_exit=True
        th.join(12)
assert results and not th.is_alive()
if fixture: assert results[0]["finished"] and results[0]["shared"]==1
print("Stopped. TLS server released. Shared reports",sum(r["shared"] for r in results))
