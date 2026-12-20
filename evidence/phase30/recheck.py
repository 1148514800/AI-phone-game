"""Optional paid dialogue check. Uses observed save data, no simulated provider or game-state writes."""
import datetime, time, hashlib, json, sys, os, tempfile, secrets, getpass
from pathlib import Path
import httpx
from fastapi.testclient import TestClient

p = Path(__file__).resolve().parent
os.chdir(p.parents[1])
sys.path.insert(0, str(Path.cwd()))
from gateway.app import create_app, Query

ledger = json.loads((p/"model/ledger.json").read_text(encoding="utf8"))
rows = json.loads((p/"recall-input.json").read_text(encoding="utf8"))
rows = [r for r in rows if "岚铎" in r["context"]["message"]]
assert len(rows)==5 and len(ledger["usage"])+len(rows)<=20
requests = []
for row in rows:
    req = dict(actor_id=row["actor"], world_id="observed30", plan_id=str(row["version"]),
               request_id=secrets.token_hex(12), save_epoch="reloaded30",
               version=row["version"], ttl=9, context=row["context"])
    Query.model_validate(req)
    requests.append(req)
if "--live" not in sys.argv:
    print("PASS five stored contexts, no external access")
    sys.exit()
out = p/"recall-results.json"
if out.exists():
    raise SystemExit("Already recorded")
key = getpass.getpass("Temporary key: ") if sys.stdin.isatty() else sys.stdin.readline().strip()
assert key
token = secrets.token_urlsafe(32)
trace = []

class Direct(httpx.AsyncHTTPTransport):
    async def handle_async_request(self,request):
        data = json.loads(request.content)
        assert data["thinking"]=={"type":"disabled"} and data["reasoning_effort"]=="low"
        assert data["model"]=="deepseek-flash" and str(request.url)=="https://api.deepseek.com/chat/completions"
        trace.append({"thinking":"disabled","reasoning_effort":"low","model":data["model"]})
        return await super().handle_async_request(request)

report = dict(utc=datetime.datetime.now(datetime.timezone.utc).isoformat(),
              gateway=hashlib.sha256(Path("gateway/app.py").read_bytes()).hexdigest(),
              kind="saved engine dialogue contexts, real HTTPS upstream, no gameplay writes",
              inputs=hashlib.sha256((p/"recall-input.json").read_bytes()).hexdigest(),
              transport=trace, responses=[])
with tempfile.TemporaryDirectory() as td:
    cfg = dict(MT_MODE="cloud",MT_DB=str(Path(td)/"calls.sqlite3"),MT_CHAT_URL="https://api.deepseek.com/chat/completions",
               MT_MODEL="deepseek-flash",MT_PROVIDER_KEY=key,MT_THINKING="disabled",MT_REASONING_EFFORT="low",
               MT_INPUT_USD="0.3",MT_OUTPUT_USD="1.2",MT_CACHED_USD="0.006",
               MT_ACCOUNTS=json.dumps({"trial":dict(token=token,calls=5,budget_micro_usd=10000)}))
    with TestClient(create_app(cfg, transport=Direct(trust_env=False))) as client:
        for row, req in zip(rows,requests):
            t=time.monotonic()
            resp=client.post("/v1/plan",json=req,headers={"Authorization":"Bearer "+token})
            result=resp.json()
            ev=dict(actor=row["actor"], elapsed_ms=round((time.monotonic()-t)*1000), status=resp.status_code,
                    fact_not_sent=row["fact"], action=result.get("action"), say=result.get("say"),
                    receipt=result.get("receipt"),error=result.get("code"))
            report["responses"].append(ev)
            raw=json.dumps(report,ensure_ascii=False,indent=2)
            assert token not in raw and key not in raw and "sk-" not in raw
            out.write_text(raw+"\n",encoding="utf8")
            print(row["actor"],resp.status_code,ev["elapsed_ms"],flush=True)
