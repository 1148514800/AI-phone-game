extends RefCounted
# Guild funds, long-lived companies and physical couriers. Every actor has
# one body. An organisation is a membership, never a second copy of a party.
const NPC=preload("res://registry.gd").IDS
const WHO=preload("res://registry.gd").OWNERS
const BANNER=preload("res://registry.gd").BANNER
const AIM={"venture":"护路清障","trade":"通商备粮","research":"传书研习"}
var life=preload("res://life41.gd").new()
var elapsed={}
var next_scan=0.0
var who_to_order={}

func setup(g):
	var s=g.s
	if not s.has("society"):
		var q={"groups":[],"log":[],"pin":0,"serial":0,"created":s.clock,"review":s.clock+48.0,"dues":s.clock+155,
			"trips":{},"earned":{},"next":{},"solo":{},"joined":{},"reserve":400,"grants":0,"returns":0,
			"inn":{"food":6,"cash":12,"baked":0,"served":0,"bought":0,"sales":0,"next":s.clock+36.0},"dividend":0,"contracts":[],"base":0,"max_active":0,"simultaneous":0}
		for id in WHO:
			q.trips[id]=0
			q.earned[id]=0
			q.joined[id]=0.0
			q.next[id]=s.clock+35.0
			q.solo[id]=-1
		s.society=q
		q.base=wealth(g)
	for id in WHO:
		if not s.society.trips.has(id):
			for k in ["trips","earned","joined","next","solo"]:
				s.society[k][id]={"trips":0,"earned":0,"joined":0.0,"next":s.clock+35.0,"solo":-1}[k]
	life.setup(g)
	refresh(g)

func refresh(g):
	who_to_order.clear()
	for o in g.s.get("econ",{}).get("orders",[]):
		for id in o.crew: who_to_order[id]=o.id

func assignment(g,id):
	if not g.s.has("econ"): return {}
	for o in g.s.econ.orders:
		if id in o.crew: return o
	return {}

func busy(_g,id):
	return id in who_to_order

func org(g,id):
	for c in g.s.get("society",{}).get("groups",[]):
		if id in c.members: return c
	return {}

func group(g,number):
	for c in g.s.society.groups:
		if c.id==number: return c
	return {}

func purse(g,id):
	return g.s.reach if id=="player" else g.s.folk[id].study

func wealth(g):
	var q=g.s.society
	var money=g.supply.totals(g)
	var cash=q.reserve+q.inn.cash+money.shops+money.residents+money.escrow
	for c in q.groups: cash+=c.fund
	for id in WHO: cash+=purse(g,id).credit
	return cash

func entry(g,text):
	var q=g.s.society
	q.log.push_front({"at":g.s.clock,"text":text.left(86)})
	if q.log.size()>64: q.log.pop_back()
	g.save_next=true

# Finite municipal grants. Part of the endowment is protected for the
# one-time main journey. Turnover of pre-existing coin follows its own ledger.
func draw(g,amount,story=false,settling=false):
	var q=g.s.society
	var locked=0 if settling else g.s.saga.event.get("purse",0)
	if amount<=0 or q.reserve<locked+amount+(0 if story or settling else 40): return false
	q.reserve-=amount
	q.grants+=amount
	return true

func summary(g,id):
	if not g.s.has("society"): return ""
	var c=org(g,id)
	var job=assignment(g,id)
	var q=g.s.society
	var label="独立旅人" if not c else c.name+" · "+c.goal+" · 团资%d"%c.fund
	if job: label+=" · "+shipment(g,job)
	return label+" · 已交%d单，运费所得%d灯铢"%[q.trips.get(id,0),q.earned.get(id,0)]

func shipment(g,o):
	return (("取" if o.stage=="pickup" else "送")+g.supply.GOODS[o.good]+" · "+
		g.supply.NAMES[o.src if o.stage=="pickup" else o.dst])

