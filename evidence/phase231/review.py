"""Read-only reconstruction of the recorded trials. No provider access."""
from pathlib import Path
from hashlib import sha256
from statistics import median
from collections import Counter
from math import ceil
from html import escape
import json

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
OUT = ROOT / "dist/Phase2.3.1"
PEOPLE = dict(shi="石遥", mi="弥朔", wu="乌澈", xia="夏芒", tao="陶茵")
MODES = dict(plan="出发", field="调整", chat="交谈")
PLACES = dict(watch="巡查北门", note="查旧维护簿", forage="西桥采药", pipe="查回水铜管")
LABEL = dict(talk="交谈", push="加速赶路", cautious="谨慎前行", remedy="制药", botany="采寒苔",
             supplies="汲水备饭", survey="勘查浅槽", seed="寻找霜籽", **PLACES)


def timing(seq):
    xs = sorted(seq)
    return dict(p50=median(xs), p90=xs[ceil(len(xs)*.9)-1], maximum=xs[-1])


def load(name):
    folder = HERE / name
    data = json.loads((folder/"ledger.json").read_text(encoding="utf8"))
    log = (folder/"engine.txt").read_text(encoding="utf8")
    assert "PASS trace integrity" in log and "ERROR:" not in log
    trace = [json.loads(line[6:]) for line in log.splitlines() if line.startswith("TRACE ")]
    def kind(k):
        return [r for r in trace if r["kind"] == k]
    def by_id(rows, key="id"):
        idx = {r[key]: r for r in rows}
        assert len(idx) == len(rows)
        return idx
    start, end = trace[0], trace[-1]
    assert data["mode"] == start["mode"] == "cloud" and data["exit"] == 0
    assert data["duration"] == start["window"] == 139 and start["enemies"] == 22 and end["saved"]
    assert set(start["participants"]) == set(PEOPLE)
    assert start["provider"] == "deepseek-flash"
    for n, expected in data["files"].items():
        p = ROOT/n
        if p.exists():
            assert sha256(p.read_bytes()).hexdigest() == expected, n
        elif not n.endswith(".apk"):
            raise FileNotFoundError(n)
    usage = by_id(data["usage"], "request_id")
    req, ok, result = (by_id(kind(k)) for k in ("request","accepted","outcome"))
    assert len(req) == end["requests"] <= data["limit"] == 20
    assert req.keys() == usage.keys() == result.keys() == data["transport"].keys()
    assert set(ok) == {k for k,v in result.items() if v["reason"]=="ok"}
    assert len(ok) == end["received"]
    assert all(r["commission"]=="herb" for r in req.values())
    auto = [r for r in req.values() if r["mode"] != "chat"]
    peak = max(sum(r["wall_ms"] <= q["wall_ms"] < r["wall_ms"]+60000 for q in auto) for r in auto)
    assert peak <= 5
    observed = []
    for rid, q in req.items():
        bill, net, out = usage[rid], data["transport"][rid], result[rid]
        assert bill["status"]=="ok" and bill["model"] == net["model_label"] == "deepseek-flash"
        assert net["thinking"]=="disabled" and net["reasoning_effort"]=="low"
        assert net["http_status"]==200 and not net["reasoning_nonempty"] and bill["reasoning"] == 0
        assert q["actor"]==out["actor"] and q["mode"]==out["channel"] and out["mode"]=="cloud"
        a = ok.get(rid)
        if a:
            assert q["actor"]==a["actor"] and q["mode"]==a["mode"] and a["wait_frames"]>0
            assert a["choice"] in q["allowed"] and all(bill[k]==v for k,v in a["receipt"].items())
            assert a["receipt"]["request_id"]==rid
        observed.append({"id":rid,"s":q["game_s"],"actor":q["actor"],"kind":q["mode"],
                         "options":q["allowed"],"gateway_ms":bill["elapsed_ms"],"client_ms":out["ms"],
                         "reason":out["reason"],"choice":a["choice"] if a else "",
                         "text":a["shown_text"] if a else "", "prior_turns":q["prior_turns"]})
    journeys = []
    for inv in kind("invitation"):
        who, at = inv["actor"], inv["game_s"]
        src = [r for r in ok.values() if r["game_s"]<=at and r["actor"]==who and
               r["choice"] in ("meet_up","invite_"+inv["objective"])][-1]
        assert src["mode"]!="chat" and src["jobs"][0]=="meet"
        assert "decline" in req[src["id"]]["allowed"] and inv["card"]["invite"]
        def actor_rows(k):
            return [r for r in kind(k) if r["actor"]==who and r["game_s"]>=at]
        join, done = actor_rows("join")[0], actor_rows("return")[0]
        steps = [r for r in actor_rows("route_step") if r["game_s"]<=done["game_s"]]
        assert any(r["jobs"][0]==inv["objective"] and r["nearby"] for r in steps)
        assert any(r["jobs"][0]=="report" and r["nearby"] for r in steps)
        assert done["trip"]>join["trip"] and done["delivered"] and done["last"]=="team"
        assert done["after_food"]==join["before_food"]+1
        hist = end["history"][who]["history"]
        assert {inv["objective"],"report","team"} <= {r[1] for r in hist if int(at)<=r[0]<=int(done["game_s"])}
        journeys.append(dict(actor=who,id=src["id"],choice=src["choice"],text=src["say"],
                             task=inv["objective"],decided=src["game_s"],join=join["game_s"],
                             returned=done["game_s"],food=[join["before_food"],done["after_food"]]))
    assert len(journeys)==end["escorts_finished"]==end["joined_count"]
    metrics = dict(version=data["version"],assets=data["assets_verified"],requests=len(req),adopted=len(ok),
                   accepted_by_actor=end["decisions"],attempts=Counter(q["mode"] for q in req.values()),
                   reasons=Counter(o["reason"] for o in result.values()),auto_peak_per_min=peak,
                   autonomous=Counter(q["actor"] for q in auto if q["id"] in ok),
                   gateway_ms=timing(b["elapsed_ms"] for b in usage.values()),
                   client_ms=timing(o["ms"] for o in result.values()),
                   upstream_ms=timing(t["upstream_ms"] for t in data["transport"].values()),
                   header_ms=timing(t["http11.receive_response_headers.complete"] for t in data["transport"].values()),
                   chat_ms=timing(o["ms"] for o in result.values() if o["channel"]=="chat"),
                   usage={k:sum(r[k] for r in usage.values()) for k in ["prompt","completion","reasoning","cached","charge_nusd"]},
                   saved=end["saved"],journeys=journeys,observed=observed)
    return metrics, {k:v for k,v in data["files"].items() if not k.endswith(".apk")}, kind("player_question")


