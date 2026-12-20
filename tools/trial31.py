"""Matched desktop trials of the real APK resources via private loopback TLS."""
import sys, os, subprocess, threading, tempfile, json, socket, time, getpass, secrets, hashlib, sqlite3, datetime
from pathlib import Path
from zipfile import ZipFile
from contextvars import ContextVar
from contextlib import closing
import httpx, uvicorn

root=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(root))
os.chdir(root)
from gateway import app as gateway
from gateway.serve_https import configuration

live=("--live" in sys.argv or "--live-stdin" in sys.argv)
version="3.1"
apk=Path(f"dist/Phase{version}/MountainTraveler-Phase{version}.apk")
driver=Path("game/tests/trial31.gd")
pack=Path(f"tmp/ph31/{version}.zip")
pack.parent.mkdir(parents=True,exist_ok=True)
with ZipFile(apk) as src, ZipFile(pack,"w") as z:
    for n in src.namelist():
        if n.startswith("assets/"): z.writestr(n[7:],src.read(n))
    z.write(driver,"tests/trial31.gd")
with ZipFile(apk) as src, ZipFile(pack) as z:
    assets=[n for n in src.namelist() if n.startswith("assets/")]
    assert all(z.read(n[7:])==src.read(n) for n in assets)

out=Path("evidence/phase31/model" if live else "tmp/ph31/mock")
out.mkdir(exist_ok=True,parents=True)
# This is a copy of the previous automated journey, never a personal save.
snapshot=Path(os.environ.get("MT_AUTOMATED_SAVE","tmp/ph30/snapshot/000000000134.sav"))
expected="41c97c97d56181fedeba699ef31738c298c8f815258a2f5c34d1e414cd42f379"
assert hashlib.sha256(snapshot.read_bytes()).hexdigest()==expected
key=""
token="mountain-local"
duration=97 if live or "--full" in sys.argv else 16
limit=20
if live:
    if (out/"ledger.json").exists(): raise SystemExit("Already recorded")
    print("DeepSeek official / deepseek-flash / disabled + low. Max 20 decisions. Build", version,flush=True)
    token=secrets.token_urlsafe(32)
    if "--live-stdin" in sys.argv and not sys.stdin.isatty():
        key=sys.stdin.readline().strip()
    else:
        if not sys.stdin.isatty(): raise SystemExit("Need a terminal")
        key=getpass.getpass("Server credential (hidden) ").strip()
    if not key: raise SystemExit("No authorization")

clock=time.perf_counter
timings={}
current=ContextVar("request")
class TimedLedger(gateway.Ledger):
    def reserve(self,name,limits,rid,model,reserve):
        current.set(rid)
        t=clock()
        super().reserve(name,limits,rid,model,reserve)
        timings[rid]={"reserve_ms":round((clock()-t)*1000,2)}
    def finish(self,name,rid,*a):
        t=clock()
        super().finish(name,rid,*a)
        timings[rid]["settle_ms"]=round((clock()-t)*1000,2)
gateway.Ledger=TimedLedger

class Upstream(httpx.AsyncHTTPTransport):
    async def handle_async_request(self,request):
        t=clock()
        payload=json.loads(request.content)
        assert str(request.url)=="https://api.deepseek.com/chat/completions"
        assert payload["model"]=="deepseek-flash" and payload["thinking"]=={"type":"disabled"} and payload["reasoning_effort"]=="low"
        row=timings[current.get()]
        row.update(thinking="disabled",reasoning_effort="low",body_bytes=len(request.content))
        async def trace(name,info):
            if name.endswith(("connect_tcp.complete","start_tls.complete","send_request_body.complete","receive_response_headers.complete")):
                row[name]=round((clock()-t)*1000,2)
        request.extensions["trace"]=trace
        try:
            r=await super().handle_async_request(request)
            row["http_status"]=r.status_code
            await r.aread()
            if r.status_code==200:
                data=r.json()
                row["model_label"]=data.get("model","")[:80]
                choice=data.get("choices",[{}])[0]
                row["reasoning_nonempty"]=bool(choice.get("message",{}).get("reasoning_content"))
                row["finish"]=choice.get("finish_reason")
                raw=choice.get("message",{}).get("content","")
                if isinstance(raw,str) and key not in raw and token not in raw and "sk-" not in raw.lower():
                    row["answer"]=raw[:480]
            return r
        finally:
            row["upstream_ms"]=round((clock()-t)*1000,2)