func create(g,id):
	var q=g.s.society
	q.serial+=1
	var focus="trade" if id=="player" else g.council.vocation.focus(g,id)
	var c={"id":q.serial,"name":BANNER[id],"members":[id],"goal":AIM.get(focus,AIM.trade),
		"done":0,"level":1,"fund":0,"paid":0,"formed":g.s.clock,"last":g.s.clock}
	if q.groups.any(func(x):return x.name==c.name): c.name+=str(c.id)
	q.groups.append(c)
	q.joined[id]=g.s.clock
	var founding=g.Social.start(g,"org/"+str(c.id),"行会",[id],g.guild.tag(id)+"成立"+c.name)
	g.Social.add(g,founding,"宗旨 · "+c.goal,"resolved",id)
	entry(g,g.guild.tag(id)+"成立"+c.name+"，目标 · "+c.goal)
	return c

func welcome(g,c,id):
	if not c or c.members.size()>=4 or id not in WHO or org(g,id): return false
	var leader=c.members[0]
	if leader!="player" and (g.council.blocked(g,leader) or g.s.folk[leader].trust.get(id,0)<0): return false
	if id=="player": return true
	if g.council.blocked(g,id) or g.s.folk[id].trust.get(leader,0)<0: return false
	var f=g.s.folk[id]
	return f.trust.get(leader,0)>0 or c.level>1 or id!="wu" or c.goal==AIM.venture or f.trips>0

func enroll(g,c,id):
	var leader=c.members[0]
	c.members.append(id)
	g.s.society.joined[id]=g.s.clock
	entry(g,g.guild.tag(id)+"加入"+c.name+" · "+c.goal)
	if id!="player": g.guild.remember(g,id,"charter","接受邀请加入"+c.name,leader)
	if leader!="player": g.guild.remember(g,leader,"charter",g.guild.tag(id)+"加入"+c.name,id)

func exit_org(g,c,id,reason=""):
	var q=g.s.society
	c.members.erase(id)
	q.joined[id]=g.s.clock+65.0
	entry(g,g.guild.tag(id)+"离开"+c.name+(" · "+reason if reason else ""))
	if id!="player":
		q.life.departures+=1
		q.life.people[id].apart=0.0
		q.life.people[id].previous=c.id
		g.guild.remember(g,id,"leave","离开"+c.name+" · "+reason)
	if not c.members:
		purse(g,id).credit+=c.fund
		q.groups.erase(c)
	elif c.members.size()==1:
		c.last=g.s.clock

func award(g,c):
	c.done+=1
	c.last=g.s.clock
	var level=mini(5,1+floori(c.done/2.0))
	if c.level!=level:
		c.level=level
		entry(g,c.name+"升到 %d 级 · 货队步速提升"%level)
	if c.done%3!=0: return
	var share=floori(float(c.fund)/c.members.size())
	if share<=0: return
	for id in c.members:
		purse(g,id).credit+=share
		c.fund-=share
		c.paid+=share
		g.s.society.dividend+=share
	entry(g,c.name+"第%d单 · 团员每人分红%d灯铢"%[c.done,share])

func on_party(g,ids):
	# Long-term membership is offered only after actual work together.
	var credited=[]
	var solo=[]
	for id in ids:
		var c=org(g,id)
		if c:
			if not c.id in credited:
				award(g,c)
				credited.append(c.id)
		elif id!="player" and g.s.clock>=g.s.society.joined[id]: solo.append(id)
	for id in solo.duplicate():
		var chosen={}
		var top=5
		for peer in ids:
			var c=org(g,peer)
			if peer=="player" or not c or c.members[0]=="player" or c.members.size()>=3 or not welcome(g,c,id): continue
			if c.id==g.s.society.life.people[id].previous and c.goal!=AIM[g.s.careers[id].focus]: continue
			var score=life.affinity(g,id,peer)+int(c.goal==AIM[g.s.careers[id].focus])*2
			if score>top:
				top=score
				chosen=c
		if chosen:
			enroll(g,chosen,id)
			solo.erase(id)
	if solo.size()>=2: life.found_pair(g,solo)

