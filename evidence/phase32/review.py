"""Reconcile the two recorded live sessions with the same-seed local runs. No networking."""
from pathlib import Path
from statistics import median
from hashlib import sha256
from html import escape
import json

base = Path(__file__).resolve().parent
root = base.parents[1]
out = root / "dist/Phase3.2"
out.mkdir(parents=True, exist_ok=True)
apk = "8b3afee5d2ae5529bb91999b533b75d5ef8471cf0ac2125b10c98fe700e3a9f5"
names = dict(shi="石遥",mi="弥朔",wu="乌澈",tao="陶茵",xia="夏芒")
def digest(file):
    return sha256(file.read_bytes()).hexdigest()

def records(path, prefix):
    return [json.loads(l[len(prefix):]) for l in path.read_text("utf8").splitlines() if l.startswith(prefix)]

local_log = (base/"local.txt").read_text("utf8")
assert apk in local_log and digest(base/"local.gd") in local_log
local = {x["seed"]:x for x in records(base/"local.txt","LOCAL ")}
assert set(local)=={71,72,819957} and all(x["saved"] for x in local.values())
assert local[72]["result"][0]["title"]=="西桥护药"
assert local[819957]["links"]["tao_wu"]["deals"]==1
cases = []
bills = []
requests = []
for seed in (71,819957):
    path = base / ("model-"+str(seed))
    book = json.loads((path/"ledger.json").read_text("utf8"))
    assert book["exit"]==0 and book["mode"]=="cloud" and book["seed"]==seed and book["assets_verified"]==171
    for name,h in book["files"].items():
        f = root / name
        if f.suffix==".apk":
            assert h==apk
            if not f.exists():
                print("Separate APK not present. Checked recorded APK hash only.")
                continue
        assert digest(f)==h, name
    trace = records(path/"engine.txt","TRACE ")
    def group(kind):
        return [r for r in trace if r["kind"]==kind]
    start,cut,settled,end = [group(k)[0] for k in ("start","local_clock","settlement","end")]
    assert start["seed"]==seed and start["mode"]=="cloud" and start["player"]==settled["player"]==[39,120]
    assert end["saved"] and end["requests"]==end["received"]==7
    assert len(book["usage"])==len(book["transport"])==7
    assert len(group("accepted"))==len(group("request"))==len(group("outcome"))==7
    assert len(settled["chronicle"])==1 and len(group("player_question"))==2
    assert all(trace.index(t)>trace.index(settled) for t in group("player_question"))
    journey = settled["chronicle"][0]
    control = local[seed]["result"][0]
    assert journey["title"]==control["title"]=="山道运粮"
    assert control["awards"]=={"wu":3,"tao":3}
    assert sum(journey["awards"].values())==6 and sum(journey["kills"].values())==2
    assert len(journey["hits"])==2 and min(journey["hits"].values())>0
    talks,rows = [],[]
    for b in book["usage"]:
        key = b["request_id"]
        data = book["transport"][key]
        r,a,o = [next(t for t in group(k) if t["id"]==key) for k in ("request","accepted","outcome")]
        assert r["actor"]==a["actor"]==o["actor"] and r["group"]==a["group"]
        assert b["model"]==data["model_label"]=="deepseek-flash" and b["status"]==o["reason"]=="ok"
        assert o["http"]==data["http_status"]==200 and o["mode"]=="cloud"
        assert data["thinking"]=="disabled" and data["reasoning_effort"]=="low"
        assert not b["reasoning"] and not data["reasoning_nonempty"]
        assert a["wait_frames"]>0 and all(a["receipt"][k]==b[k] for k in a["receipt"])
        raw = json.loads(data["answer"])
        assert raw["action"]==a["choice"] in r["allowed"] and raw["say"]==a["shown_text"]==a["say"]
        who = r["actor"]
        topic = r["facts"].get("negotiation",{})
        row = dict(id=key,actor=who,choice=a["choice"],words=raw["say"],ms=o["ms"],frames=a["wait_frames"],
                   choices=r["allowed"],at=a["game_s"],kind=topic.get("阶段",r["mode"]),question=r["question"])
        if topic:
            assert "decline" in r["allowed"] and not r["question"]
            if talks: assert topic["对方原话"]==talks[-1]["words"] and who!=talks[-1]["actor"]
            talks.append(row)
        if r["group"]=="recall":
            other = next(x for x in journey["awards"] if x!=who)
            assert names[other] in a["say"] and journey["title"] in a["say"]
            assert str(journey["awards"][who])+"灯铢" in a["say"]
            row["history"] = r["facts"]["team_history"]
        else:
            assert r["question"]==""
        bills.append(b)
        requests.append(row)
        rows.append(row)
    assert [t["kind"] for t in talks]==["主动提议","应邀表态","考虑还价"]
    assert sum(bool(r["question"]) for r in rows)==2
    if seed==71:
        assert [r["choice"] for r in talks]==["teach_gale","counter","agree"]
        assert journey["awards"]=={"wu":4,"tao":2} and journey["split"]=="lead"
        assert "gale" in settled["links"]["tao_wu"]["mentor"] and settled["links"]["tao_wu"]["shared"]==1
        assert "gale" not in group("request")[0]["facts"]["negotiation"]["对方法术"].replace("风刃","gale")
        assert end["actors"]["tao"]["growth"]["xp"]["gale"]>0
        lesson,cast = [next(t for t in group("memory") if t["actor"]=="tao" and t["event"]==event) for event in ("lesson","cast_gale")]
        assert talks[-1]["at"]<=lesson["game_s"]<cast["game_s"]<settled["game_s"]
        assert lesson["game_s"]<=cut["game_s"]<cast["game_s"]
    else:
        assert [r["choice"] for r in talks]==["barter","counter","decline"]
        assert not settled["links"].get("tao_wu",{}).get("deals") and not settled["links"].get("wu_tao",{}).get("shared")
        assert any(t["event"]=="refusal" and t["actor"]=="tao" for t in group("memory"))
        assert journey["awards"]=={"shi":3,"mi":3} and journey["split"]=="equal"
        assert sum(t["source"]=="本地" for t in settled["log"])==2
    cases.append(dict(seed=seed,live=journey,local=control,receipts=rows,
                      events=list(reversed(settled["log"])),switched=cut["game_s"],saved=end["saved"]))