old, refs, a = load("old")
new, other, b = load("new")
assert refs==other and len(a)==len(b)==6
assert all(x["actor"]==y["actor"] and x["text"]==y["text"] and abs(x["game_s"]-y["game_s"])<.1 for x,y in zip(a,b))
assert set(new["autonomous"]) == set(PEOPLE)
for m in [old,new]:
    print({k:v for k,v in m.items() if k not in ("observed","journeys")})
(HERE/"review.json").write_text(json.dumps([old,new],ensure_ascii=False,indent=2)+"\n",encoding="utf8")


page = ['''<!doctype html><html lang="zh-CN"><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>随行手记 · 山外旅人 2.3.1</title>
<style>
*{box-sizing:border-box}body{background:#f2efe4;color:#243e3d;font:16px/1.65 system-ui,"Microsoft YaHei",sans-serif;margin:auto;max-width:1060px;padding:24px}
header{background:#173e3e;color:#fcfaed;border-radius:24px;padding:26px 32px}header small{color:#f1c48a;letter-spacing:.14em}
h1,h2,h3{line-height:1.3}h1{font-size:clamp(26px,5vw,41px);margin:10px 0}h2{font-size:22px;margin:32px 0 14px}p{margin:8px 0}
.grid{display:grid;gap:14px;grid-template-columns:repeat(2,minmax(0,1fr))}
article,details{border:1px solid #cfdbcc;background:#fffef8;border-radius:15px;padding:16px 20px}article h3{margin:4px 0}
article strong{font-size:25px}small,code{font-size:13px;color:#52716d;overflow-wrap:anywhere}
button{margin:4px 4px 6px 0;padding:7px 14px;border-radius:18px;background:transparent;color:inherit;border:1px solid #718c84;cursor:pointer;font:inherit}
button[aria-pressed=true]{background:#235554;color:white}details{margin-bottom:7px;padding:12px 15px}summary{cursor:pointer}
blockquote{border-left:3px solid #dc9e55;padding-left:12px;margin:10px 0}b{color:#935120}
@media(max-width:680px){.grid{grid-template-columns:1fr}body{padding:13px}header{padding:20px}details{font-size:15px}}
</style><header><small>山外旅人　／　盛夏的雪园</small><h1>两次同行的来龙去脉</h1>
<p>同一套游戏输入，两版 APK 资源。桌面 Godot 通过本机临时 HTTPS 网关调用 DeepSeek Flash，关闭思考，强度 low。这里是已记录的游戏事件，离线查看不会发出请求。</p></header>
<h2>2.3.1　谁先提出了邀请？</h2><div class="grid">''']
for j in new["journeys"]:
    page.append(f"""<article><small>{j['decided']} 秒 · 模型选择 {j['choice']}</small>
    <h3>{PEOPLE[j['actor']]} · {PLACES[j['task']]}</h3><blockquote>{escape(j['text'])}</blockquote>
    <p>{j['join']} 秒当面入队，{j['returned']} 秒回驿交差。干粮 <b>{j['food'][0]} → {j['food'][1]}</b></p>
    <code>{j['id']}</code></article>""")