func accept(g,id):
	if id not in NPC: return false
	var f=g.s.folk[id]
	if f.trust.get("player",0)<0 or f.lost or g.guild.actor(g.s,id).hp<45: return false
	var c=org(g,id)
	if c and "player" not in c.members and c.level>=2 and f.trust.get("player",0)<1: return false
	var t=g.s.saga.team
	if t and t.ids.any(func(peer):return f.trust.get(peer,0)<-1): return false
	return not busy(g,"player")

func prepared(g):
	var s=g.s
	var t=s.saga.team
	if not t or s.food<1 or s.p.hp<=0 or not g.in_reach(g.guild.LOC.report,8): return false
	for id in t.ids:
		var a=g.guild.actor(s,id)
		if a.hp<35 or s.folk[id].rations<1 or not g.in_reach(a.pos,8): return false
	return true

func eligible(g,id):
	var s=g.s
	if id in g.People.R.ISLAND and s.clock<s.folk[id].at and s.folk[id].trips==0: return false
	if id not in NPC or g.tales.held(g,id) or not g.tales.at_rest(g,id): return false
	if s.clock<s.society.next[id] or id=="xia" and s.sample and not s.paid: return false
	if s.society.solo[id]==s.folk[id].trips and s.clock<s.society.next[id]+96: return false
	return true

func helper(g,id):
	var c=org(g,id)
	var best=-1
	var peer=""
	for x in NPC:
		if id==x or not eligible(g,x): continue
		if not c or x not in c.members: continue
		if g.s.folk[x].trust.get(id,0)<0: continue
		var dist=g.guild.actor(g.s,x).pos.distance_to(g.guild.actor(g.s,id).pos)
		if dist>12: continue
		var history=g.Social.reliability(g,id,x)
		if history<=-3: continue
		var score=12-dist+g.s.folk[id].trust.get(x,0)+history
		if score>best:
			best=score
			peer=x
	return peer

func preferred(g,id):
	var s=g.s
	var pick={}
	var top=-10000
	var unit=g.guild.actor(s,id)
	for o in s.econ.orders:
		if o.stage!="open": continue
		var n=o.fee*3-unit.pos.distance_to(g.supply.SITES[o.src])*.18+clampf((s.clock-o.since)*0.12,0,40)
		if g.council.vocation.focus(g,id)=="research" and o.good=="book": n+=14
		if o.good==life.SPECIAL[id]: n+=5
		if s.econ.shops[o.dst].stock[o.good]==0: n+=4
		if org(g,id).get("goal","")=="传书研习" and o.good in ["type","book"]: n+=6
		if id=="tao" and o.good=="meal": n+=8
		if n>top:
			top=n
			pick=o
	return pick

func bid(g,id):
	if not eligible(g,id): return false
	var s=g.s
	var pick=preferred(g,id)
	if not pick: return false
	var group_ids=[id]
	var second=helper(g,id)
	# Pair up for large loads, long waits or shortages. On routine small
	# runs a second, solvent member need not abandon their own pursuits.
	if second!="" and pick.fee>=3:
		var urgent=s.econ.shops[pick.dst].stock[pick.good]==0 or s.clock-pick.since>60
		if urgent or pick.qty>=3 or s.folk[second].study.credit<4 or g.council.vocation.focus(g,second)=="trade":
			group_ids.append(second)
	if not g.supply.claim(g,pick.id,group_ids): return false
	var thread=g.Social.start(g,"ship/"+str(pick.id),"运单",group_ids,shipment(g,pick)+" · 运费%d"%pick.fee)
	g.Social.add(g,thread,"、".join(group_ids.map(g.guild.tag))+"接单前往"+g.supply.NAMES[pick.dst],"pledged",id)
	refresh(g)
	var names=[]
	for who in group_ids:
		var f=s.folk[who]
		f.agenda+=1
		f.revision+=1
		f.stance=""
		names.append(g.guild.tag(who))
		g.guild.remember(g,who,"ship","接下运单%d · "%pick.id+shipment(g,pick))
	entry(g,"、".join(names)+"接下运单%d · "%pick.id+g.supply.GOODS[pick.good]+"往"+g.supply.NAMES[pick.dst])
	g.guild.refresh(g)
	return true

