"""Read-only audit, with an offline viewer. No network or credentials required."""
from pathlib import Path
from hashlib import sha256
from statistics import median
from html import escape
import json

BASE = Path(__file__).resolve().parent
ROOT = BASE.parents[1]
OUT = ROOT / "dist/Phase3.0"
people = dict(tao="陶茵", xia="夏芒", shi="石遥", mi="弥朔", wu="乌澈")
def read(filename):
    return json.loads((BASE/filename).read_text(encoding="utf8"))
def digest(p):
    return sha256(p.read_bytes()).hexdigest()
def subset(kind):
    return [e for e in events if e["kind"]==kind]
def index(seq, key="id"):
    result = {e[key]:e for e in seq}
    assert len(result)==len(seq)
    return result

ledger = read("model/ledger.json")
log = (BASE/"model/engine.txt").read_text(encoding="utf8")
assert "PASS trace integrity" in log and "ERROR:" not in log and ledger["mode"]=="cloud"
events = [json.loads(line[6:]) for line in log.splitlines() if line.startswith("TRACE ")]
assert events[0]["participants"] and events[-1]["saved"] and events[-1]["commission"]=="pump"
assert all(e["team"]=="" for e in subset("request"))
assert not any(e["event"]=="join" for e in subset("memory"))
clients = index(subset("request"))
bills = index(ledger["usage"], "request_id")
results, accepted = index(subset("outcome")),index(subset("accepted"))
disconnected = subset("offline")[0]["game_s"]
assert clients.keys()==bills.keys()==results.keys()==ledger["transport"].keys()
assert set(accepted)=={i for i,r in results.items() if r["reason"]=="ok"}
assert len(clients)==15 and len(accepted)==14
for k,v in ledger["files"].items():
    if k.endswith(".apk"): continue
    assert digest(BASE/"model/gateway-first.txt" if k=="gateway/app.py" else ROOT/k)==v
for key,bill in bills.items():
    tr=ledger["transport"][key]
    assert bill["model"]==tr["model_label"]=="deepseek-flash" and tr["http_status"]==200
    assert bill["status"]=="ok" and bill["reasoning"]==0 and not tr["reasoning_nonempty"]
    assert tr["thinking"]=="disabled" and tr["reasoning_effort"]=="low"
    assert clients[key]["actor"]==results[key]["actor"]
    if key in accepted:
        a=accepted[key]
        assert a["actor"]==clients[key]["actor"] and a["choice"] in clients[key]["allowed"]
        assert a["receipt"]["request_id"]==key and all(bill[k]==v for k,v in a["receipt"].items())
        assert a["wait_frames"]>0
    else:
        assert results[key]["reason"]=="cancelled"
reunions=index(subset("reunion"),"actor")
assert set(reunions)==set(people)
trips=[]
for rid,a in accepted.items():
    choice=a["choice"].removeprefix("invite_")
    if choice not in ("east_inn","east_pump","east_reed","east_wax","east_forge","east_vault","east_cache","east_echo"):
        continue
    assert choice in a["jobs"] and "east_market" in a["jobs"] and "east_home" in a["jobs"]
    assert clients[rid]["mode"]!="chat" and "decline" in clients[rid]["allowed"]
    stops=[]
    after=a["game_s"]
    for key in ["east_pier",choice,"east_market","east_home"]:
        e=next(x for x in subset("memory") if x["actor"]==a["actor"] and
               x["event"]==key and x["game_s"]>=after and x["mission"]==choice)
        assert (e["at"][0]>=80)==(key!="east_home")
        after=e["game_s"]
        stops.append([after,e["text"],e["at"]])
    assert e["state"]["relations"].get("smith",0)>=1
    trips.append(dict(actor=a["actor"],selected=a["game_s"],choice=a["choice"],id=rid,
                      words=a["say"],stops=stops,tool=e["state"]["tool"],xp=e["state"]["xp"],
                      completed_online=after<disconnected))
