extends SceneTree
# Offline tests. Proposals labelled 模拟 exercise the same state checks and
# transactions as a model response, without contacting a provider.
const Game=preload("res://expedition.gd")
const Board=preload("res://guild_ui.gd")
var passed=0
var failed=0

func check(ok,message):
	if ok: passed+=1
	else: failed+=1
	print("PASS " if ok else "FAIL ",message)

func fresh(number):
	var g=Game.new("user://roam30-"+Crypto.new().generate_random_bytes(10).hex_encode())
	# Hold the island's separate work shifts fixed for this legacy calendar.
	for who in g.People.R.ISLAND: g.s.folk[who].at=600.0
	g.s.reach.seed=number
	return g

func has(f,key):
	return f.mem.any(func(e):return e.key==key)

func proposals():
	var g=fresh(71)
	var s=g.s
	var b=g.guild
	s.clock=29.0
	for id in g.People.R.LEGACY:
		var c=g.plan_context(id)
		var east=c.options.keys().filter(func(k):return k in b.roam.MISSIONS)
		check(east.size()==2 and c.options.size()<=10 and c.options.keys().any(func(k):return k in b.ROUTES and k not in b.roam.MISSIONS),"Local and personal eastern alternatives for "+id)
		check(c.options.has("invite_"+east.front()) and c.options[east.front()].contains(b.roam.PROFILES[id][east.front()]),"Shared variant and motive for "+id)
	var seen={}
	for number in range(1,24):
		s.reach.seed=number
		for id in g.People.R.LEGACY:
			for key in b.options(g,id):
				if key in b.roam.MISSIONS: seen[key]=true
	check(seen.size()==b.roam.MISSIONS.size(),"All eight goals can surface across seeds")
	s.reach.task="pump"
	s.market.commission="herb"
	var c=g.plan_context("shi")
	check(c.status.traveller.task.contains("风轮泵") and c.status.traveller.task.contains("西桥"),"Both commissions in the same proposal")
	check(not g.accept_plan("shi","east_vault","乱跑","模拟"),"Reject goal outside this person's options")
	var key=c.options.keys().filter(func(k):return k in b.roam.MISSIONS).front()
	b.actor(s,"shi").hp=30
	check(not g.accept_plan("shi",key,"我出发了","模拟") and s.folk.shi.jobs.is_empty(),"New injury invalidates a delayed proposal")

func autonomous():
	var g=fresh(71)
	# Verify the original individual visits in their own work window.
	for who in g.guild.IDS:
		g.s.society.next[who]=561.0
		g.s.careers[who].due=561.0
	var s=g.s
	var b=g.guild
	var before={}
	var done={}
	var places={}
	var fights=0
	var legal=true
	var samples=0
	var moves=0
	var active_tactics=0
	for id in g.People.R.LEGACY: before[id]=b.actor(s,id).pos
	for i in 25*560:
		g.tick(0.04,Vector2.ZERO,false)
		for id in g.People.R.LEGACY:
			var a=b.actor(s,id)
			var f=s.folk[id]
			var dist=a.pos.distance_to(before[id])
			if dist>1.10 or not g.map.open(a.pos) or (dist>0 and not g.clear(before[id],a.pos)): legal=false
			before[id]=a.pos
			if a.pos.x>=80 and f.jobs:
				places[g.map.area(a.pos)]=true
				if a.walk: moves+=1
				samples+=1
				if g.council.priority(g,id)>0: active_tactics+=1
			if f.rounds.has("east_trip") and not done.has(id):
				done[id]=s.clock
				print("RETURN ",id," t=",int(s.clock)," mission=",f.mission," known=",f.known," gear=",f.tool," xp=",f.xp," bonds=",f.trust)
				check(a.pos.distance_to(g.DESK)<=1 and has(f,"east_pier") and has(f,"east_market") and has(f,"east_home"),"Physical stops before return for "+id)
				check(f.trust.get("smith",0)>0 and f.tool==b.roam.TOOLS[id] and b.roam.account(f)!="","Real encounter, gear and personal memory for "+id)
		if done.size()==5 and places.has("沉钟地宫"): break
	for id in g.People.R.LEGACY:
		var f=s.folk[id]
		if not done.has(id): print("PENDING ",id," ",f.jobs," ",f.mem.map(func(e):return e.result))
		fights+=f.mem.filter(func(e):return e.key=="battle" and e.place.x>=80).size()
	check(done.size()==5 and s.p.pos==g.HOME and s.market.team=="" and not s.joined,"All five finish journeys without help")
	check(places.size()==3 and fights>0,"Three regions reached with actual combat")
	check(legal and moves>0 and moves*3<samples,"Remote clock advances in collision-checked bursts")
	check(active_tactics==0,"No extra field requests while travelling at a distance")
	check(s.reach.regions.size()==1 and not "far_vault" in s.done and not "far_glade" in s.done,"Player exploration and treasure flags remain untouched")
	var people=s.folk.duplicate(true)
	check(g.save() and Game.new(g.vault.folder).s.folk==people,"All five inventories, trips, bonds, knowledge and equipment reload")