page.append('''</div><p>玩家只接取采药委托。自动操作在出现邀请后确认、跟队、战斗。人物可选独行、改道或拒绝。两次同行各有交付记录，采药委托没有在这里结算。</p>
<h2>两版使用相同的官方服务</h2><div class="grid">''')
for m in [old,new]:
    c,g = m["client_ms"],m["gateway_ms"]
    page.append(f"""<article><h3>Phase {m['version']}</h3>
    <strong>{m['adopted']} / {m['requests']}</strong> 次采纳　·　{len(m['journeys'])} 次共同交付
    <p>客户端中位 {c['p50']:g} ms　P90 {c['p90']} ms<br>网关中位 {g['p50']:g} ms　最长 {g['maximum']} ms</p>
    <p>{'　'.join(MODES[k]+' '+str(m['attempts'][k]) for k in MODES)}</p>
    <small>自主采纳　{'　'.join(PEOPLE[k]+str(m['autonomous'][k]) for k in PEOPLE)}</small></article>""")
page.append('''</div><p>每版各一轮，139 秒接收新请求，另留 8 秒观察。两版均无上游超时。新版临场请求减少，未观察到整体中位耗时明显变化，尾部耗时更高。两版均完成 2 次同行。</p>
<h2>逐条对照</h2><p>按人物筛选，点开每条记录可查看原始行动选项、网关耗时与回执编号。客户端耗时从发出到校验结束。</p><nav>''')
for key,label in {"all":"全部",**PEOPLE}.items():
    page.append(f'<button type="button" data-id="{key}" aria-pressed="{str(key=="all").lower()}">{label}</button>')
page.append('</nav><div class="grid">')
for m in [new,old]:
    page.append(f'<section><h3>Phase {m["version"]}</h3>')
    for r in m["observed"]:
        v = r["choice"]
        desc = "条件已变化，未执行" if not v else "邀你"+PLACES[v[7:]] if v.startswith("invite_") else "会合邀请" if v=="meet_up" else LABEL.get(v,v)
        page.append(f"""<details data-who="{r['actor']}"><summary>{PEOPLE[r['actor']]}　<b>{escape(desc)}</b>
        <br><small>{r['s']:g} 秒　{MODES[r['kind']]}　{r['client_ms']} ms</small></summary>
        <p>{escape(r['text'] or r['reason'])}</p><small>网关 {r['gateway_ms']} ms　动作 {escape(v or '未采纳')}<br>
        可选　{escape(' / '.join(r['options']))}<br></small><code>{r['id']}</code></details>""")
    page.append('</section>')
page.append('''</div><script>
const buttons=document.querySelectorAll('button');
for(const btn of buttons)btn.onclick=()=>{
 for(const b of buttons)b.setAttribute('aria-pressed',String(b===btn));
 for(const d of document.querySelectorAll('details'))d.hidden=btn.dataset.id!=='all'&&d.dataset.who!==btn.dataset.id;
};
</script></html>''')
OUT.mkdir(parents=True,exist_ok=True)
(OUT/"AI-Comparison.html").write_text("\n".join(page),encoding="utf8")
print("PASS two ledgers, receipts, original options, input strategy, confirmed journeys and reload")
