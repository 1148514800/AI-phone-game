"""Offline reconciliation of field trials and world traces; no server access."""
from pathlib import Path
import json
from hashlib import sha256
from statistics import median
from collections import Counter
from html import escape
base=Path(__file__).resolve().parent
root=base.parents[1]
dist=root/"dist/Phase4.1"
dist.mkdir(parents=True,exist_ok=True)
apk="47320187a3b79e28e8c0ff4f648296fc648991aa34e6d60d24e9980eff97e25d"
names=dict(shi="石遥",wu="乌澈",mi="弥朔",xia="夏芒",tao="陶茵",player="旅人")
goods=dict(ore="矿石",meal="行粮",book="术书",type="铜活字")
def digest(p):
    return sha256(p.read_bytes()).hexdigest()
def read(p):
    return json.loads(p.read_text("utf8"))
def extract(path,prefix):
    return [json.loads(l[len(prefix):]) for l in path.read_text("utf8").splitlines() if l.startswith(prefix)]
def tally(receipts):
    paid=Counter()
    trips=Counter()
    sent=Counter()
    prices={k:set() for k in goods}
    ids=set()
    for r in receipts:
        assert r["id"] not in ids and r["qty"]==2 and r["price"]>=2
        ids.add(r["id"])
        assert set(r["crew"])==set(r["payout"]) and len(r["crew"])==len(set(r["crew"]))
        assert r["cut"]+sum(r["payout"].values())==r["fee"]
        assert r["cut"]==int(bool(r["group"]))
        paid.update(r["payout"])
        trips.update(r["crew"])
        sent[r["good"]]+=r["qty"]
        prices[r["good"]].add(r["price"]//2)
    return dict(paid=paid,trips=trips,sent=sent,prices={k:sorted(v) for k,v in prices.items()})

long_file=base/"worlds.txt"
for key,marker in [("worlds","PASS world economies"),("branch","PASS branching worlds")]:
    log=(base/(key+".txt")).read_text("utf8")
    assert marker in log and "ERROR:" not in log and "FAIL " not in log
    assert apk in log and digest(base/(key+".gd")) in log

worlds=[]
for r in extract(long_file,"END "):
    n=r["seed"]
    def trace(k): return extract(long_file,f"{k} {n} ")
    receipts=trace("FREIGHT")
    samples=trace("MONTH")
    notices=trace("NOTICE")
    calc=tally(receipts)
    assert r["finished"]==len(receipts) and r["notices"]==len(notices)
    assert r["wealth"]==r["base"]==2622 and r["seconds"]==3600 and r["reloads"]==63
    assert dict(calc["sent"])==r["sent"] and r["funds"]["earned"]==sum(v["fee"] for v in receipts)
    assert r["shared"]==sum(len(v["crew"])>1 for v in receipts)
    for who in names:
        assert r["trips"][who]==calc["trips"][who] and r["earned"][who]==calc["paid"][who]
    assert len(samples)==60 and len({t["serial"] for t in notices})==len(notices)
    for s in samples:
        a=s["ledger"]
        assert a["shops"]+a["residents"]+a["escrow"]+a["earned"]+a["purchases"]-a["spent"]==2192
        assert s["worth"]==2622 and min(a.values())>=0
        assert all(0<=x<=8 for shop in s["shops"].values() for x in shop["stock"].values())
    r["prices"]=calc["prices"]
    r["samples"]=[dict(t=s["time"],public=s["guild"],goals=s["goals"],orgs=s["organisations"],**s["ledger"]) for s in samples]
    assert r["life"]["workshops"]<=r["used"]["book"]
    assert all(len(g["members"])==len(set(g["members"])) for s in samples for g in s["organisations"])
    r["paths"]={who:dict(Counter(s["goals"][who] for s in samples)) for who in names if who!="player"}
    r["missions"]=dict(Counter(t["title"] for t in notices))
    r["exits"]=sum("离开" in row["text"] for row in trace("LEDGER"))
    worlds.append(r)
assert [x["seed"] for x in worlds]==[71,72,819957]
branches=extract(base/"branch.txt","BRANCH ")
assert len(branches)==2 and branches[0]["groups"]!=branches[1]["groups"] and branches[0]["wealth"]==branches[1]["wealth"]==2622

sessions=[]
bills=[]
turns=[]
for seed in (71,819957):
    folder=base/("model-"+str(seed))
    book=read(folder/"ledger.json")
    assert book["mode"]=="cloud" and book["exit"]==0 and book["assets_verified"]==189
    for file,h in book["files"].items():
        p=root/file
        if file.endswith(".apk"):
            assert h==apk
            if not p.exists():
                print("External APK absent, only recorded hash checked.")
                continue
        assert digest(p)==h,file
    events=extract(folder/"engine.txt","TRACE ")
    def group(k): return [x for x in events if x["kind"]==k]
    start,stop,end,society,story=[group(k)[0] for k in ("start","local_clock","end","society","settlement")]
    assert start["seed"]==seed and start["player"]==story["player"]==[39,120]
    assert end["saved"] and end["requests"]==end["received"]==len(book["usage"])<=book["limit"]
    assert len(group("request"))==len(group("accepted"))==len(group("outcome"))==len(book["usage"])==len(book["transport"])
    company=society["companies"]
    assert society["wealth"]==company["base"]==2622
    calc=tally(company["contracts"])
    assert all(company["trips"][x]==calc["trips"][x] and company["earned"][x]==calc["paid"][x] for x in names)
    rows=[]
    previous=""
    for bill in book["usage"]:
        rid=bill["request_id"]
        net=book["transport"][rid]
        r,a,o=[next(x for x in group(k) if x["id"]==rid) for k in ("request","accepted","outcome")]
        who=a["actor"]
        assert who==r["actor"]==o["actor"] and r["group"]==a["group"]
        assert net["http_status"]==o["http"]==200 and o["reason"]==bill["status"]=="ok" and o["mode"]=="cloud"
        assert net["model_label"]==bill["model"]=="deepseek-flash" and not net["reasoning_nonempty"]
        assert net["thinking"]=="disabled" and net["reasoning_effort"]=="low" and bill["reasoning"]==0
        assert all(a["receipt"][key]==bill[key] for key in a["receipt"])
        raw=json.loads(net["answer"])
        assert raw["action"]==a["choice"] in r["allowed"] and raw["say"]==a["say"] and a["wait_frames"]>0
        facts=r["facts"]
        shown=a["shown_text"]
        kind="行动"
        if "negotiation" in facts:
            kind="协商"
            turn=facts["negotiation"]
            if "对方原话" in turn: assert turn["对方原话"]==previous
            previous=shown
            assert "decline" in r["allowed"] and any(shown in rec["text"] and rec["source"]=="云端" for rec in story["log"])
            if a["choice"]=="decline": assert "作罢" in shown
        elif "horizon" in facts:
            kind="生涯"
            assert a["choice"]=="career_"+a["career"]["focus"] and a["career"]["source"]=="云端"
        elif r["group"]=="recall":
            kind="追问"
            assert r["question"] and r["game_s"]>=210 and r["game_s"]>stop["game_s"]
            assert "打算" in r["question"] and a["choice"] in ["talk","decline"]
        if kind!="追问": assert not r["question"]
        row=dict(id=rid,who=who,kind=kind,at=a["game_s"],ms=o["ms"],frames=a["wait_frames"],
                 action=a["choice"],words=a["say"],shown=shown,choices=r["allowed"],question=r["question"])
        rows.append(row)
        turns.append(row)
        bills.append(bill)
    assert len([x for x in rows if x["kind"]=="追问"])==2
    history=group("memory")
    if seed==71:
        assert any(x["actor"]=="xia" and "查旧维护簿"==x["text"] for x in history)
        assert any(row["awards"]=={"wu":3,"tao":3} and row["lead"]=="wu" and min(row["hits"].values())>0 for row in story["chronicle"])
    else:
        assert any(x["actor"]=="xia" and "送达灯河铁铺，实收4灯铢" in x["text"] for x in history)
        assert any(r["action"]=="decline" and r["who"]=="tao" for r in rows)
        assert any(row["awards"]=={"mi":4,"xia":2} and row["lead"]=="mi" and min(row["hits"].values())>0 for row in story["chronicle"])
        assert any("同意" in x["text"] and x["source"]=="本地" for x in story["log"])
    examples=[dict(time=x["game_s"],actor=x["actor"],message=x["text"]) for x in history if x["actor"]=="xia" and ("查旧维护簿" in x["text"] or "运单" in x["text"] or "送达" in x["text"])]
    sessions.append(dict(seed=seed,cut=stop["game_s"],rows=rows,contracts=company["contracts"],groups=company["groups"],events=story["log"],facts=examples,missions=story["chronicle"]))
assert len(set(x["id"] for x in turns))==len(turns)==15
summary={k:sum(b[k] for b in bills) for k in ("prompt","completion","reasoning","cached","charge_nusd")}
summary.update(client_ms=median(x["ms"] for x in turns),gateway_ms=median(b["elapsed_ms"] for b in bills),
               worst_ms=max(x["ms"] for x in turns),min_frames=min(x["frames"] for x in turns),counts=dict(Counter(x["kind"] for x in turns)))
report=dict(apk=apk,worlds=worlds,branches=branches,live=sessions,stats=summary)
(base/"review.json").write_text(json.dumps(report,ensure_ascii=False,indent=2)+"\n",encoding="utf8")
print("PASS long runs, cash ledger, cargo, player branches, 15 matched official receipts",summary)
# No external scripts or requests. All model-supplied content uses textContent.
template="""<!doctype html><html lang="zh-CN"><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>月弦遗歌 · 三个世界</title>
<style>
*{box-sizing:border-box}body{margin:0;color:#fff3d9;background:radial-gradient(ellipse at 70% 0%,#22474c,transparent 43em),#0a222c;font:16px/1.7 system-ui,'Microsoft YaHei',sans-serif}
main{margin:3em auto;width:min(1000px,92%)}h1{color:#ffdc8d;font:700 clamp(35px,6vw,60px)/1.5 'STSong','SimSun',serif;margin:.15em 0}
h2,h3,p{margin:.4em 0}h2{font-size:1.3em}b,h3,summary{color:#85e3d0}small,footer{color:#bfd6d4}header{border-bottom:1px solid #3a5d61;padding-bottom:1.4em}
section,article{background:#123540;border:1px solid #365960;border-radius:16px;padding:1.2em;margin:1.2em 0}article{background:#0d2a34;padding:1em;margin:.25em 0}
.grid{display:grid;gap:12px;grid-template-columns:repeat(auto-fit,minmax(min(250px,100%),1fr));margin:1em 0}
strong{color:#ffda8c}button{background:#274850;color:inherit;cursor:pointer;border:1px solid #57817f;border-radius:11px;font:inherit;padding:.4em 1em}
button[aria-pressed=true]{background:#ffda8d;color:#153039}nav{display:flex;flex-wrap:wrap;gap:10px;margin-top:.75em}
svg{width:100%;height:auto}input{width:100%;accent-color:#ffc87c} output{color:#ffda8c}details{border-bottom:1px solid #365960;padding:.58em 0;overflow-wrap:anywhere}
summary{cursor:pointer}p{overflow-wrap:anywhere}footer{margin:1em 0;overflow-wrap:anywhere}#events{border-left:3px solid #ffd68c;padding-left:1em}
@media(max-width:560px){body{font-size:15px}section{padding:.85em}main{margin:1.3em auto}}
</style><main><header><b>山外旅人　 /　 PHASE 4.1　 /　 验收记录</b>
<h1>三个世界，五种选择</h1>
<p>从折枝驿出发，同样五个人走出了哪些不同的路？拖动时间轴查看生涯与行会，再查阅云端协商、现场选择和实际分账。</p>
<small>读取本页内嵌的实测记录，无需网络，不会发起推理或收费。</small></header>
<section><b>01　独立模拟　 /　 正式 APK 资源 · 本地规则</b>
<h2>货物到达，钱去了哪里？</h2><nav id="seeds"></nav>
<div id="headline" class="grid"></div>
<h3>三家商号可用现金总额　·　灯铢</h3>
<svg id="series" viewBox="0 0 800 176" aria-label="每分钟三家商号余额总和"></svg>
<label for="minute">拖动查看这一分钟　<output id="minuteLabel"></output></label>
<input type="range" id="minute" value="59" min="0" max="59" step="1">
<p id="people"></p><p id="clubs"></p><p id="point"></p><p id="shares"></p>
<small>曲线按每个游戏分钟采样。运单签约后，买方的货款与运费暂存于托管账户。货到再付给卖方、人物与行会。除图中三家商号外，世界另有灯岸客栈、居民与个人钱包。</small>
<h3>这一个小时</h3><div id="receipts" class="grid"></div><p id="charters"></p>
</section>
<section><b>02　相同种子 71　 /　 开局选择</b><h2>旅人自己创团会怎样？</h2>
<p>只在一边创团、邀请石遥并投入 1 灯铢。此后两边都不再操作。15 分钟后分别核对组织、个人余额和运量。</p>
<div class="grid" id="branch"></div></section>
<section><b>03　真实推理　 /　 DeepSeek Flash · 15 次回执</b>
<h2>协商和职业选择</h2><nav id="calls"></nav><div id="events"></div>
<small>展开条目可查看上游自由文本与角色实际显示的文字。提议、还价、拒绝和职业方向使用引擎核验的动作生成条款。模型输出中可能有不准确的细节。</small>
<div id="conversation"></div></section>
<footer>长时间本地模拟与真实推理分别运行。测试在桌面 Godot 中运行，安卓模拟器使用离线规则单独验收。每次调用均关闭思考、强度 low。详见 Verification.zip 中的 evidence/phase41。<br>APK SHA-256　<span id="hash"></span></footer></main>
<script>
const report=__DATA__;
const who={shi:"石遥",mi:"弥朔",tao:"陶茵",wu:"乌澈",xia:"夏芒",player:"旅人"};
const goods={ore:"矿石",type:"铜活字",book:"术书",meal:"行粮"};
const el=id=>document.getElementById(id);
const add=(to,kind,label)=>{const n=document.createElement(kind);n.textContent=label;to.append(n);return n};
function card(to,heading,text){const c=add(el(to),"article","");add(c,"b",heading);add(c,"p",text)}
function tabs(id,rows,select){let bar=el(id);for(const row of rows){let b=add(bar,"button","世界 "+row.seed);b.onclick=()=>{for(const x of bar.children)x.setAttribute("aria-pressed",String(x===b));select(row)}} bar.firstChild.click()}
function select(w){
 el('headline').replaceChildren();el('receipts').replaceChildren();
 card('headline',w.finished+' 单交付 · '+w.shared+' 份合运','同时最多 '+w.concurrent+' 支货队，连同讨伐队最多 '+Math.max(w.concurrent,w.parallel)+' 支队伍');
 card('headline',w.notices+' 次独立事件结算','组织分红 '+w.dividend+' 灯铢，合计运费 '+w.funds.earned+' 灯铢');
 card('headline',w.reloads+' 次重载核对','开局 '+w.base+' → 结束 '+w.wealth+' 灯铢');
 card('headline',w.life.reforms+' 次改宗旨 · '+w.life.departures+' 次退出',w.life.contests+' 次争单，术书实作 '+w.life.workshops+' 次');
 const series=el('series'),points=w.samples;
 function plot(tag,a,text){const n=document.createElementNS('http://www.w3.org/2000/svg',tag);for(const k in a)n.setAttribute(k,a[k]);if(text)n.textContent=text;series.append(n);return n}
 const x=i=>60+i*12, y=v=>151-v*.65;
 function inspect(){let i=+el("minute").value,s=points[i];series.replaceChildren();
 for(const v of [0,50,100,150,200]){plot('path',{d:'M60 '+y(v)+'H780',stroke:'#365961'});plot('text',{x:6,y:y(v)+6,fill:'#bed5cf','font-size':17},String(v))}
 plot('polyline',{points:points.map((r,k)=>x(k)+','+y(r.shops)).join(' '),fill:'none',stroke:'#86e2ca','stroke-width':3});
 plot('path',{d:'M'+x(i)+' 10 V152',stroke:'#ffda8c','stroke-width':1.5});plot('circle',{cx:x(i),cy:y(s.shops),r:6,fill:'#ffda8c'});
 el('minuteLabel').textContent=i+' 分 · 商号 '+s.shops+' 灯铢';
 const aims={trade:'商贸',research:'研究',venture:'冒险'};
 el('people').textContent=Object.keys(s.goals).map(id=>who[id]+' · '+aims[s.goals[id]]).join('　');
 el('clubs').textContent=s.orgs.map(c=>c.name+'（'+c.goal+'）'+c.members.map(id=>who[id]).join('、')).join('　')||'行会尚未成立';
 el('point').textContent='托管 '+s.escrow+'　居民 '+s.residents+'　累计运费 '+s.earned+'　公会预算 '+s.public;
 el('shares').textContent='商号 '+s.shops+' + 托管 '+s.escrow+' + 居民 '+s.residents+' + 运费 '+s.earned+' + 收购 '+s.purchases+' − 消费与路费 '+s.spent+' = 2192';
 }
 el('minute').oninput=inspect;inspect();
 for(let k of ['ore','type','book','meal'])card('receipts',goods[k]+' · 运抵 '+w.sent[k]+' 件','已结算批价每件 '+w.prices[k].join(' / ')+' 灯铢');
 el('charters').textContent=w.end_groups.map(o=>o.name+' · '+o.members.map(x=>who[x]).join('、')+'，完成 '+o.done+' 单，分红 '+o.paid).join('。');
}
function show(run){
 let box=el('conversation');box.replaceChildren();
 el('events').textContent='第 '+run.cut+' 游戏秒后停止自动调用。再用本地规则加速到第 210 秒，此时才分别询问两位旅人。实际结算 '+run.contracts.length+' 单。';
 add(box,'h3','夏芒的足迹');
 for(const x of run.facts)add(box,'p',x.time+' 秒　'+x.message);
 add(box,'h3','实际结算');
 for(const m of run.missions)add(box,'p',m.title+'　'+Object.entries(m.awards).map(([k,v])=>who[k]+' '+v+' 灯铢').join('，')+' · '+m.result);
 if(run.seed===819957)add(box,'p','夏芒还价后，弥朔在自动调用结束后由本地规则确认了条款。');
 add(box,'h3','上游回复与界面');
 for(const r of run.rows){let item=add(box,'details','');item.open=r.kind==='协商';add(item,'summary',r.at+' 秒　'+who[r.who]+'　'+r.kind+' · '+r.action+' · '+r.ms+' ms');
 if(r.question)add(item,'p','旅人　'+r.question);
 add(item,'p','模型原文　'+r.words);add(item,'strong','游戏显示　'+r.shown);
 add(item,'p','可选动作　'+r.choices.join(' / '));add(item,'small','请求 '+r.id+' · 等待 '+r.frames+' 帧')}
}
tabs('seeds',report.worlds,select);tabs('calls',report.live,show);
for(const b of report.branches)card("branch",b.choice==="idle"?"留在驿站":"创立旅人团","余额 "+b.balance+" 灯铢。"+b.groups.map(g=>g.name+" · "+g.members.map(x=>who[x]).join("、")).join("，")+"。运出 "+b.shipments.type+" 件铜活字。");
el("hash").textContent=report.apk;
</script></html>"""
data=json.dumps(report,ensure_ascii=False,separators=(",",":")).replace("<","\\u003c")
(dist/"AI-Journeys.html").write_text(template.replace("__DATA__",data),encoding="utf8")