def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
when=datetime.datetime.now(datetime.timezone.utc).isoformat()
with tempfile.TemporaryDirectory(prefix="field31-") as td,socket.socket() as sock:
    folder=Path(td)
    copy=folder/"observed"
    copy.mkdir()
    (copy/"000000000134.sav").write_bytes(snapshot.read_bytes())
    sock.bind(("127.0.0.1",0))
    port=sock.getsockname()[1]
    cert=folder/"server.crt"
    pem=folder/"server.key"
    cfg=folder/"req.cnf"
    cfg.write_text("[req]\ndistinguished_name=dn\n[dn]\n")
    subprocess.run(["openssl","req","-newkey","rsa:2048","-x509","-nodes","-days","1","-config",str(cfg),"-subj","/CN=localhost","-addext","subjectAltName=IP:127.0.0.1","-keyout",str(pem),"-out",str(cert)],capture_output=True,timeout=25,check=True)
    db=folder/"calls.sqlite3"
    config=dict(MT_MODE="mock",MT_TLS_KEY_FILE=str(pem),MT_TLS_CERT_FILE=str(cert),MT_PORT=str(port),MT_DB=str(db))
    if live:
        config.update(MT_MODE="cloud",MT_CHAT_URL="https://api.deepseek.com/chat/completions",MT_MODEL="deepseek-flash",
            MT_PROVIDER_KEY=key,MT_THINKING="disabled",MT_REASONING_EFFORT="low",
            MT_INPUT_USD="0.3",MT_OUTPUT_USD="1.2",MT_CACHED_USD="0.006",
            MT_ACCOUNTS=json.dumps({"trial":dict(token=token,calls=limit,budget_micro_usd=25000)}))
    conf=configuration(config)
    conf.app=gateway.create_app(config,transport=Upstream(trust_env=False,limits=httpx.Limits(keepalive_expiry=30)))
    server=uvicorn.Server(conf)
    thread=threading.Thread(target=server.run,kwargs={"sockets":[sock]},daemon=True)
    thread.start()
    try:
        start=clock()
        while not server.started and clock()-start<10: time.sleep(.05)
        assert server.started
        env={k:v for k,v in os.environ.items() if not k.startswith("MT_")}
        env.update(MT_SNAPSHOT=copy.resolve().as_posix(),MT_TEST_CERT=str(cert),MT_TEST_URL=f"https://127.0.0.1:{port}",MT_TEST_TOKEN=token,MT_TRIAL_LIMIT=str(limit),MT_SECONDS=str(duration))
        cmd=["tmp/android/engine/Godot_v4.5.1-stable_win64_console.exe","--headless","--main-pack",str(pack),"--script","tests/trial31.gd","--","live" if live else "mock"]
        with subprocess.Popen(cmd,env=env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT) as proc,(out/"engine.txt").open("w",encoding="utf8") as stream:
            for line in proc.stdout:
                msg=line.decode("utf8","replace").strip().replace(token,"[redacted]").replace(str(folder),"[temp]")
                if key: msg=msg.replace(key,"[redacted]")
                if not msg: continue
                print(msg,file=stream,flush=True)
                if msg.startswith("TRACE "):
                    e=json.loads(msg[6:])
                    if e["kind"] in ("request","accepted","outcome","join","return"):
                        print(e["game_s"],e["kind"],e.get("actor"),e.get("reason",e.get("choice","")),flush=True)
                elif "ERROR" in msg or "PASS" in msg: print(msg[:130],flush=True)
            rc=proc.wait(timeout=20)
    finally:
        server.should_exit=True
        thread.join(20)
    assert not thread.is_alive()
    with closing(sqlite3.connect(db)) as c:
        c.row_factory=sqlite3.Row
        usage=[dict(x) for x in c.execute("SELECT request_id,created_utc,model,status,prompt,completion,reasoning,cached,elapsed_ms,charge_nusd FROM calls ORDER BY rowid")]
    assert len(usage)<=limit
    meta=dict(snapshot=expected,start=when,version=version,mode=config["MT_MODE"],duration=duration,limit=limit,assets_verified=len(assets),exit=rc,
        files={p.as_posix():sha(p) for p in (apk,driver,Path("tools/trial31.py"),Path("gateway/app.py"),Path("gateway/ledger.py"))},usage=usage,transport=timings)
    (out/"ledger.json").write_text(json.dumps(meta,ensure_ascii=False,indent=2),encoding="utf8")
    print("Gateway stopped",len(usage),"requests",sum(r["status"]=="ok" for r in usage),"OK")
sys.exit(rc)