func pay(g,o):
	var s=g.s
	var q=s.society
	var c=org(g,o.crew[0])
	var left=o.fee
	var cut=0
	if c and left>o.crew.size():
		cut=1
		c.fund+=1
		left-=1
	var rewards={}
	# Rotate the odd coin between members so small orders remain fair.
	var payer=q.trips[o.crew[0]]
	for i in left:
		var who=o.crew[(i+payer)%o.crew.size()]
		rewards[who]=rewards.get(who,0)+1
	for id in o.crew:
		var value=rewards.get(id,0)
		purse(g,id).credit+=value
		q.trips[id]+=1
		q.earned[id]+=value
		if id=="player": continue
		var f=s.folk[id]
		f.xp+=1
		if o.crew.size()==2:
			var other=o.crew[1-o.crew.find(id)]
			g.tales.link(g,id,other).shared+=1
			g.guild.remember(g,id,"convoy","与"+g.guild.tag(other)+"合运"+g.supply.GOODS[o.good],other,1)
		g.guild.remember(g,id,"shipping","送达"+g.supply.NAMES[o.dst]+"，实收%d灯铢"%value)
	var amounts=[]
	for who in o.crew: amounts.append(g.guild.tag(who)+str(rewards.get(who,0)))
	if cut: amounts.append(c.name+str(cut))
	g.Social.add(g,g.Social.page(g,"ship/"+str(o.id)),"灯铢分配 · "+"、".join(amounts))
	if c: award(g,c)
	life.unpack(g,o)
	var receipt={"id":o.id,"at":s.clock,"crew":o.crew.duplicate(),"src":o.src,"dst":o.dst,"qty":o.qty,"good":o.good,
		"price":o.price,"fee":o.fee,"cut":cut,"payout":rewards,"group":c.get("name","")}
	q.contracts.push_front(receipt)
	if q.contracts.size()>48: q.contracts.pop_back()
	var names=[]
	for id in o.crew: names.append(g.guild.tag(id)+"得%d"%rewards.get(id,0))
	entry(g,"运单%d已付 · "%o.id+"、".join(names)+(" · "+c.name+"留1" if cut else ""))

func pin(g,oid):
	g.s.navigation="freight"
	g.s.society.pin=oid

func unpin(g,oid):
	if g.s.society.pin!=oid: return
	g.s.society.pin=0
	if g.s.navigation=="freight": g.s.navigation="auto"

func destination(g,o):
	return g.supply.SITES[o.dst if o.stage=="carry" else o.src]

func goal(g):
	var o=g.supply.order(g,g.s.society.pin)
	if not o: return g.story_target()
	if o.crew and "player" not in o.crew:
		return ["货队 · "+g.guild.tag(o.crew[0]),g.guild.actor(g.s,o.crew[0]).pos]
	var name_=g.supply.NAMES[o.dst if o.stage=="carry" else o.src]
	var verb="交" if o.stage=="carry" else "取" if o.crew else "接单"
	return [name_+" · "+verb+g.supply.GOODS[o.good],destination(g,o)]

func nearby(g,list):
	var o=assignment(g,"player")
	if o and g.in_reach(destination(g,o),2.4):
		list.append(["freight",("交付" if o.stage=="carry" else "装运")+g.supply.GOODS[o.good],destination(g,o)])

func deny(g,why):
	g.notice.emit(why,"alert")
	return false

