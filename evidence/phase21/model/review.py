"""Replay actual logged snapshots and join the provider request IDs, offline."""
from pathlib import Path
import json, os, re
os.chdir(Path(__file__).resolve().parents[3])
folder=Path("evidence/phase21/model")
trace=[json.loads(x[6:]) for x in (folder/"engine.txt").read_text(encoding="utf8").splitlines() if x.startswith("TRACE ")]
ledger=json.loads((folder/"ledger.json").read_text(encoding="utf8"))
usage={r['request_id']:r for r in ledger["usage"]}
requests={e['id']:e for e in trace if e['kind']=='request'}
decisions={e['id']:e for e in trace if e['kind']=='accepted'}
assert len(usage)==18 and set(usage)==set(requests)
assert ledger['mode']=='cloud' and trace[-1]['saved'] and len(decisions)==16
for i,e in decisions.items():
    r=e['receipt']
    assert i==r['request_id'] and requests[i]['actor']==e['actor'] and e['choice'] in requests[i]['allowed']
    assert all(r[k]==usage[i][k] for k in ['model','prompt','completion','cached','reasoning'])
    assert usage[i]['status']=='ok' and e['wait_frames']>0
s=[e for e in trace if e["kind"]=="sample"]
assert len(set(e['actor'] for e in decisions.values() if e["mode"]!="chat"))==5
assert len(set(e['actor'] for e in decisions.values() if e["mode"]=="chat"))==5
events=[dict(actor=e["actor"],time=e["game_s"],kind=e["mode"],status=usage[i]["status"],action=decisions.get(i,{}).get("choice"),say=decisions.get(i,{}).get("say",""),end=decisions.get(i,{}).get("game_s"),wait=usage[i]["elapsed_ms"]) for i,e in requests.items()]
roads=json.loads(re.search(r"const TRAILS=(\[.*?\n\])",Path("game/valley.gd").read_text(encoding="utf8"),re.S)[1])
payload=json.dumps([s,events,roads],ensure_ascii=False,separators=(',',':')).replace('<',r'\u003c')
page="""<!doctype html>
<html lang="zh-CN"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>山外旅人 · 两个世界的行程对照</title>
<style>
*{box-sizing:border-box}body{margin:auto;padding:24px;max-width:1040px;background:#0c222c;color:#f8ecd4;font:16px/1.55 "Microsoft YaHei",sans-serif}h1{font-size:clamp(23px,4vw,34px);margin:6px 0}p{margin:8px 0 18px;color:#c0d7d6}small{color:#f9c778}nav{display:flex;flex-wrap:wrap;gap:8px}button{font:inherit;background:#23515a;color:white;border:0;border-radius:10px;padding:8px 18px;cursor:pointer}button.sel{background:#ffd28c;color:#152d34}section{display:grid;grid-template-columns:minmax(210px,36%) 1fr;gap:18px}article,svg{width:100%;background:#143440;border-radius:16px}article{padding:16px 20px;margin-bottom:12px}b{font-size:20px}#time{float:right;color:#ffd28c;font-variant-numeric:tabular-nums}input{width:100%;margin:16px 0 22px;accent-color:#ffc76a}#rows button{display:block;width:100%;text-align:left;background:#1e424e;margin:8px 0;font-size:15px;padding:9px 14px}#rows button.sel{border-left:5px solid #ffc76a;background:#284e58;color:white}#rows button span{display:block;color:#cae4e2;margin-top:3px}#rows strong{color:#ffd18d}#cloud b{color:#ffcc74}#local b{color:#7de1cf}#rows{overflow:auto;max-height:345px}footer{font-size:14px;color:#a3c5c6;margin-top:15px}svg{max-height:570px}
@media(max-width:600px){body{padding:16px}section{grid-template-columns:38% 1fr;gap:10px}article{padding:11px;font-size:13px}button{padding:8px 10px}b{font-size:16px}#rows{grid-column:span 2}#rows button{font-size:14px}#stats{display:contents}svg{grid-row:span 2}}
</style>
<small>山外旅人　 /　 2.1　 ·　 实测回看</small>
<h1>同一片山谷，两种决定</h1>
<p>五个人，22 个敌人。两次新旅程同时运行，玩家留在驿站。拖动时间或点一条记录，比较模型参与后和本地规则下的实际位置。</p>
<div id="time"></div><nav id="cast"></nav>
<input type="range" id="at" aria-label="游戏时间">
<section><svg id="map" viewBox="0 0 320 528" aria-label="两组坐标变化"></svg>
<div id="stats"><article id="cloud"></article><article id="local"></article><div id="rows"></div></div></section>
<footer>金色为云端参与组，青色为本地组。圆点与方块是实测坐标，虚线只连接相邻采样点。两组均由本地引擎执行。全程 18 次请求，17 次有用量记录，16 次产生有效提议。发问从第 64 秒起，选择均由模型给出。文字保留原始回复，可能误述结伴关系，以实际事件为准。此页为桌面联调日志回放，不产生模型费用。</footer>
<script>
const [S,E,R]=DATA;
const el=id=>document.getElementById(id), slider=el('at'), names={mi:'弥朔',shi:'石遥',wu:'乌澈',xia:'夏芒',tao:'陶茵'};
const words={forage:'西桥药圃',push:'加快脚步',cautious:'谨慎慢行',garden:'屋顶种园',seed:'霜籽花台',survey:'浅槽',pipe:'查铜管',note:'旧维护簿',watch:'巡查',talk:'交谈',botany:'火塘寒苔',cook:'烹煮',sleep:'歇脚',rest:'休整',supplies:'汲水',buy:'买粮',pair:'等候队友',report:'返驿交付',decline:'暂缓',bridge:'查验浮桥',supply:'送粮',remedy:'制药',herb:'药草',moss:'寒苔',cutting:'枝条',water:'井水'};
let who='mi';
slider.max=S.length-1;slider.value=slider.max;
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
h.textContent=title+' · '+(words[a.task]||a.task);
q.textContent='坐标 ('+a.pos.join(', ')+')　生命 '+a.hp+'　口粮 '+a.food+'　历练 '+a.xp+'　归来 '+a.trip+' 次　携带 '+(a.bag.map(v=>v==='seed'?'霜籽':words[v]||'矿石').join('、')||'无');
target.replaceChildren(h,q);
chart+='<polyline points="'+S.slice(0,n+1).map(r=>point(r.states[who][mode].pos)).join(' ')+'" stroke="'+color+'" stroke-width="3" opacity=".88" stroke-dasharray="6 4" fill="none"/>';
chart+='<g transform="translate('+point(a.pos)+')" fill="'+color+'" stroke="#0a2633" stroke-width="2">'+(mode==='local'?'<rect x="-9" y="-9" width="18" height="18"/>':'<circle r="7"/>')+'</g>'}
el('map').innerHTML=chart;
const entries=E.filter(r=>r.actor===who),at=entries.filter(o=>(o.end||o.time)<=t).at(-1);
el('rows').replaceChildren(...entries.map(r=>{let b=document.createElement('button'),h=document.createElement('strong'),note=document.createElement('span');b.className=r===at?'sel':'';
h.textContent=(r.end||r.time).toFixed(1)+' 秒 · '+(words[r.action]|| (r.status==='ok'?'未采用':'用量未确认'))+'  /  '+r.wait+' ms';
note.textContent=r.say||'无生效的回复';b.append(h,note);b.onclick=()=>{slider.value=S.findIndex(x=>x.game_s>=(r.end||r.time));draw()};return b}));
}
slider.oninput=draw;draw()
</script></html>"""
Path("dist/Phase2.1/AI-Comparison.html").write_text(page.replace("=DATA;","="+payload+";"),encoding="utf8")
print(len(s),"actual samples.",len(decisions),"accepted, receipt matched. All five active and talking.")
