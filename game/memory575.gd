extends RefCounted
# The journals contain receipts, not a transcript. Keep their chronological order
# and the existing limits. Goals, inventory, learned skills and active agreements
# still come directly from their respective simulation systems.
const R=preload("res://registry.gd")
const RESEARCH=["field56","inquiry","discovery","clue","trace","expedition","joint","field58","venture58"]
const COMPANY=["team","pair","allies","join","leave","passed","pact","band","breach","rescue","aid","lost"]
const STUDY=["lesson","master","teach","learn"]
const OUTCOME={"kept":"守约","failed":"未完成","broken":"撤约","refused":"拒绝","expired":"到期","resolved":"结案"}
const HISTORIC=["当初","最早","第一次","起初","最初","最开始"]
const PARTNER=["和我","我们","咱们","跟我","旅人","教我","救我","我救","你我","我和"]
const THEMES=["救","援","同行","同伴","帮忙","约定","撤约","失约","种园","水闸","山泉","分流","回水","调查","遗迹","线索","核对","共研","灯龛","勘灯","织谱","渡口","退潮","火球","风刃","教学","得救","霜籽","口粮","学习","搭档","转折","异象","药圃","归灯","风脉"]

# The guild has always displayed rapport plus the shared travel score.
# Dialogue and the companion sheet should show the same total.
static func trust(s,id):
	return s.get("folk",{}).get(id,{}).get("trust",{}).get("player",0)+(s.trust if id=="xia" else 0)

static func has_any(line,words):
	for word in words:
		if word in line: return true
	return false

# Eight freshest events are unconditional. Reserve the latest receipt of each
# trade type, then evict duplicates and overrepresented kinds before rare facts.
static func prune(rows):
	if rows.size()<=32: return
	var best=100000
	var drop=-1
	var trades={}
	var kinds={}
	var seen={}
	for i in range(rows.size()-1,-1,-1):
		var e=rows[i]
		var key=e.key
		var receipt=key.get_slice("_",0)
		var keep=false
		if (key=="east_market" or e.has("swap")) and receipt in ["east","study","equip","deal"] and not trades.has(receipt):
			trades[receipt]=true
			keep=true
		var tag=[key,e.peer,e.source,e.result]
		var repeated=seen.has(tag)
		seen[tag]=true
		kinds[key]=kinds.get(key,0)+1
		if keep or i>=rows.size()-8: continue
		var rank=mini(4,e.weight)
		if key in ["water","seed","first","expedition","breach","venture58"]: rank+=13
		elif key in STUDY or key in RESEARCH or key in ["rescue","aid","lost","boss"]: rank+=9
		elif key in COMPANY or key=="deal": rank+=5
		if e.peer=="player": rank+=4
		if e.source=="未来计划" or e.source=="传闻" or e.source.begins_with("个人判断"): rank=0
		if repeated: rank-=32
		rank-=mini(8,kinds[key]-1)
		if rank<=best:
			best=rank
			drop=i
	if drop>=0: rows.remove_at(drop)

# Social anchors run newest first. Keep four fresh, then prefer a mix of
# event kinds, different partners and distinct outcomes over repeat successes.
static func anchor(rows,item):
	rows.push_front(item)
	if rows.size()<=12: return
	var seen={}
	var best=10000
	var drop=12
	for i in rows.size():
		var e=rows[i]
		var sig=[e.kind,e.get("peer",""),e.get("outcome","")]
		var rank=e.weight+int(e.kind in ["转折","遗迹","同行"])*6+int(e.get("peer","")=="player")*3
		if seen.has(sig): rank-=20
		seen[sig]=true
		if i>=4 and rank<=best:
			best=rank
			drop=i
	rows.remove_at(drop)

# Two bounded milestones per pair survive removal of all the original pages.
# Never infer details for legacy totals with no remaining event text.
static func mark(r,stamp,impact):
	var key=""
	if stamp.result=="kept" and r.kept==1: key="first_kept"
	if stamp.result=="broken" or (stamp.result=="failed" and not r.has("setback")): key="setback"
	if key=="" or r.has(key) and r[key].result=="broken": return
	var event=stamp.duplicate()
	event.text=(stamp.text.left(76-impact.length())+impact).left(76)
	r[key]=event

static func named(peer,line):
	if line=="": return false
	if peer=="player": return has_any(line,PARTNER)
	return peer in R.CAST and R.CAST[peer] in line

