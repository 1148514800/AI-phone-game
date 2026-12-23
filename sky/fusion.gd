extends RefCounted
const World=preload("res://expedition.gd")
const C=preload("res://coast.gd")
const R=preload("res://registry.gd")
const SITES=["port","well","loom","pool","trade","cache","first","second","sail"]
var g
var folder
var nav=""
var sought=""
var distance=0.0
var last=Vector2.ZERO
var stall=0.0
var area=""

func open(path):
	folder=path
	var vault=preload("res://vault.gd").new(folder)
	if vault.versions().is_empty():
		var data=FileAccess.get_file_as_bytes("res://harbor51.sav")
		if data.is_empty(): return false
		var file=FileAccess.open(folder+"/000000000001.sav",FileAccess.WRITE)
		if file==null: return false
		file.store_buffer(data)
		file.close()
	var w=World.new(folder)
	if w.vault.damaged or not w.s.sea.spawn: return false
	g=w
	last=w.s.p.pos
	nav=""
	return true

func person():
	if sought!="" and g.in_reach(g.guild.actor(g.s,sought).pos,3.2): return sought
	var near=""
	var d=3.2
	for id in R.IDS:
		var p=g.guild.actor(g.s,id).pos
		if g.in_reach(p,d):
			d=g.s.p.pos.distance_to(p)
			near=id
	return near

func site():
	for k in SITES:
		if g.in_reach(C.at(k),2.4): return k
	return ""

func target():
	if nav in R.IDS: return g.guild.actor(g.s,nav).pos
	if nav in SITES: return C.at(nav)
	return g.s.p.pos

func order(k):
	nav=k
	sought=k if k in R.IDS else ""
	stall=0
	print("MAP ",k," from=",g.s.p.pos," at=",int(g.s.clock))

func walk(dt,dir,hit):
	var s=g.s
	if dir.length()>.09: nav=""
	if nav!="":
		var p=target()
		if g.in_reach(p,1.15) or p.x<125 or stall>3.0:
			print("STOP ",nav," p=",s.p.pos," dist=",s.p.pos.distance_to(p))
			if nav in R.ISLAND and p.x>=125 and g.People.on_duty(g,nav):
				g.s.folk[nav].shore.wait=maxf(g.s.folk[nav].shore.wait,s.clock+4.5)
			if p.x<125: g.notice.emit("已经去了山外，稍后再来找他","")
			elif stall>3: g.notice.emit("路被挡住，拖动摇杆绕行","")
			nav=""
		else:
			dir=g.map.step_to(s.p.pos,p)
			stall=stall+dt if last.distance_to(s.p.pos)<dt*.1 else 0.0
	last=s.p.pos
	if s.p.pos.x<125.2 and dir.x<0: dir.x=0
	g.tick(dt,dir,hit)
	if g.s.p.pos.x<124.5:
		g.s.p.pos=C.at("port")
		nav=""
		g.notice.emit("已乘渡船回到白帆渡","")
		g.save()
	var delta=g.s.p.pos.distance_to(last)
	if delta<1.5: distance+=delta
	var zone=C.name_of(g.s.p.pos)
	if area!=zone:
		area=zone
		print("REGION ",zone," t=",snapped(g.s.clock,.1))

func use(op):
	if op=="tide": g.sea.cast(g)
	elif op=="eat": g.eat()
	elif op=="leave": g.guild.disband(g)
	else:
		var reply=g.Actions.execute(g,op)
		print("ACT ",op," ",reply)
		return reply.message
	return ""

func proof():
	var s=g.s
	print("WORLD ",s.world," t=",snapped(s.clock,.1)," pos=",s.p.pos," ally=",g.party.id(g)," health=",s.p.hp," food=",s.food," salt=",s.sea.salt," credit=",s.reach.credit," deliveries=",s.sea.sales," letter=",s.done.has("sea_mail")," wealth=",g.society.wealth(g)," shells=",g.People.shell_total(s)," visits=",s.sea.visits," distance=",int(distance))
	for id in R.ISLAND:
		var f=s.folk[id]
		print(id," ",f.actor.pos," duty=",f.shore.aim," plans=",f.shore.plans," casts=",f.shore.uses," xp=",f.xp," trust=",f.trust.get("player",0)," ",f.mem.slice(-4).map(func(e):return e.result))