assert len(set(r["id"] for r in requests))==14
totals = {k:sum(b[k] for b in bills) for k in ("prompt","completion","cached","reasoning","charge_nusd")}
totals.update(gateway_ms=median(b["elapsed_ms"] for b in bills),client_ms=median(r["ms"] for r in requests),
              worst_ms=max(r["ms"] for r in requests),min_frames=min(r["frames"] for r in requests))
report = dict(apk=apk,stats=totals,cases=cases)
(base/"review.json").write_text(json.dumps(report,ensure_ascii=False,indent=2)+"\n",encoding="utf8")
print("PASS 14 live receipts, 6 two-way negotiation turns, 4 targeted recall answers, 3 local worlds",totals)

# Self-contained reader. Escape every string originating in model output.
html = """<!doctype html><html lang="zh-CN"><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>风闻录 · 山外旅人 3.2</title>
<style>
*{box-sizing:border-box}body{background:radial-gradient(ellipse at 75% 0,#224343,transparent 42em),#0c222a;color:#fff6df;margin:0;font:16px/1.65 system-ui,'Microsoft YaHei',sans-serif}
main{margin:3em auto;width:min(1010px,91%)}header{border-bottom:1px solid #557467;padding-bottom:1em}
h1,h2,h3,p{margin:0 0 .7em}h1{color:#ffd88a;font:700 clamp(34px,6vw,66px)/1.4 'STSong','SimSun',serif;letter-spacing:.04em;margin:.1em 0}
h2{font-size:1.35em;margin-top:1.4em}b,h3,summary{color:#8de6d2}small,footer{color:#b5cdca}small{font-size:.89em}
em,strong{color:#ffd78b;font-style:normal}button{background:#17383f;border:1px solid #5b847f;padding:.53em 1em;border-radius:10px;font:inherit;cursor:pointer;color:inherit}
button[aria-pressed="true"]{color:#092328;background:#ffd78b;border-color:#ffd78b}nav{display:flex;gap:10px;flex-wrap:wrap;margin:1.35em 0}
.cols{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(294px,100%),1fr));gap:16px;margin:1em 0}
article,.box{padding:1.2em;border-radius:14px;border:1px solid #345961;background:#143139;overflow-wrap:anywhere}
article p:last-child{margin-bottom:0}.money{font-size:1.34em;color:#ffdb8f;font-weight:700}.box{border-left:4px solid #ffc77a;margin:.8em 0}
.line{display:grid;grid-template-columns:4.8em 3em 1fr;align-items:baseline;gap:.5em;border-bottom:1px solid #32545d;padding:.54em 0}
.cloud{color:#fdd485}time,code{font-variant-numeric:tabular-nums;color:#accfc7}summary{cursor:pointer;padding:.58em 0}
details{border-bottom:1px solid #32545d}code{font-size:.9em}details p{margin-left:1em}
footer{overflow-wrap:anywhere;margin-top:2em;padding-top:1em;border-top:1px solid #557467}
@media(max-width:550px){body{font-size:15px}main{margin:1.3em auto}.line{grid-template-columns:4em 2.5em 1fr}article{padding:1em}}
</style><main><header><b>山外旅人　 /　 3.2　　同路人</b>
<h1>一趟山道运粮，两种结局</h1>
<p>旅人没有发出指令。乌澈和陶茵会怎样谈条件，谁能拿到最后的六枚灯铢？</p>"""
html+=f"""<small>官方 DeepSeek Flash　·　14 次真实回复　·　游戏端中位 {totals['client_ms']} 毫秒　·　离线阅读不会发出请求</small></header>
<nav><button data-seed="71" aria-pressed="true">71　他们谈成了</button><button data-seed="819957" aria-pressed="false">819957　还价后分道</button></nav>"""
for case in cases:
    first=case["seed"]==71
    title="风刃换来了怎样的约定" if first else "送粮提议被拒，另一支队伍接手"
    html+=f'<section id="world{case["seed"]}"{"" if first else " hidden"}><h2>{title}</h2><div class="cols">'
    for row in case["receipts"]:
        if row["kind"] not in ("主动提议","应邀表态","考虑还价"): continue
        html+=f"""<article><small>{row['at']:.2f} 秒　{row['kind']}</small><h3>{names[row['actor']]} <code>{escape(row['choice'])}</code></h3>
        <p>「{escape(row['words'])}」</p></article>"""
    if first:
        note="约定保留了教学条款。陶茵学会风刃，并在第 40.61 秒对岩背兽施放。小队合计命中委托魔物 7 次。返驿时 6 枚灯铢按新比例结算。"
    else:
        note="模型给出了拒绝动作。乌澈的还价把领队说成自己，陶茵又说「两份太多，只给领队三份」。两句话和约定不符。双方没有换粮或结伴。随后石遥、弥朔由本地规则接手，弥朔向石遥学会并使用地脉。"
    html+='</div><div class="box">'+note+'</div><h2>同一个种子，分赏如何变化</h2><div class="cols">'
    for k in ("local","live"):
        j=case[k]
        label="全程本地规则" if k=="local" else "云端商议后继续模拟"
        rule="按约平分" if j["split"]=="equal" else "领队双份"
        amounts="　".join(names[x]+" "+str(y) for x,y in j["awards"].items())
        html+=f"""<article><b>{label}</b><div class="money">{amounts}　灯铢</div>
        <small>{names[j["lead"]]}领队 · {rule} · {j["at"]:.2f} 秒结算</small><br>{escape(j['result'])}</article>"""
    html+=f"""</div><h2>实际旅程</h2><p>第 {case['switched']:.2f} 游戏秒后停用自动请求，由本地引擎加速推进到返驿。随后才询问获奖者。两位旅人的状态和公会记录已通过存档回读。</p>"""
    for row in case["events"]:
        css="cloud" if row["source"]=="云端" else ""
        html+=f"""<div class="line"><time>{row['at']:.2f} s</time><b class="{css}">{escape(row["source"])}</b><span>{escape(row["text"])}</span></div>"""
    html+="<h2>逐条核对 7 次推理</h2>"
    for r in case["receipts"]:
        info=escape(r.get("history",""))
        q=escape(r["question"])
        extra=f"<p>{q}<br><small>提供给模型的经历　{info}</small></p>" if q else ""
        html+=f"""<details><summary>{names[r['actor']]}　{escape(r['kind'])}　·　{escape(r['choice'])}　·　{r['ms']} ms</summary>
        {extra}<p>「{escape(r['words'])}」</p><p><small>候选　{escape(' / '.join(r['choices']))}<br>客户端等候 {r['frames']} 帧　{r['id']}</small></p></details>"""
    html+="</section>"
html+=f"""<footer>2026-12-20　桌面 Godot 4.5.1 加载最终 APK 的游戏资源，经临时本机 HTTPS 网关访问官方模型。候选人由引擎按状态筛选。种子、玩家不操作策略一致，帧时序存在差异。四次追问只核对了队友、委托和本人所得。<br>
原始数据和复核脚本位于 Verification.zip 的 evidence/phase32。APK SHA-256　{apk}</footer></main>
<script>const buttons=document.querySelectorAll('button');for(const b of buttons)b.onclick=()=>{{
for(const x of buttons){{x.setAttribute('aria-pressed',String(x===b));document.getElementById('world'+x.dataset.seed).hidden=x!==b;}}
}}</script></html>"""
(out/"AI-Journeys.html").write_text(html,encoding="utf8")
