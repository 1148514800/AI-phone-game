"""Offline cross-check of recorded Phase 3.1 trials. No network and no API keys."""
from pathlib import Path
from hashlib import sha256
from html import escape
from statistics import median
import json
import re

base = Path(__file__).resolve().parent
root = base.parents[1]
def read(p):
    return json.loads(p.read_text(encoding="utf8"))

def traces(sub):
    lines = (base / sub / "engine.txt").read_text(encoding="utf8").splitlines()
    return [json.loads(l[6:]) for l in lines if l.startswith("TRACE ")]

names = dict(xia="夏芒", tao="陶茵", shi="石遥", wu="乌澈", mi="弥朔")
labels = dict(trade="上次交易", stock="口粮与工具", growth="法术与同行", world="自主决策", one_question="结伴研读")
old = {(row["actor"],row["context"]["message"]): row for row in read(base.parent / "phase30/recall-input.json")}
old_hash = read(base.parent / "phase30/recall-final.json")["snapshot"]
apk = "56f09dd415bb280e3fb403875263811c9284758c9d719488b5e27aca88b00b4e"
rows, usage = [], []
for sub, count in (("model",19), ("invitation",1)):
    book, lines = read(base / sub / "ledger.json"), traces(sub)
    assert book["mode"] == "cloud" and book["exit"] == 0 and book["assets_verified"] == 163
    if sub == "model":
        assert book["snapshot"] == old_hash
        field = lines
    assert apk == book["files"]["dist/Phase3.1/MountainTraveler-Phase3.1.apk"]
    for file, h in book["files"].items():
        p = root / file
        if not p.exists() and file.endswith(".apk"):
            print("APK absent. Only the recorded hash is available.")
            continue
        assert sha256(p.read_bytes()).hexdigest() == h, file
    requests, accepted, outcomes = [[t for t in lines if t["kind"] == k] for k in ("request","accepted","outcome")]
    assert count == len(requests) == len(accepted) == len(outcomes) == len(book["usage"]) == len(book["transport"])
    for bill in book["usage"]:
        key = bill["request_id"]
        net = book["transport"][key]
        r,a,o = [next(t for t in seq if t["id"] == key) for seq in (requests, accepted, outcomes)]
        raw = json.loads(net["answer"])
        assert net["thinking"] == "disabled" and net["reasoning_effort"] == "low"
        assert not net["reasoning_nonempty"] and not bill["reasoning"]
        assert net["http_status"] == o["http"] == 200 and o["reason"] == bill["status"] == "ok"
        assert bill["model"] == net["model_label"] == "deepseek-flash" and a["wait_frames"] > 0
        assert all(a["receipt"][k] == bill[k] for k in a["receipt"])
        assert a["actor"] == r["actor"] == o["actor"] and a["group"] == r["group"] == o["group"]
        assert raw["action"] == a["choice"] in r["allowed"]
        text = raw["say"]
        assert text == a["say"] == a["shown_text"]
        g,who,f = r["group"],r["actor"],r["facts"]
        expected = ""
        if g == "trade":
            expected = old[who,r["question"]]["fact"]
            assert expected == f["last_trade"] and r["question"] == old[who,r["question"]]["context"]["message"]
            assert set(re.findall("铜钉|水路图|荧穗",text)) == {expected[1:expected.index("向")]}
        elif g == "stock":
            prev = old[who,"你现在有几份口粮，带了什么工具？"]["context"]["status"]
            assert prev["food"] == f["food"] and prev["gear"] == f["gear"] in text
            assert str(f["food"])+"份" in text.translate(str.maketrans("一二两六","1226"))
            expected = f"{f['food']} 份口粮 · {f['gear']}"
        elif g == "growth":
            known = f["growth"]["法术"]
            assert f["actual_partner"] == "无" and re.search("无人同行|独自一人",text)
            spells = lambda s: set(re.findall("地脉|冰锥|火球|风刃|连雷",s))
            assert spells(known) == spells(text) and len(spells(text)) == 2
            expected = "无同行 · "+known
        else:
            expected = " → ".join(a["jobs"]) or a["choice"]
        usage.append(bill)
        rows.append(dict(id=key,group=g,actor=who,mode=r["mode"],question=r["question"],observed=expected,
                         action=a["choice"],reply=text,allowed=r["allowed"],ms=o["ms"],frames=a["wait_frames"]))