func command(g,op):
	var s=g.s
	if s.p.hp<=0: return false
	var order=assignment(g,"player")
	var c=org(g,"player")
	var before=s.duplicate(true)
	var q=s.society
	var msg=""
	if op.begins_with("take_") or op.begins_with("pin_") or op.begins_with("watch_"):
		var oid=int(op.get_slice("_",1))
		var o=g.supply.order(g,oid)
		if not o: return false
		if op.begins_with("watch_"):
			if not o.crew or "player" in o.crew or g.enemy(s.p.pos,8)!=null: return false
			g.guild.watch=o.crew[0]
			return true
		if op.begins_with("take_"):
			if order or g.tales.member(g,"player") or o.stage!="open": return false
			if not g.supply.claim(g,oid,["player"]): return false
			msg="承运 · 到"+g.supply.NAMES[o.src]+"装货"
		else: msg="已追踪运单 "+str(oid)
		pin(g,oid)
	elif op=="handoff" or op=="cancel":
		if not order: return false
		var oid=order.id
		if op=="cancel":
			if order.stage=="carry" and not g.in_reach(g.supply.SITES[order.src],2.4): return deny(g,"把货物送回发货处才能撤单")
			if not g.supply.cancel(g,oid): return false
			unpin(g,oid)
			msg="已撤单，钱货归还原主"
		elif order.stage=="pickup":
			if not g.supply.pickup(g,oid): return deny(g,"请到"+g.supply.NAMES[order.src]+"装货")
			pin(g,oid)
			msg="货已装好 · 送到"+g.supply.NAMES[order.dst]
		else:
			var prev=s.reach.credit
			if not g.supply.deliver(g,oid): return deny(g,"请到"+g.supply.NAMES[order.dst]+"交货")
			unpin(g,oid)
			msg="交货完成 · 实收 %d 灯铢"%(s.reach.credit-prev)
			g.record("freight"+str(oid),msg)
	elif order and op!="invest": return deny(g,"请先完成手里的运单")
	elif op=="found" and not c:
		c=create(g,"player")
		msg="成立"+c.name
	elif op.begins_with("join_") and not c:
		var target=group(g,int(op.get_slice("_",1)))
		if not welcome(g,target,"player"): return deny(g,"团已满或团长暂不接受邀请")
		enroll(g,target,"player")
		msg="加入"+target.name
	elif op.begins_with("invite_") and c and c.members[0]=="player":
		var id=op.trim_prefix("invite_")
		if not welcome(g,c,id) or id not in NPC or g.tales.held(g,id): return deny(g,"对方暂不入团")
		if not g.in_reach(g.guild.actor(s,id).pos,9) or g.guild.actor(s,id).hp<=0: return deny(g,"走近对方再邀请")
		enroll(g,c,id)
		msg=g.guild.tag(id)+"加入"+c.name
	elif op=="leave" and c:
		exit_org(g,c,"player")
		msg="已离开"+c.name
	elif op=="invest" and c and s.reach.credit>=1:
		s.reach.credit-=1
		c.fund+=1
		entry(g,"旅人向"+c.name+"缴纳 1 灯铢")
		msg="团资增加 1 灯铢"
	else: return false
	var ok=g.commit(before,"",msg)
	refresh(g)
	g.guild.refresh(g)
	return ok

func _join_at_inn(g):
	var s=g.s
	var q=s.society
	for c in q.groups.duplicate():
		life.review(g,c)
		for id in c.members.duplicate():
			if id=="player" or g.tales.held(g,id) or s.clock<q.joined[id]+120 or not g.tales.at_rest(g,id): continue
			var f=s.folk[id]
			var reason=life.parting(g,c,id)
			if reason:
				exit_org(g,c,id,reason)
				continue
			if f.study.credit>=6 and c.fund<c.members.size() and c.done>0:
				f.study.credit-=1
				c.fund+=1
				entry(g,g.guild.tag(id)+"缴 1 灯铢入"+c.name)
	# Resting visitors compare *all* accessible charters before joining.
	var free_ids=NPC.filter(func(id):return not org(g,id) and q.joined[id]<=s.clock and not g.tales.held(g,id) and g.tales.at_rest(g,id))
	for id in free_ids.duplicate():
		var best=4
		var chosen={}
		for c in q.groups:
			var lead=c.members[0]
			if lead=="player" or c.members.size()>=3 or not welcome(g,c,id): continue
			if not g.tales.at_rest(g,lead) or g.tales.held(g,lead): continue
			var a=g.guild.actor(s,id)
			var b=g.guild.actor(s,lead)
			if a.pos.distance_to(b.pos)>6 or not g.clear(a.pos,b.pos): continue
			var same=c.goal==AIM[s.careers[id].focus]
			if c.id==q.life.people[id].previous and not same: continue
			var score=life.affinity(g,id,lead)+int(same)*2
			if score<=best: continue
			chosen=c
			best=score
		if chosen:
			enroll(g,chosen,id)
			free_ids.erase(id)
	if free_ids.size()>=2: life.found_pair(g,free_ids)

