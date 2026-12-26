"""Opt-in paid comparison. Run with gateway requirements and openssl on PATH.
Use --live-stdin with a private input pipe, or --live to enter the key at a TTY.
The game uses /v1 directly in one run and a separate local TLS gateway in the
other. 6 direct attempts including the probe + at most 5 gateway completions.
"""
import argparse, getpass, hashlib, json, os, secrets, socket, subprocess, sys, tempfile, threading, time
from pathlib import Path
from zipfile import ZipFile
import httpx
import uvicorn

root = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(root))
from gateway import app
from gateway.serve_https import configuration

def run():
    parser = argparse.ArgumentParser()
    paid = parser.add_mutually_exclusive_group(required=True)
    paid.add_argument("--live", action="store_true")
    paid.add_argument("--live-stdin", action="store_true")
    parser.add_argument("--apk", type=Path, default=root/"dist/Phase5.7.2/MountainTraveler-Phase5.7.2.apk")
    parser.add_argument("--autonomy",action="store_true")
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()
    if args.out.exists(): raise ValueError("Choose a new output path.")
    godot = os.environ.get("GODOT", "godot")
    fixture = root/"evidence/phase52/harbor51.sav"
    key = sys.stdin.readline().strip() if args.live_stdin and not sys.stdin.isatty() else getpass.getpass()
    if not key: return 1
    token = secrets.token_urlsafe(32)
    with tempfile.TemporaryDirectory(prefix="compare572-") as td, socket.socket() as sock:
        folder = Path(td)
        sock.bind(("127.0.0.1", 18156))
        pack, pem, cert, cfg = [folder/name for name in ("trial.zip","socket.key","server.crt","req.cnf")]
        with ZipFile(args.apk) as src, ZipFile(pack,"w") as z:
            for path in src.namelist():
                if path.startswith("assets/"): z.writestr(path[7:],src.read(path))
            z.write(root/"tools/paired572.gd","tests/paired572.gd")
        cfg.write_text("[req]\ndistinguished_name=dn\n[dn]\n")
        subprocess.run(["openssl","req","-newkey","rsa:2048","-x509","-nodes","-days","1","-config",str(cfg),
                        "-subj","/CN=localhost","-addext","subjectAltName=DNS:localhost","-keyout",str(pem),
                        "-out",str(cert)],capture_output=True,timeout=20,check=True)
        accounts = {"comparison":{"token":token,"calls":5,"budget_micro_usd":150000}}
        settings = dict(MT_MODE="cloud", MT_CHAT_URL="https://api.deepseek.com/chat/completions",
                        MT_THINKING="disabled", MT_REASONING_EFFORT="low", MT_MODEL="deepseek-flash",
                        MT_INPUT_USD="1", MT_CACHED_USD="1", MT_OUTPUT_USD="2", MT_PROVIDER_KEY=key,
                        MT_ACCOUNTS=json.dumps(accounts), MT_TLS_KEY_FILE=str(pem), MT_TLS_CERT_FILE=str(cert),
                        MT_PORT="18156", MT_DB=str(folder/"usage.sqlite"))
        config = configuration(settings)
        config.app = app.create_app(settings,transport=httpx.AsyncHTTPTransport(trust_env=False))
        server=uvicorn.Server(config)
        thread=threading.Thread(target=server.run,kwargs={"sockets":[sock]},daemon=True)
        thread.start()
        try:
            deadline=time.monotonic()+12
            while not server.started and time.monotonic()<deadline: time.sleep(.05)
            assert server.started
            with args.out.open("x",encoding="utf8") as report:
                print(json.dumps({"apk_sha256":hashlib.sha256(args.apk.read_bytes()).hexdigest(),
                                  "test":"real direct /v1 vs real private gateway /chat/completions",
                                  "fixture":fixture.name}),file=report,flush=True)
                for channel in ("direct","gateway"):
                    env={k:v for k,v in os.environ.items() if not k.startswith("MT_")}
                    if channel=="direct": env["MT_PROVIDER_KEY"]=key
                    else: env["MT_TEST_TOKEN"]=token
                    cmd=[godot,"--headless","--main-pack",str(pack),"--script","tests/paired572.gd",
                         "--",channel,folder.as_posix(),fixture.as_posix(),cert.as_posix(),"auto" if args.autonomy else "chat"]
                    proc=subprocess.run(cmd,env=env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,timeout=105)
                    lines=proc.stdout.decode("utf8","replace").splitlines()
                    for line in lines:
                        if key in line or token in line: raise ValueError("Refused sensitive output")
                        if line.startswith("PAIR572 "):
                            data=json.loads(line[8:])
                            print(json.dumps(data,ensure_ascii=False),file=report,flush=True)
                            print(channel,data.get("actor",""),data.get("reason",data.get("state",data.get("accepted","-"))))
                        elif "ERROR:" in line: print(line[:160])
                    if proc.returncode: return proc.returncode
        finally:
            server.should_exit=True
            thread.join(12)
    return 0

if __name__=="__main__": sys.exit(run())
