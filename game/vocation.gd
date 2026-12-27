extends RefCounted
# A career changes which legal work a traveller prefers. Progress comes
# from the authoritative trip, shipment and study records, never a reply.
const Resolve=preload("res://purpose58.gd")
const NAMES={"venture":"冒险","trade":"商贸","research":"研究"}
const START=preload("res://registry.gd").CAREER
const GOALS={"venture":"完成行程","trade":"交付运单","research":"增习法术或笔记"}
const ACTIONS={"career_venture":"venture","career_trade":"trade","career_research":"research"}
const RANK=6 # A live negotiation ranks above an uncommitted career review.
const CAP=2
const REVIEW_GAP=60.0
const LOCAL_GRACE=24.0
var reviewing=""
var expires=0.0
var next_cloud=0.0
var next_scan=0.0
var next_bid=INF

func setup(g):
	reviewing=""
	next_cloud=0.0
	next_scan=0.0
	next_bid=INF
	var s=g.s
	if s.has("careers"):
		for c in s.careers.values():
			if c.bid_at>0: next_bid=minf(next_bid,c.bid_at)
	else: s.careers={}
	for id in START:
		if id in s.careers: continue
		var key=START[id]
		if key=="research" and capacity(g,id)==0: key="venture"
		s.careers[id]={"focus":key,"source":"本地","since":s.clock,"due":s.clock+5.0,
			"serial":0,"baseline":total(g,id,key),"bid_at":0.0}

static func valid(s):
	if not s.has("careers"): return true # Upgrade a pre-4.0 journey in setup().
	if not s.careers is Dictionary or not s.get("folk") is Dictionary or s.careers.size()!=s.folk.size(): return false
	for id in s.folk:
		var c=s.careers.get(id)
		if not c is Dictionary or c.size()!=7 or c.get("focus") not in NAMES: return false
		if c.get("source") not in ["本地","云端","本机模型","模拟"]: return false
		for key in ["since","due","bid_at"]:
			if typeof(c.get(key)) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(c[key]) or c[key]<0: return false
		if c.since>s.clock or c.due<c.since: return false
		if c.bid_at>0 and (c.focus!="trade" or c.bid_at>36.0 or c.bid_at>s.clock+25.0): return false
		for key in ["baseline","serial"]:
			if not c.get(key) is int or c[key]<0: return false
	return true

func total(g,id,key):
	var f=g.s.folk[id]
	match key:
		"trade": return g.s.get("society",{}).get("trips",{}).get(id,0)
		"research": return f.study.skills.size()+f.study.notes.size()
	return int(f.trips)

func capacity(g,id):
	return maxi(0,2*g.study.SCHOOLS.size()-total(g,id,"research"))

func focus(g,id):
	return g.s.get("careers",{}).get(id,{}).get("focus",START.get(id,""))

func target(g,id):
	var c=g.s.careers[id]
	if c.focus=="research": return clampi(2*g.study.SCHOOLS.size()-c.baseline,1,CAP)
	return CAP

func progress(g,id):
	var c=g.s.careers[id]
	return clampi(total(g,id,c.focus)-c.baseline,0,target(g,id))

func info(g,id):
	if id not in g.s.get("careers",{}): return ""
	var c=g.s.careers[id]
	return "眼下%s · %s %d/%d · %s"%[NAMES[c.focus],GOALS[c.focus],progress(g,id),target(g,id),c.source]

func orders(g):
	# A notice is evidence of demand, not an offer to reserve a specific lot.
	var rows=[]
	for o in g.s.get("econ",{}).get("orders",[]):
		if o.stage!="open": continue
		rows.append("%s至%s，%s×%d，运费%d"%[g.supply.NAMES[o.src],g.supply.NAMES[o.dst],g.supply.GOODS[o.good],o.qty,o.fee])
		if rows.size()==2: break
	return rows