static func tie_rows(g,id,line):
	var rows=[]
	for other in g.s.folk.keys()+["player"]:
		var r=g.Social.tie(g,id,other)
		if not r: continue
		var row={"姓名":g.guild.tag(other),"守约":r.kept,"撤约":r.broken,"搭档":r.partners,"最近":r.get("last",{}).get("text","")}
		var named_peer=named(other,line)
		if named_peer or has_any(line,["约定","守约","失约","承诺","撤约","搭档"]):
			for k in ["first_kept","setback"]:
				if not r.has(k): continue
				var e=r[k]
				var label="首次守约" if k=="first_kept" else OUTCOME[e.result]+"经历"
				row[label]="%ds %s · %s"%[e.at,e.kind,e.text]
				if e.seq==r.serial: row["最近"]=label
		rows.append([int(named_peer)*8+int(r.partners)*2+int(other=="player"),r.serial,row])
	rows.sort_custom(func(x,y):return x[0]>y[0] if x[0]!=y[0] else x[1]>y[1])
	return rows.slice(0,3).map(func(x):return x[2])

static func history(entries,line):
	var rows=[]
	var early=has_any(line,HISTORIC)
	for e in entries:
		var peer=e.get("peer","")
		var rank=e.weight+int(named(peer,line))*15+int(e.kind in line)*10+int(e.kind=="转折" and early)*9
		if e.get("outcome","") in OUTCOME and OUTCOME[e.outcome] in line: rank+=8
		if line!="":
			for term in THEMES:
				if term in line and term in e.text: rank+=5
		rows.append([rank,e])
	rows.sort_custom(func(a,b):return a[0]>b[0] if a[0]!=b[0] else (a[1].seq<b[1].seq if early else a[1].seq>b[1].seq))
	var out=[]
	var seen={}
	for row in rows:
		var e=row[1]
		var other=e.get("peer","")
		var partner=R.CAST.get(other,"旅人" if other=="player" else "")
		var label=OUTCOME.get(e.get("outcome",""),"")
		var sig=[e.text,other,label]
		if seen.has(sig): continue
		seen[sig]=true
		out.append("亲历 #%d %s%s%s · %s"%[e.seq,e.kind,("·"+partner) if partner!="" else "",("·"+label) if label!="" else "",e.text])
		if out.size()>=3: break
	return out

# Topic and named participants beat distance or incidental importance. In a
# historical question, break ties by time instead of always taking the latest.
static func score(e,line):
	if line=="": return 3 if e.key in ["replan","breach","lost","expedition","inquiry"] else 0
	var rank=int(named(e.peer,line))*14
	if has_any(line,["伙伴","组队","同行","同伴","信任","一起","搭档"]) and e.key in COMPANY: rank+=7
	if has_any(line,["探索","遗迹","发现","线索","调查","见过","见到","查过","目睹","亲眼","看到","异象","异常"]) and e.key in RESEARCH: rank+=9
	if has_any(line,["教","学会","师傅","传授","请教","心得"]) and e.key in STUDY: rank+=10
	if has_any(line,["亲眼","亲见","亲历","自己见","亲自"]) and e.source=="亲历": rank+=4
	if has_any(line,["传闻","消息","谁说","听到","听说","转述"]) and e.source in ["传闻","当面转述","水闸公报","驿站消息"]: rank+=8
	if has_any(line,["异象","异变","调查队","异常"]) and e.key in ["field58","venture58"]: rank+=12
	if has_any(line,["救","帮过"]) and e.key in ["rescue","aid","relief"]: rank+=12
	for word in THEMES:
		if word in line and word in e.result: rank+=5
	# Catch names of sites, items and skills not covered by the topic groups.
	for j in range(line.length()-2):
		if line.substr(j,3) in e.result:
			rank+=12
			break
	return rank

static func select(rows,line,limit):
	if limit<=0: return []
	# When a named contact or concrete subject matches, don't pad the answer
	# with unrelated errands. Recent outcomes are already separate.
	if line!="":
		var matched=rows.filter(func(row):return row[2]>0)
		if matched: rows=matched
	var early=has_any(line,HISTORIC)
	var newest=has_any(line,["最近","刚才","上次","刚刚"])
	if newest or early:
		for i in rows.size():
			var offset=i if early else rows.size()-1-i
			rows[i][0]+=maxi(0,8-offset)
	rows.sort_custom(func(a,b):return a[0]>b[0] if a[0]!=b[0] else (a[1].serial<b[1].serial if early else a[1].serial>b[1].serial))
	var facts={}
	var counts={}
	var result=[]
	for row in rows:
		var e=row[1]
		var sig=[e.result,e.peer,e.source]
		if facts.has(sig) or counts.get(e.key,0)>=2: continue
		counts[e.key]=counts.get(e.key,0)+1
		facts[sig]=true
		result.append(e)
		if result.size()>=limit: break
	return result