func _upkeep(g):
	var s=g.s
	var q=s.society
	var total=0
	for id in NPC:
		var d=s.folk[id].study
		# A turn of provisions and board based on the actual surplus.
		# Keep the first ten. Wealthy couriers spend one extra coin on
		# local upkeep per thirty surplus, capped at ten per season.
		var surplus=maxi(0,d.credit-10)
		var n=mini(surplus,5+mini(5,floori(surplus/30.0)))
		if n<=0: continue
		d.credit-=n
		var civic=mini(n,maxi(0,400-q.reserve))
		if civic<n and not g.supply.dues(g,n-civic): civic=n
		q.reserve+=civic
		q.returns+=civic
		total+=n
	if total: entry(g,"富余旅资支付养路与日用 · 共%d灯铢"%total)

func _dispatch(g):
	var s=g.s
	if not s.econ.orders.any(func(o):return o.stage=="open"): return
	var ready=[]
	for id in NPC:
		if not eligible(g,id): continue
		var c=org(g,id)
		var f=s.folk[id]
		var priority=5 if g.council.vocation.focus(g,id)=="trade" else 0
		if c and c.goal==AIM.trade: priority+=2
		if f.study.credit<3: priority+=2
		var offer=preferred(g,id)
		if offer.good=="book" and s.careers[id].focus=="research": priority+=6
		if offer.good==life.SPECIAL[id]: priority+=2
		priority+=minf(4,(s.clock-s.society.next[id])/45.0)
		ready.append([id,priority,offer.id])
	if not ready: return
	ready.sort_custom(func(a,b):return a[1]>b[1])
	var winner=ready[0][0]
	if not bid(g,winner): return
	var order=assignment(g,winner)
	for row in ready.slice(1):
		if row[2]!=order.id or row[0] in order.crew: continue
		if org(g,winner) and row[0] in org(g,winner).members: continue
		life.contest(g,order,winner,row[0])
		break

func _settle(g,o,success):
	var s=g.s
	var q=s.society
	var roster=o.crew.duplicate()
	if success:
		if not g.supply.deliver(g,o.id): return
	else:
		if not g.supply.cancel(g,o.id): return
		entry(g,"运单%d 未能交货，已退还托管物"%o.id)
	g.Social.outcome(g,g.Social.page(g,"ship/"+str(o.id)),"kept" if success else "failed","交付"+g.supply.GOODS[o.good]+" · 运费%d灯铢"%o.fee if success else "运单撤销，退还托管物")
	unpin(g,o.id)
	elapsed.erase(o.id)
	for id in roster:
		var f=s.folk[id]
		f.agenda+=1
		f.revision+=1
		f.mission="sleep"
		f.jobs=["sleep"]
		f.work=0.0
		f.stuck=0.0
		var interval=38 if success else 72
		# After a paid delivery, solvent non-traders get a chance to pursue
		# their own work. Keep hard-up carriers and trade specialists eligible.
		if success and f.study.credit>=4 and g.council.vocation.focus(g,id)!="trade":
			interval+=28
		q.next[id]=s.clock+interval
		q.solo[id]=f.trips
	refresh(g)
	g.guild.refresh(g)
	g.save_next=true