assert len(trips)==5 and sum(r["completed_online"] for r in trips)==2
recheck=read("recall-results.json")
initial=read("recall-input.json")
final=read("recall-final.json")
assert final["previous"]==next(v for k,v in ledger["files"].items() if k.endswith(".apk"))
assert digest(ROOT/"gateway/app.py")==recheck["gateway"]
assert digest(BASE/"recall-input.json")==recheck["inputs"]
if (OUT/"MountainTraveler-Phase3.0.apk").exists():
    assert digest(OUT/"MountainTraveler-Phase3.0.apk")==final["apk"]
assert len(initial)==len(final["rows"])==10
responses=index(recheck["responses"],"actor")
assert responses.keys()==set(people)
for q in recheck["transport"]:
    assert q==dict(model="deepseek-flash",thinking="disabled",reasoning_effort="low")
assert len(recheck["transport"])==5
assert len(set(bills)|{r["receipt"]["request_id"] for r in responses.values()})==20
missing=[]
for old,new in zip(initial,final["rows"]):
    assert old["seed"]==new["seed"]==events[0]["seed"] and old["actor"]==new["actor"]
    if "岚铎" not in old["context"]["message"]:
        assert old==new
        continue
    actor=old["actor"]
    fact=old["fact"]
    row=responses[actor]
    assert fact==new["fact"]==row["fact_not_sent"]==new["context"]["status"]["last_trade"]
    assert fact==[e["text"] for e in subset("memory") if e["actor"]==actor and e["event"]=="east_market"][-1]
    assert fact in new["context"]["memories"][0] and row["status"]==200 and row["receipt"]["reasoning"]==0
    if not any(fact in line for line in old["context"]["memories"]+old["context"]["status"]["recent_outcomes"]):
        missing.append(actor)
assert set(missing)=={"mi","shi"}
summary=dict(original_requests=len(bills),adopted=len(accepted),cutoff=disconnected,late_reunions=reunions,
             gateway_ms_p50=median(x["elapsed_ms"] for x in bills.values()),
             client_ms_p50=median(x["ms"] for x in results.values() if x["reason"]=="ok"),
             provider_charge_nusd_estimate=sum(x["charge_nusd"] for x in bills.values())+
             sum(x["receipt"]["charge_nusd"] for x in responses.values()),trips=trips,
             missing_old_context=missing,final_input_matches=5,final_provider_answers=None)
(BASE/"review.json").write_text(json.dumps(summary,ensure_ascii=False,indent=2)+"\n",encoding="utf8")
page=['''<!doctype html><html lang="zh-CN"><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>山外旅人 · 东行见闻</title><style>
*{box-sizing:border-box}body{background:#f4f0e5;color:#183b38;font:16px/1.68 system-ui,"Microsoft YaHei",sans-serif;margin:0 auto;max-width:1040px;padding:24px}
header{background:#123a39;color:#fff7df;border-radius:22px;padding:29px}header small{color:#facb93;letter-spacing:.12em}
h1,h2,h3{line-height:1.35}h1{font-size:clamp(26px,5vw,44px);margin:12px 0}h2{font-size:23px;margin:30px 0 12px}h3,p{margin:8px 0}article,details{background:#fffef9;padding:18px 20px;border:1px solid #c4d5cc;border-radius:18px;margin:12px 0}
a{color:inherit}strong{color:#8d471b}summary{cursor:pointer}
ol{list-style:none;margin:16px 7px 4px;border-left:2px solid #699e91;padding-left:18px}
li{margin:8px 0;position:relative}li:before{content:"";position:absolute;left:-25px;top:8px;border-radius:8px;width:12px;height:12px;background:#277268}
small,code{color:#55716c;font-size:13px;overflow-wrap:anywhere}blockquote{border-left:3px solid #cf9143;margin:14px 0;padding:4px 14px;background:#fff3dc}
.grid{display:grid;gap:0 14px;grid-template-columns:repeat(2, minmax(0,1fr))}
button{font:inherit;cursor:pointer;padding:6px 17px;margin:4px 5px 0 0;background:transparent;color:inherit;border:1px solid #537369;border-radius:30px}button[aria-pressed=true]{background:#1c5550;color:white}
@media(max-width:760px){body{padding:12px}.grid{display:block}header{padding:20px}}
</style><header><small>山 外 旅 人　 /　 PHASE 3.0</small><h1>离开山谷的五趟远行</h1>
<p>真实模型选定路线，游戏执行备粮、远行、交易和回驿。玩家接取风轮委托，没有与任何人组队。</p>
<p>15 次游戏请求　·　14 次采纳　·　5 趟东行由 4 人发起</p></header>
<p>桌面引擎加载首个签名包，用临时 HTTPS 网关连接官方 DeepSeek Flash。第 152.01 秒断开模型后以本地逻辑继续。点击人物可核对路线和对话。此页面完全离线。</p>
<h2>从决定到回驿</h2><nav>''']
for who,title in {"all":"全部",**people}.items():
    page.append(f'<button data-id="{who}" aria-pressed="{str(who=="all").lower()}">{title}</button>')