func idle(g,id):
	if g.s.folk[id].get("mind",{}).get("mode","")!="": return false
	if id in g.People.R.ISLAND and g.s.clock<g.s.folk[id].at and g.s.folk[id].trips==0: return false
	var f=g.s.folk[id]
	var a=g.guild.actor(g.s,id)
	return not f.jobs and not f.lost and f.mate=="" and a.hp>=45 and a.hurt<=0 and g.party.id(g)!=id and not g.tales.held(g,id) and not g.council.blocked(g,id) and g.enemy(a.pos,6)==null

func deadline(g,id):
	var c=g.s.careers[id]
	return maxf(c.since+60.0,c.due-75.0) if progress(g,id)>=target(g,id) and c.serial else c.due

func candidate(g):
	var s=g.s
	if reviewing!="" or s.clock<next_cloud or not s.has("careers"): return ""
	var best=""
	var earliest=INF
	for id in g.guild.IDS:
		if id in g.guild.pending: continue
		var due=deadline(g,id)
		if due>s.clock or not idle(g,id): continue
		if Resolve.opportunity(g,id): due-=120.0
		if due>=earliest: continue
		best=id
		earliest=due
	return best

func release(id):
	if reviewing==id: reviewing=""

func context(g,id):
	if reviewing!=id or g.s.clock>=expires or not idle(g,id): return {}
	var b=g.guild
	var f=g.s.folk[id]
	var c=g.s.careers[id]
	var d=b.PEOPLE[id]
	var phase={"轮次":c.serial,"方向":c.focus,"起点":c.baseline,"进度":info(g,id),
		"已交运单":total(g,id,"trade"),"已走行程":total(g,id,"venture"),"待运货物":orders(g)}
	phase["人生"]=g.Social.context(g,id)
	phase["近况"]=g.society.life.line(g,id)
	var possibility=Resolve.pending(g,id)
	if possibility: phase["尚在考虑"]=possibility
	if f.has("arc"):
		phase["阶段实绩"]=f.arc.log.slice(-3)
		phase["往来与承诺"]=f.arc.bond.slice(-3)
	phase["当前委托"]=g.s.saga.event.get("title","无")
	phase["风轮所需"]=g.reach.SITES[g.reach.need(g.s.reach)][1] if g.s.reach.flow=="" else "已修"
	phase["星辉书页"]=g.study.SITES[g.study.current_site(g)][1]
	var status={"horizon":phase,"life":b.actor(g.s,id).hp,"coins":f.coin,"food":f.rations,
		"growth":b.apprentice.facts(g,id),"actual_partner":"无","medicine":g.s.market.medicine,
		"stock":g.s.camp_stock,"society":g.society.summary(g,id)}
	var opts={"career_venture":"以跑完两趟为目标，优先探路和参加委托",
		"career_trade":"以交付两单为目标，优先争取承运和跑商，接单后还要取货送达"}
	if capacity(g,id)>0:
		opts.career_research="优先拜师、读法书和研究进阶术式"
	return {"name":d[0],"revision":f.agenda,"traits":d[1]+"，"+d[3],"goal":d[2],
		"options":opts,"memories":f.mem.slice(-3).map(g.council.event_line),"status":status}

func suggest(g,id):
	return g.society.life.weigh(g,id)[0]

func decide(g,id,key,source,why="",intent=""):
	var c=g.s.careers[id]
	var finished=progress(g,id)>=target(g,id)
	var changed=key!=c.focus
	c.serial+=1
	c.due=g.s.clock+165.0+float(mini(30,g.s.folk[id].trips*2))
	if key=="":
		# Declining a review only postpones the question.
		return "我先不改志向，仍以"+NAMES[c.focus]+"为主。"
	if source=="云端": c.due=maxf(c.due,g.s.clock+240)
	g.Social.review(g,id,key,source,intent if intent else why)
	g.society.life.record(g,id,key,source,why)
	c.bid_at=0.0
	if changed or finished:
		c.baseline=total(g,id,key)
		c.focus=key
		c.since=g.s.clock
	if source!="本地" or changed or finished: c.source=source
	var text="这阵子我想专心"+NAMES[key]+"，"+GOALS[key]+" %d/%d。"%[progress(g,id),target(g,id)]
	if changed or finished or source!="本地":
		var result=("上一阶段已达成。" if finished else "")+text+why
		g.guild.remember(g,id,"career",result,"",0,source)
	return text

