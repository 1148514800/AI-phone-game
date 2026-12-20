"""Replay actual logged snapshots and join the provider request IDs, offline."""
from pathlib import Path
import json, os, re, sys, hashlib, statistics
os.chdir(Path(__file__).resolve().parents[3])
folder=Path("evidence/phase23/model")

trace=[json.loads(x[6:]) for x in (folder/"engine.txt").read_text(encoding="utf8").splitlines() if x.startswith("TRACE ")]
ledger=json.loads((folder/"ledger.json").read_text(encoding="utf8"))
usage={r['request_id']:r for r in ledger["usage"]}
requests={e['id']:e for e in trace if e['kind']=='request'}
decisions={e['id']:e for e in trace if e['kind']=='accepted'}
assert len(requests)<=ledger['limit'] and set(usage)<=set(requests)
assert len(requests)==sum(r["kind"]=="request" for r in trace)
assert len(decisions)==sum(r["kind"]=="accepted" for r in trace)
assert len(usage)==len(ledger["usage"])
assert ledger['mode']=='cloud' and trace[-1]['saved'] and decisions
for i,e in decisions.items():
    r=e['receipt']
    assert i==r['request_id'] and requests[i]['actor']==e['actor'] and e['choice'] in requests[i]['allowed']
    assert all(r[k]==usage[i][k] for k in ['model','prompt','completion','cached','reasoning'])
    assert usage[i]['status']=='ok' and e['wall_ms']>requests[i]['wall_ms']
    # The initial driver could start the next turn on the same frame
    # and reset wait_frames. Always pair the two clocks by request ID.
    assert e["game_s"]>requests[i]["game_s"]
    if "first" not in folder.parts: assert e["wait_frames"]>0
s=[e for e in trace if e["kind"]=="sample"]
apk="dist/Phase2.3/MountainTraveler-Phase2.3.apk"
first="first" in folder.parts
tag="首轮测试包" if first else "最终试玩包"
if not first and Path(apk).exists():
    assert ledger["files"][apk]==hashlib.sha256(Path(apk).read_bytes()).hexdigest()

asked={}
for event in trace:
    if event["kind"]=="player_question": q=event["text"]
    if event["kind"]=="request" and event["mode"]=="chat": asked[event["id"]]=q
outcomes={e["id"]:e for e in trace if e["kind"]=="outcome"}
assert set(outcomes)==set(requests)==set(usage)
assert all((i in decisions)==(x["reason"]=="ok") for i,x in outcomes.items())
events=[]
for i,e in requests.items():
    d=decisions.get(i,{})
    x=usage.get(i,{"status":"not_recorded","elapsed_ms":None})
    events.append(dict(reason=outcomes[i]["reason"],actor=e["actor"],time=e["game_s"],kind=e["mode"],status=x["status"],action=d.get("choice"),say=d.get("say",""),end=d.get("game_s"),wait=x["elapsed_ms"],question=asked.get(i,""),prior=e["prior_turns"],display=d.get("shown_text","")))
good=[x for x in usage.values() if x["status"]=="ok"]
totals={"build":tag,"apk":ledger["files"][apk],"model":trace[0]["provider"],"seconds":trace[-1]["game_s"],"requested":len(requests),"gateway_ok":len(good),"median_ok_ms":statistics.median(x["elapsed_ms"] for x in good),"accepted":len(decisions),"chat_actors":sorted(set(e["actor"] for e in decisions.values() if e["mode"]=="chat")),"automatic_actors":sorted(set(e["actor"] for e in decisions.values() if e["mode"]!="chat")),"accepted_by_actor":trace[-1]["decisions"],"saved":trace[-1]["saved"],"prompt":sum(x["prompt"] or 0 for x in usage.values()),"completion":sum(x["completion"] or 0 for x in usage.values()),"followup_actors":sorted(set(e["actor"] for i,e in decisions.items() if requests[i]["prior_turns"]>0))}
if not first:
    for name, digest in ledger["files"].items():
        source=folder/"baseline/app.py" if name=="gateway/app.py" else Path(name)
        if source.is_file(): assert hashlib.sha256(source.read_bytes()).hexdigest()==digest,name
assert trace[-1]["received"]==len(decisions)
assert all(trace[-1]["history"][a]["world"]["actions"]==sum(d["actor"]==a for d in decisions.values()) for a in trace[0]["participants"])
fields=[e for e in trace if e["kind"]=="field_message" and e["source"]=="云端"]
matched=[]
for i,e in requests.items():
    d=decisions.get(i,{})
    x=usage.get(i,{})
    shown=next((m["game_s"] for m in fields if m["id"]==e["actor"] and m["line"]==d.get("shown_text") and m["game_s"]>=d.get("game_s",float("inf")) and m["game_s"]-d["game_s"]<=13),None)
    matched.append(dict(request_id=i,reason=outcomes[i]["reason"],client_ms=outcomes[i]["ms"],actor=e["actor"],kind=e["mode"],start=e["game_s"],prior_turns=e["prior_turns"],
        status=x.get("status","not_recorded"),ms=x.get("elapsed_ms"),accepted=d.get("game_s"),choice=d.get("choice"),
        wait_frames=None if first else d.get("wait_frames"),message=asked.get(i),reply=d.get("say"),display=d.get("shown_text"),field_at=shown,
        jobs=d.get("jobs"),local_jobs=d.get("local_jobs")))
    events[len(matched)-1]["visible"]=shown