page.append('</nav><div class="grid">')
for v in trips:
    typ="联网期间回驿" if v["completed_online"] else "断开后继续行程"
    page.append(f'<article data-who="{v["actor"]}"><h3>{people[v["actor"]]} · {v["selected"]} 秒　<strong>{typ}</strong></h3><blockquote>{escape(v["words"])}</blockquote><ol>')
    for when,line,at in v["stops"]:
        stage=" · 本地续行" if when>=disconnected else ""
        page.append(f'<li>{escape(line)}<br><small>{when} 秒　坐标 {at[0]:g}, {at[1]:g}{stage}</small></li>')
    page.append(f'</ol><p>装备　{v["tool"]}　·　历练 {v["xp"]}</p><code>{v["choice"]}　{v["id"]}</code></article>')
page.append('<article data-who="wu"><h3>乌澈 · 本地路线</h3><p>本次真实模型只回答了乌澈的对话。他到铁铺锻造和返驿的路线由本地规则选择，未计入五趟云端选定的远行。</p></article></div><h2>重逢后的交易记忆</h2><p>候选版存档中取出五组问题，改进网关提示后再次调用真实模型。下方实答来自这五次独立补测。最终包已用同档离线核对五份输入，未再付费复测答案。</p>')
for who,r in responses.items():
    label="缺少交易记录，未答对" if who in missing else "与交易一致"
    page.append(f'<article data-who="{who}"><h3>{people[who]}　·　{label}</h3>交易记录　{escape(r["fact_not_sent"])}<br>模型实答　{escape(r["say"])}<br><small>首次重逢在 {reunions[who]["game_s"]} 秒。最终包的输入包含最近交易。</small></article>')
page.append('<h2>游戏过程的原始答复</h2><p>弥朔有一条规划在切换车站时被取消。对白有可能说错数量或物品。实际获得内容以引擎记录为准。</p>')
for rid,q in clients.items():
    resp=accepted.get(rid,{})
    page.append(f'<details data-who="{q["actor"]}"><summary>{q["game_s"]} 秒　{people[q["actor"]]}　{resp.get("choice","已取消")}　{results[rid]["ms"]} ms</summary><p>{escape(resp.get("shown_text","未执行"))}</p><small>可选　{escape(" / ".join(q["allowed"]))}</small><br><code>{rid}</code></details>')
page.append('''<script>
const buttons=document.querySelectorAll('button');
for (const b of buttons) b.onclick=()=>{
 for(const a of buttons)a.setAttribute('aria-pressed',String(a===b));
 for(const el of document.querySelectorAll('[data-who]'))el.hidden=b.dataset.id!=='all'&&el.dataset.who!==b.dataset.id;
};
</script></html>''')
OUT.mkdir(parents=True,exist_ok=True)
(OUT/"AI-Journeys.html").write_text("\n".join(page),encoding="utf8")
print("PASS 15 engine requests, 5 linked journeys, 5 separate provider follow-ups, 5 final offline contexts")