func _travel(g,o,dt):
	var s=g.s
	var remote=true
	for id in o.crew:
		if not g.guild.distant(g,id): remote=false
		if g.guild.actor(s,id).hp<=0 or s.clock>o.since+175:
			_settle(g,o,false)
			return
	var span=dt+elapsed.get(o.id,0.0)
	if remote and span<0.20:
		elapsed[o.id]=span
		return
	elapsed.erase(o.id)
	var target=destination(g,o)
	var all_here=true
	var c=org(g,o.crew[0])
	for id in o.crew:
		var a=g.guild.actor(s,id)
		var f=s.folk[id]
		if a.hp<=44 and f.rations>0 and g.party.can_eat(g,a):
			f.rations-=1
			a.hp=mini(g.party.max_hp(id),a.hp+36)
			g.party.meal(g,a)
		if g.guild.battle(g,id,span):
			all_here=false
			continue
		if a.pos.distance_to(target)>1.5 or not g.clear(a.pos,target):
			g.band._go(g,a,target,3.6+0.14*c.get("level",0),span)
			all_here=false
	if not all_here: return
	if o.stage=="pickup":
		if g.supply.pickup(g,o.id):
			entry(g,g.guild.tag(o.crew[0])+"装上"+g.supply.GOODS[o.good]+"×"+str(o.qty)+" · 发往"+g.supply.NAMES[o.dst])
	else: _settle(g,o,true)

func tick(g,dt):
	var s=g.s
	var q=s.society
	if s.clock>=q.inn.next:
		var kitchen=q.inn
		kitchen.next=s.clock+36
		var n=mini(8-kitchen.food,1+int(kitchen.bought>0 and kitchen.baked<kitchen.bought*2))
		kitchen.food+=n
		kitchen.baked+=n
		if n: g.save_next=true
	if s.clock>=q.review:
		q.review=s.clock+15
		_join_at_inn(g)
	if s.clock>=q.dues:
		q.dues=s.clock+155
		_upkeep(g)
	if s.clock>=next_scan:
		next_scan=s.clock+2
		g.supply.intake(g)
		g.supply.provision(g)
		if not g.supply.furnace(g): g.supply.station(g)
		_dispatch(g)
	var active=0
	for o in s.econ.orders.duplicate():
		if o.stage=="open": continue
		active+=1
		if "player" not in o.crew: _travel(g,o,dt)
	q.max_active=maxi(q.max_active,active)
	if active and s.saga.team: q.simultaneous=maxi(q.simultaneous,active+1)