func restart():
	var g=fresh(71)
	var id="xia"
	g.s.clock=28.1
	var f=g.s.folk[id]
	var options=g.plan_context(id).options
	var key="east_echo" if options.has("east_echo") else "east_vault"
	check(g.accept_plan(id,key,"我去查地宫。","模拟"),"A specific deep expedition accepted at departure")
	check(f.jobs.front()=="supplies" and not key in f.known and not key in f.bag,"No arrival or goods at plan time")
	var loaded=false
	var sampled=false
	var first_leg=false
	for i in 25*220:
		g.tick(.04,Vector2.ZERO,false)
		var s=g.s
		if not first_leg and f.jobs and f.jobs.front()=="east_pier":
			first_leg=true
			check(f.rations>=2 and has(f,"cook"),"Water carried and provisions cooked before departure")
		if not loaded and s.x.pos.x>80 and s.x.pos.y<80:
			var snapshot=f.duplicate(true)
			var pos=s.x.pos
			check(g.save(),"Write a mid-route checkpoint")
			g=Game.new(g.vault.folder)
			f=g.s.folk[id]
			loaded=true
			check(f==snapshot and g.s.x.pos==pos and g.plan_context(id,"chat").status.destination==key,"Reloaded at the same step with matching model context")
		if not sampled and key in f.bag:
			sampled=true
			var goal=g.guild.roam.location(g,key)
			check(g.s.x.pos.distance_to(goal)<1 and key in f.known and not has(f,"east_market"),"Sample obtained only at the landmark")
		if f.rounds.has("east_trip") and not f.jobs: break
	if not sampled: print("DEEP ",f.jobs," ",f.mem.map(func(e):return e.result))
	check(loaded and sampled and not key in f.bag and has(f,"east_market") and f.trips>0 and g.s.x.hp==82,"Trade, walk home, recover")
	g.s.p.pos=g.s.x.pos
	var story=g.guild.roam.FINDS[key]
	var copy=Board.new().copy(g,"folk_xia")
	check(copy[1].any(func(line):return story in line) and g.council.local_chat(g,id,"上次远行有什么收获？") and story in f.dialog.back().text,"Reunion and reply refer to the real field event")
	check(g.guild.can_pact(g) and g.meet(true,35),"Xia remains available for a story pact")

func escort():
	var g=fresh(61)
	var s=g.s
	s.clock=2.1
	var b=g.guild
	var id="shi"
	var f=s.folk[id]
	var key=g.plan_context(id).options.keys().filter(func(k):return k in b.roam.MISSIONS).front()
	check(g.accept_plan(id,"invite_"+key,"一起去吗？","模拟"),"Proposal to travel together")
	for i in 75:
		g.tick(0.04,Vector2.ZERO,false)
		if b.offered(g,id): break
	check(b.offered(g,id) and b.invitation_target(f)==b.LABEL[key] and b.join(g,id,f.invite_until),"Invitation names destination and preserves food preparation")
	var far=false
	for i in 25*220:
		var a=b.actor(s,id)
		var dir=Vector2.ZERO if g.in_reach(a.pos,1.4) else g.map.step_to(s.p.pos,a.pos)
		g.tick(0.04,dir,true)
		if s.p.pos.x>=80: far=true
		if s.market.team=="": break
	check(far and f.trips>0 and has(f,"team") and s.market.team=="" and f.trust.get("player",0)>=2,"Joined from the valley to the forest and back, shared discovery and food")

func _init():
	proposals()
	autonomous()
	restart()
	escort()
	print("ROAM30 pass=",passed," fail=",failed)
	quit(1 if failed else 0)