assert len(set(x["id"] for x in rows)) == 20
for g,n in zip(labels,[5,5,3,6,1]):
    assert len([x for x in rows if x["group"] == g]) == n
    if n == 5:
        assert set(x["actor"] for x in rows if x["group"] == g) == set(names)
auto = [x for x in rows if x["group"] == "world"]
assert all(x["mode"] in ("plan","field") and not x["question"] for x in auto)
assert any(x["actor"] == "mi" and x["action"] == "east_reed" for x in auto)
mi = [t for t in field if t["kind"]=="memory" and t["actor"]=="mi"]
path = [next(t for t in mi if detail in t["text"]) for detail in
        ["决定去鸣铃林","在鸣铃林割","向岚铎换","回驿休整","学会地脉","施展了地脉"]]
cut = next(t["game_s"] for t in field if t["kind"]=="local_clock")
assert path[3]["game_s"] < cut < path[4]["game_s"]
assert path[2]["state"]["tool"] == "鸣铃霜杖" and path[3]["state"]["trip"] >= 1
assert "quake" in path[4]["state"]["growth"]["skills"] and path[5]["state"]["growth"]["xp"]["quake"] >= 1
assert rows[-1]["action"] == "invite_book_reed" and "decline" in rows[-1]["allowed"]
invite,join,study,end = [next(t for t in lines if t["kind"]==k) for k in ("invitation","join","study","end")]
assert invite["mission"] == end["mission"] == "book_reed" and join["joined"]
assert all("gale" in study[k] for k in ("player_notes","actor_notes","actor_spells","player_spells"))
assert "reed" in study["read"] and all(end[k] for k in ("returned","saved","joint","trips"))
stats = {k:sum(b[k] for b in usage) for k in ("prompt","completion","cached","reasoning","charge_nusd")}
stats.update(gateway_median_ms=median(b["elapsed_ms"] for b in usage),client_median_ms=median(x["ms"] for x in rows),
             client_max_ms=max(x["ms"] for x in rows),min_frames=min(x["frames"] for x in rows))
report = dict(apk=apk,save=old_hash,stats=stats,rows=rows,mi=path,local_after=cut,joint=[invite,join,study,end])
(base/"review.json").write_text(json.dumps(report,ensure_ascii=False,indent=2)+"\n",encoding="utf8")
print("PASS 20 linked receipts, 13 targeted factual checks, forest trade and joint reading",stats)