totals.update(accepted_chat=sum(e["mode"]=="chat" for e in decisions.values()),accepted_autonomous=sum(e["mode"]!="chat" for e in decisions.values()),visible_cards=None if first else sum(r["field_at"] is not None for r in matched))
totals.update(reasons={k:sum(v['reason']==k for v in outcomes.values()) for k in sorted(set(v["reason"] for v in outcomes.values()))},invitations=sum(e["kind"]=="invitation" for e in trace),joins=trace[-1]["joined_count"],escort_reports=trace[-1]["escorts_finished"])
(folder/"by-request.json").write_text(json.dumps(matched,ensure_ascii=False,indent=2)+"\n",encoding="utf8")
(folder/"review.json").write_text(json.dumps(totals,ensure_ascii=False,indent=2)+"\n",encoding="utf8")
print(json.dumps(totals,ensure_ascii=False))
roads=json.loads(re.search(r"const TRAILS=(\[.*?\n\])",Path("game/valley.gd").read_text(encoding="utf8"),re.S)[1])
payload=json.dumps([s,events,roads],ensure_ascii=False,separators=(',',':')).replace('<',r'\u003c')
page="""<!doctype html>
<html lang="zh-CN"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>山外旅人 · 两个世界的行程对照</title>
<style>
*{box-sizing:border-box}.score{color:#ffd28c;font-size:17px;font-weight:600}body{margin:auto;padding:24px;max-width:1040px;background:#0c222c;color:#f8ecd4;font:16px/1.55 "Microsoft YaHei",sans-serif}h1{font-size:clamp(23px,4vw,34px);margin:6px 0}p{margin:8px 0 18px;color:#c0d7d6}small{color:#f9c778}nav{display:flex;flex-wrap:wrap;gap:8px}button{font:inherit;background:#23515a;color:white;border:0;border-radius:10px;padding:8px 18px;cursor:pointer}button.sel{background:#ffd28c;color:#152d34}section{display:grid;grid-template-columns:minmax(210px,36%) 1fr;gap:18px}article,svg{width:100%;background:#143440;border-radius:16px}article{padding:16px 20px;margin-bottom:12px}b{font-size:20px}#time{float:right;color:#ffd28c;font-variant-numeric:tabular-nums}input{width:100%;margin:16px 0 22px;accent-color:#ffc76a}#rows button{display:block;width:100%;text-align:left;background:#1e424e;margin:8px 0;font-size:15px;padding:9px 14px}#rows button.sel{border-left:5px solid #ffc76a;background:#284e58;color:white}#rows button span{display:block;color:#cae4e2;margin-top:3px}#rows strong{color:#ffd18d}#cloud b{color:#ffcc74}#local b{color:#7de1cf}#rows{overflow:auto;max-height:345px}footer{font-size:14px;color:#a3c5c6;margin-top:15px}svg{max-height:570px}
@media(max-width:600px){body{padding:16px}section{grid-template-columns:38% 1fr;gap:10px}article{padding:11px;font-size:13px}button{padding:8px 10px}b{font-size:16px}#rows{grid-column:span 2}#rows button{font-size:14px}#stats{display:contents}svg{grid-row:span 2}}
</style>
<small>山外旅人　 /　 2.3　 ·　 BUILD　 ·　 云端实测回看</small>
<h1>同一片山谷，两种决定</h1>
<div class="score">COUNT 次请求　·　OK 次有效返回　·　USED 次游戏采纳</div>
<p>五个人，22 个敌人。两次新旅程同时运行，两组旅人都先接西桥委托。拖动时间或点一条记录，比较模型参与后和本地规则下的实际位置。</p>
<div id="time"></div><nav id="cast"></nav>
<input type="range" id="at" aria-label="游戏时间">
<section><svg id="map" viewBox="0 0 320 528" aria-label="两组坐标变化"></svg>
<div id="stats"><article id="cloud"></article><article id="local"></article><div id="rows"></div></div></section>
<footer>金色圆点为云端参与组，青色方块为本地组。虚线连接实测坐标。共 COUNT 次请求，网关收到 OK 次有效结果，游戏采纳 USED 次。文字为上游原始回复，可能有误，世界状态以引擎记录为准。两组均在桌面引擎运行 APK 内的资源，云端组玩家接委托后留在驿站等邀约，期间向每人询问一次。此轮未收到有效邀约。此页离线回看不会调用模型。</footer>
<script>
const [S,E,R]=DATA;
const el=id=>document.getElementById(id), slider=el('at'), names={mi:'弥朔',shi:'石遥',wu:'乌澈',xia:'夏芒',tao:'陶茵'};
const words={turn_back:'折返',share:'送出干粮',break:'协助破防',screen:'贴身掩护',wait:'等待',aid:'当面送粮',meet:'会合',meet_up:'前来会合',survey_stop:'查浅槽',gather_stop:'顺道采药',forage:'西桥药圃',push:'加快脚步',cautious:'谨慎慢行',garden:'屋顶种园',seed:'霜籽花台',survey:'浅槽',pipe:'查铜管',note:'旧维护簿',watch:'巡查',talk:'交谈',botany:'火塘寒苔',cook:'烹煮',sleep:'歇脚',rest:'休整',supplies:'汲水',buy:'买粮',pair:'等候队友',report:'返驿交付',decline:'暂缓',bridge:'查验浮桥',supply:'送粮',remedy:'制药',herb:'药草',moss:'寒苔',cutting:'枝条',water:'井水'};
let who='tao';
slider.max=S.length-1;slider.value=Math.max(0,S.findIndex(x=>x.game_s>=100));
function point(p){return p.map(x=>4*x).join(',')}
function draw(){
const n=Number(slider.value),t=S[n].game_s,state=S[n].states[who];
el('time').textContent=t.toFixed(1)+' 秒';
el('cast').replaceChildren(...Object.keys(names).map(k=>{let b=document.createElement('button');b.textContent=names[k];b.className=k===who?'sel':'';b.onclick=()=>{who=k;draw()};return b}));
let chart='<rect width="320" height="528" fill="#21483f" rx="14"/>';
for(const y of [33,72,103.5])chart+='<rect width="320" height="13" y="'+(y*4-7)+'" fill="#438594"/>';
for(const path of R)chart+='<polyline points="'+path.map(point).join(' ')+'" fill="none" stroke="#978361" stroke-width="10" stroke-linejoin="round"/>';
for(const [x,y,name] of [[14,45,'雪线'],[196,62,'种园'],[176,205,'火塘'],[13,373,'药圃'],[185,486,'折枝驿']])chart+='<text x="'+x+'" y="'+y+'" font-size="17" fill="#fff5d8">'+name+'</text>';
for(const [mode,color,title] of [['local','#7de1cf','本地规则'],['trial','#ffcc74','真实模型参与']]){
const a=state[mode],target=el(mode==='local'?'local':'cloud'),h=document.createElement('b'),q=document.createElement('div');
h.textContent=title+' · '+(words[a.task]||a.task)+(a.stance?' / '+(words[a.stance]||a.stance):'');
q.textContent='坐标 ('+a.pos.join(', ')+')　生命 '+a.hp+'　口粮 '+a.food+'　历练 '+a.xp+'　归来 '+a.trip+' 次　携带 '+(a.bag.map(v=>v==='seed'?'霜籽':words[v]||'矿石').join('、')||'无');
target.replaceChildren(h,q);
chart+='<polyline points="'+S.slice(0,n+1).map(r=>point(r.states[who][mode].pos)).join(' ')+'" stroke="'+color+'" stroke-width="3" opacity=".88" stroke-dasharray="6 4" fill="none"/>';
chart+='<g transform="translate('+point(a.pos)+')" fill="'+color+'" stroke="#0a2633" stroke-width="2">'+(mode==='local'?'<rect x="-9" y="-9" width="18" height="18"/>':'<circle r="7"/>')+'</g>'}
el('map').innerHTML=chart;
const entries=E.filter(r=>r.actor===who),at=entries.filter(o=>(o.end||o.time)<=t).at(-1);
el('rows').replaceChildren(...entries.map(r=>{let b=document.createElement('button'),h=document.createElement('strong'),note=document.createElement('span');b.className=r===at?'sel':'';
h.textContent=(r.end||r.time).toFixed(1)+' 秒 · '+(words[r.action]||r.action|| ({action_changed:'目标已变',plan_changed:'计划已变',upstream_timeout:'模型超时',model_format:'回复格式错误'}[r.reason]||r.reason))+(r.wait===null?'':'  /  '+r.wait+' ms');
note.textContent=(r.question?('你问　'+r.question+'　'):'主动决定　')+(r.say||'无生效的回复')+(r.prior?'　· 带上文':'')+(r.display&&r.display!==r.say?'　游戏内修正为「'+r.display+'」':'')+(r.visible!=null?'　· '+r.visible.toFixed(1)+' 秒显示':'');b.append(h,note);b.onclick=()=>{slider.value=S.findIndex(x=>x.game_s>=(r.end||r.time));draw()};return b}));
}
slider.oninput=draw;draw()
</script></html>"""
page=page.replace("BUILD",tag).replace("COUNT",str(len(requests))).replace("OK",str(len(good))).replace("USED",str(len(decisions)))
if not first: page=page.replace("let who='tao';","let who='mi';").replace("x.game_s>=100","x.game_s>=92.47")
out=Path("dist/Phase2.3")
out.mkdir(exist_ok=True, parents=True)
(out/("AI-First.html" if "--first" in sys.argv else "AI-Comparison.html")).write_text(page.replace("=DATA;","="+payload+";"),encoding="utf8")
print(len(s),"samples and",len(decisions),"verified decisions.")