static func valid(s):
	if not s.has("society"): return not s.has("econ") and not s.has("careers") and s.get("navigation")!="freight"
	var q=s.society
	if not s.has("study") or not s.has("reach") or not s.get("folk") is Dictionary: return false
	for id in s.folk:
		if not s.folk.get(id) is Dictionary or not s.folk[id].get("study") is Dictionary: return false
	if not q is Dictionary or not s.get("econ") is Dictionary or not s.get("saga") is Dictionary: return false
	for key in ["base","pin","serial","reserve","grants","returns","dividend","simultaneous","max_active"]:
		if not q.get(key) is int or q[key]<0: return false
	if q.reserve!=400-q.grants+q.returns or q.reserve<s.saga.event.get("purse",0): return false
	for key in ["created","dues","review"]:
		if not stamp(q.get(key)): return false
	for key in ["trips","earned","next","solo","joined"]:
		if not q.get(key) is Dictionary: return false
		for id in s.folk.keys()+["player"]:
			if key in ["next","joined"]:
				if not stamp(q[key].get(id)): return false
			elif not q[key].get(id) is int or q[key][id]<(-1 if key=="solo" else 0): return false
	if not q.get("groups") is Array or not q.get("log") is Array or q.log.size()>64 or not q.get("contracts") is Array or q.contracts.size()>48: return false
	for row in q.log:
		if not row is Dictionary or not row.get("text") is String or not stamp(row.get("at")): return false
	var ids=[]
	var roster=[]
	for c in q.groups:
		if not c is Dictionary or not c.get("name") is String or not c.get("members") is Array or not c.members or c.members.size()>4: return false
		for key in ["id","fund","done","paid","level"]:
			if not c.get(key) is int or c[key]<0: return false
		if c.id<1 or c.id in ids or c.id>q.serial or not stamp(c.get("formed")) or not stamp(c.get("last")): return false
		if c.get("goal") not in AIM.values() or c.level!=mini(5,1+floori(c.done/2.0)): return false
		ids.append(c.id)
		for who in c.members:
			if who not in s.folk.keys()+["player"] or who in roster: return false
			roster.append(who)
	var kitchen=q.get("inn")
	if not kitchen is Dictionary or not stamp(kitchen.get("next")): return false
	for key in ["food","cash","served","sales","bought","baked"]:
		if not kitchen.get(key) is int or kitchen[key]<0: return false
	if kitchen.food>8 or kitchen.food!=6+kitchen.baked-kitchen.served or kitchen.cash!=12+kitchen.sales-2*kitchen.bought: return false
	var ledger=preload("res://supply.gd").account(s.econ)
	var bank=ledger.shops+ledger.escrow+ledger.residents+q.reserve+kitchen.cash
	var earned=0
	var shipped=0
	for id in s.folk.keys()+["player"]:
		var wallet=s.reach if id=="player" else s.folk[id].study
		bank+=wallet.credit
		earned+=q.earned[id]
	for c in q.groups: bank+=c.fund
	for count in s.econ.sent.values(): shipped+=int(count/2.0)
	if bank!=q.base or earned>ledger.earned or q.contracts.size()!=mini(48,shipped): return false
	var seen=[]
	var counts={}
	var earnings={}
	for row in q.contracts:
		if not row is Dictionary or not row.get("id") is int or row.id in seen or not row.get("payout") is Dictionary: return false
		if not row.get("crew") is Array or not row.get("fee") is int or row.get("cut") not in [0,1] or not stamp(row.get("at")): return false
		var way=preload("res://supply.gd").ROUTES.get(row.get("good"))
		if way==null or not row.get("group") is String or not row.get("price") is int or row.get("qty")!=2: return false
		if row.id<=0 or row.id>s.econ.seq or not preload("res://supply.gd")._crew_ok(row.crew): return false
		if row.fee!=way.fee or row.get("src")!=way.src or row.get("dst")!=way.dst or row.price%2 or row.price<maxi(2,2*(way.unit-1)) or row.price>2*(way.unit+1): return false
		if row.payout.size()!=row.crew.size() or row.cut!=int(row.group!=""): return false
		var total=row.cut
		for id in row.payout:
			if not id in row.crew or id not in WHO or not row.payout[id] is int or row.payout[id]<1: return false
			total+=row.payout[id]
			counts[id]=counts.get(id,0)+1
			earnings[id]=earnings.get(id,0)+row.payout[id]
		if total!=row.fee: return false
		seen.append(row.id)
	for who in s.folk.keys()+["player"]:
		if q.trips[who]<counts.get(who,0) or q.earned[who]<earnings.get(who,0): return false
		if q.trips[who]>shipped or q.earned[who]>4*q.trips[who]: return false
		if shipped<=48 and (q.trips[who]!=counts.get(who,0) or q.earned[who]!=earnings.get(who,0)): return false
	if s.get("navigation")=="freight" and not q.pin: return false
	if q.pin and not s.econ.orders.any(func(o):return o.id==q.pin): return false
	var team=s.saga.team
	var d=s.saga.dialog
	for o in s.econ.orders:
		if o.id in seen: return false
		for id in o.crew:
			if id=="player":
				if team.get("player",false): return false
				continue
			if id in team.get("ids",[]) or id in [d.get("a"),d.get("b")]: return false
			if not s.get("market") is Dictionary or not s.get("folk") is Dictionary or s.market.get("team")==id or id=="xia" and s.joined: return false
			var f=s.folk.get(id)
			if not f is Dictionary or f.get("jobs")!=[] or f.get("mate")!="": return false
	return preload("res://life41.gd").valid(s)

static func stamp(n):
	return typeof(n) in [TYPE_FLOAT,TYPE_INT] and is_finite(n) and n>=0