dist = root / "dist/Phase3.1"
dist.mkdir(parents=True, exist_ok=True)
html = """<!doctype html><html lang="zh-CN"><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>山外旅人 · 传习实录</title>
<style>
*{box-sizing:border-box}body{margin:0;background:#0d2529;color:#fff5dc;font:16px/1.7 system-ui,'Microsoft YaHei',sans-serif}
main{margin:auto;width:min(1100px,92%);padding:4vh 0 8vh} h1,h2,h3,p{margin:0 0 .65em}
h1{font:700 clamp(36px,6vw,66px)/1.25 'STSong','SimSun',serif;letter-spacing:.08em;color:#ffda8d;margin:.2em 0}
b,summary{color:#84e3cc} small,footer{color:#b4cdca}strong{color:#ffda8d} header{border-bottom:1px solid #447075;padding-bottom:18px}
.grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%,320px),1fr));gap:14px;margin:20px 0}
article{background:#163338;border:1px solid #36575b;border-radius:14px;padding:19px;overflow-wrap:anywhere}
.top article{background:linear-gradient(145deg,#21494b,#153337);border-top:3px solid #e6b065}
button{cursor:pointer;background:#1b3a40;color:#fff5dc;border-radius:1.4em;padding:.55em 1.15em;border:1px solid #56817e;margin:5px;font:inherit}
button[aria-pressed=true]{background:#ffda8d;color:#0e3135}summary{cursor:pointer}details{font-size:.9em}em{font-style:normal;font-variant-numeric:tabular-nums;color:#ffda8d}
blockquote{margin:.8em 0;padding-left:1em;border-left:3px solid #ffda8d;font-size:1.12em}footer{border-top:1px solid #447075;padding-top:20px;font-size:.9em}
</style><main><header><b>山外旅人　 /　 PHASE 3.1　 ·　 2026.12.20</b><h1>传习实录</h1>
<p>桌面引擎加载交付 APK 的游戏资源。经本机临时 HTTPS 网关接入官方 deepseek-flash，关闭思考，强度 low。离线查看本页不会发起请求。</p>"""
html += f"""<strong>20 次采纳　 /　 20 次真实推理</strong>　　 游戏端中位 {stats['client_median_ms']} ms　 最慢 {stats['client_max_ms']} ms</header>
<div class="grid top"><article><h2>石遥和旅人　·　共读风卷</h2>
<p>{escape(rows[-1]['question'])}</p><blockquote>{escape(rows[-1]['reply'])}</blockquote>
<p><em>{join['game_s']} 秒</em>　测试玩家接受邀请，跟随石遥。</p>
<p><em>{study['game_s']} 秒</em>　月潭共读。旅人从火球起步，石遥从地脉起步，两人都新增风刃与回锋心得。</p>
<p><em>{end['game_s']} 秒</em>　返驿，存档和重载通过。</p>
<small>玩家先提议。模型可拒绝，候选中有一处共读地点。后续由本地引擎加速执行，回锋仍须练习。</small></article>
<article><h2>弥朔　·　无人指令的旅程</h2>"""
for i,t in enumerate(path):
    if i == 4:
        html += f'<p><b>{cut} 秒后转为本地规则与加速推进</b></p>'
    html += f'<p><em>{t["game_s"]} 秒</em>　{escape(t["text"])}</p>'
html += """<small>云端选择采集路线。后来的读书、战斗由本地系统安排。时间均为游戏内秒数。</small></article></div>
<h2>逐条核对</h2><p>核对 5 条交易交出物、5 条口粮数量与工具、3 条法术名称与当前同行状态。共 13 条符合所问字段。熟练度被说成「一阶」等措辞仍不精确。点击人物筛选，展开回执查看可选动作。</p>
<nav><button aria-pressed="true" data-who="">全部 20</button>"""
for who,name in names.items():
    html += f'<button aria-pressed="false" data-who="{who}">{name} {sum(r["actor"]==who for r in rows)}</button>'
html += '</nav><div class="grid" id="events">'
for i,r in enumerate(rows,1):
    who = r["actor"]
    q = r["question"] or "玩家未发话"
    caption = "引擎事实" if r["group"] in ("trade","stock","growth") else "当前计划"
    html += f"""<article data-actor="{who}"><small>#{i:02}　{labels[r['group']]}　 /　 {r['ms']} ms</small>
    <h3>{names[who]}　<b>{escape(r['action'])}</b></h3><p>{escape(q)}</p><blockquote>{escape(r['reply'])}</blockquote>
    <p><strong>{caption}</strong>　{escape(r['observed'])}</p><details><summary>请求与回执</summary>
    <p>{r['id']}<br>显示文本与上游一致 · 等待 {r['frames']} 帧</p>{escape(' / '.join(r['allowed']))}</details></article>"""
html += f"""</div><footer>五人六次自主决策中，五次含学习选项，实际均选了其他行动。共读单独测试。记忆回答有结构化事实辅助，样本只代表本轮。<br>
APK SHA-256　<span style="overflow-wrap:anywhere">{apk}</span><br>原始回执与离线检查程序见 Verification.zip 中的 evidence/phase31。</footer></main>
<script>document.querySelectorAll("button").forEach(b=>b.onclick=()=>{{
document.querySelectorAll("button").forEach(x=>x.setAttribute("aria-pressed",String(x===b)));
document.querySelectorAll("[data-actor]").forEach(x=>x.hidden=!!b.dataset.who && b.dataset.who!==x.dataset.actor);
}});</script></html>"""
(dist/"AI-Journeys.html").write_text(html,encoding="utf8")