func seek_trade(g,id):
	var s=g.s
	if s.clock>=28.0 and g.society.bid(g,id):
		return "已接第%d单，先去取货。"%g.society.assignment(g,id).id
	# The initial player priority window can outlast the traveller's rest.
	# Make one local attempt at opening time, with no claim on the goods.
	var at=maxf(28.0,s.society.next[id])
	if s.clock>=at or at>minf(36.0,s.clock+25.0) or not orders(g): return ""
	s.careers[id].bid_at=at
	next_bid=minf(next_bid,at)
	s.folk[id].at=maxf(s.folk[id].at,at)
	return "我等运单开放再争取。"

func tick(g):
	if not g.s.has("careers"): return
	if g.s.clock>=next_bid:
		next_bid=INF
		for id in g.guild.IDS:
			var c=g.s.careers[id]
			if c.bid_at<=0: continue
			if g.s.clock<c.bid_at:
				next_bid=minf(next_bid,c.bid_at)
				continue
			c.bid_at=0.0
			if idle(g,id): g.society.bid(g,id)
			g.world_dirty=true
	if g.s.clock<next_scan: return
	next_scan=g.s.clock+1.0
	if reviewing!="" and g.s.clock>=expires: reviewing=""
	# A busy or disconnected channel never suspends the local simulation.
	for id in g.guild.IDS:
		if id==reviewing or id in g.guild.pending or g.s.clock<deadline(g,id)+LOCAL_GRACE: continue
		var life=g.s.annals.people[id]
		if life.source=="云端" and g.s.clock-life.last<240 and not g.s.folk[id].lost: continue
		if not idle(g,id): continue
		var plan=g.society.life.weigh(g,id)
		decide(g,id,plan[0],"本地",plan[1])
		g.world_dirty=true

func choose(g,id,options,prior):
	# Keep urgent provisioning, recovery, original story leads and a promised
	# partner ahead of longer-term opportunities. Never invent a route.
	var s=g.s
	var f=s.folk[id]
	if not s.has("careers") or f.retry_route or f.lost or prior in ["sleep","remedy","supplies"]: return prior
	var c=s.careers[id]
	if c.serial==0: return prior
	if prior in g.guild.apprentice.ACTIONS:
		if (c.source=="本地" and (prior.begins_with("equip_") or f.rounds.get("east_trip",-1)==f.trips)) or (c.focus=="research" and prior.get_slice("_",0) in ["study","research"]): return prior
	if prior in ["seed","bridge"] and prior not in f.known: return prior
	if f.trips==0 and s.clock<110.0 and c.source=="本地": return prior
	if prior=="forage" and id in ["shi","mi"] and s.market.herbs<2: return prior
	match focus(g,id):
		"research":
			if f.rounds.get("study_trip",-1)!=f.trips:
				var book="book_"+g.study.current_site(g)
				if book in options: return book
				for key in options:
					if key.get_slice("_",0) in ["book","study","research"]: return key
		"trade":
			for key in ["supply","east_forge","east_inn","east_reed","east_wax"]:
				if key in options: return key
			for key in options:
				if key in g.guild.roam.MISSIONS: return key
		"venture":
			if f.rounds.get("east_trip",-1)!=f.trips:
				var clue=g.society.life.priority_route(g,id)
				if clue in options and clue not in f.known: return clue
				for key in options:
					if key in g.guild.roam.MISSIONS and key not in f.known: return key
	return prior
