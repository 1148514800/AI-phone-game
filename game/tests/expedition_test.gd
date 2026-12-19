extends SceneTree
const Game=preload("res://expedition.gd")
var g
var checks=0
var failures=0
var nonce=Crypto.new().generate_random_bytes(6).hex_encode()

func check(ok,label):
	if ok:
		checks+=1
		print("PASS ",label)
	else:
		failures+=1
		print("FAIL ",label," p=",g.s.p.pos," x=",g.s.x.pos," state=",g.s.mode)

func begin(id):
	g=Game.new("user://sims/"+nonce+id)

func run(seconds,attack=false):
	for i in int(seconds*50):
		g.tick(0.02,Vector2.ZERO,attack)

func walk(dest):
	var ticks=0
	var old=g.s.p.pos
	var stall=0
	while g.s.p.pos.distance_to(dest)>0.7 and ticks<3500:
		var dir=g.map.step_to(g.s.p.pos,dest)
		g.tick(0.02,dir,g.enemy(g.s.p.pos,2.0)!=null)
		if g.s.p.hp<54: g.eat()
		ticks+=1
		if old==g.s.p.pos: stall+=1
		else: stall=0
		old=g.s.p.pos
		if stall>75: break
	check(g.s.p.pos.distance_to(dest)<=0.7,"walk to "+str(dest))

func journey(team):
	begin("pair" if team else "solo")
	var s=g.s
	var V=g.Valley
	for k in V.POINTS:
		var q=Vector2i(V.POINTS[k][0])
		check(not g.map.nav.get_id_path(Vector2i(g.HOME),q).is_empty(),"permanent path: "+k)
	check(s.monsters.all(func(m): return g.map.open(m.pos)),"all monsters on open cells")
	if team:
		walk(g.CAMP)
		check(g.meet(true,35),"make agreement")
		walk(Vector2(39,107))
		g.cast(false)
		run(0.4)
		g.cast(true)
		check(g.map.open(Vector2(39,103)),"ice opens crossing")
		walk(Vector2(39,99))
		check(s.x.pos.y<102,"xia crosses with player")
		walk(V.POINTS.pipe[0])
		g.interact("pipe")
		walk(V.POINTS.valve[0])
		run(7,true)
		check(s.done.has("valve") and s.events.any(func(e):return e.id=="valve" and e.xia),"Xia turns winch under live combat")
		walk(Vector2(54,67))
		walk(V.POINTS.camp[0])
		g.interact("camp")
	else:
		s.food=0
		s.water=0
		walk(Vector2(22,100))
		walk(Vector2(13,68))
	walk(V.POINTS.note[0])
	g.interact("note")
	if team:
		walk(Vector2(30,36))
		g.cast(false)
		run(0.4)
		g.cast(true)
		walk(Vector2(30,30))
	else:
		walk(V.POINTS.vent[0])
		check(not g.pressure_safe(),"single clue needs a safe window")
		g.cast(false)
		run(0.4)
		g.cast(true)
		check(g.pressure_safe() and s.water==0,"vent works on spring alone")
	walk(V.POINTS.frost[0])
	g.sample()
	check(s.sample and "frost" in s.pack,"actual sample")
	if team:
		walk(Vector2(50,39))
		walk(Vector2(54,76))
	else:
		walk(Vector2(13,76))
	walk(g.DESK)
	run(7,true)
	check(g.finish(team),"arrival and handoff")
	var b=Game.new(g.vault.folder)
	check(b.s.paid and b.s.pack.count("frost")==0 and (b.s.xia_pack if team else b.s.desk)==["frost"],"load outcome")
	print("Route ",team," time=",s.clock," trust=",s.trust," events=",s.events," hp=",s.p.hp)
	
func _init():
	journey(true)
	journey(false)
	begin("edge")
	var s=g.s
	s.p.pos=Vector2(39,107)
	g.cast(false)
	run(.4)
	g.cast(true)
	s.p.pos=Vector2(39,103)
	run(13)
	check(g.map.open(s.p.pos) and not g.map.water.has(Vector2i(s.p.pos.round())) and s.ice.is_empty(),"melt brings player to bank")
	s.p.pos=Vector2(32,91)
	s.water=0
	g.cast(false)
	check(s.monsters[0].wet==0,"no water no wet")
	s.water=1
	g.cast(false)
	run(.35)
	g.cast(true)
	check(s.monsters[0].frozen>0 and s.water==0 and s.monsters[0].guard>3,"wet/freeze and immunity")
	var hp_before=s.p.hp
	check(hp_before>0 and s.p.hurt==0 and s.energy>=12,"available dodge, not already immune")
	g.dodge(Vector2.RIGHT)
	g.harm(s.p,100)
	check(s.roll>0 and s.p.hp==hp_before,"dodge invulnerability")
	run(.4)
	s.p.pos=g.CAMP
	g.meet(true,35)
	g.harm(s.p,101)
	run(.3)
	check(s.food==2 and s.p.hp==45,"partner rescue")
	g.harm(s.x,90)
	g.interact("xia")
	check(s.food==1 and s.x.hp==50,"player rescue")
	s.pack=["ore0","frost"]
	s.sample=true
	s.p.pos=Vector2(20,50)
	s.food=0
	s.p.hp=0
	run(.1)
	check(s.p.pos==g.HOME and s.pack==["frost"] and s.loot.size()==1,"defeat protects key item")
	s.food=0
	s.p.hp=0
	run(.1)
	check(s.loot.size()==1,"repeat defeat no duplication")
	s.p.pos=s.loot.ore0
	g.interact("ore0")
	g.interact("ore0")
	check(s.pack.count("ore0")==1 and s.loot.is_empty(),"recovery exactly once")
	s.p.pos=g.DESK
	s.x.pos=g.DESK
	g.leave()
	check(s.joined and g.finish(false) and s.trust<0 and s.conflict!="","pledge stays binding")
	begin("battle")
	s=g.s
	s.p.pos=g.Valley.POINTS.valve[0]
	g.turn_handle("p")
	run(5,true)
	check(s.done.has("valve") and g.map.open(g.Valley.GATE),"manual winch under attack")
	s.p.pos=g.Valley.POINTS.vent[0]
	g.cast(false)
	run(0.4)
	g.cast(true)
	check(g.pressure_safe(),"temporary pressure seal")
	s.p.pos=g.HOME
	run(17)
	check(not g.pressure_safe(),"pressure seal expires")
	s.p.pos=g.Valley.POINTS.note[0]
	g.interact("note")
	s.p.pos=g.Valley.POINTS.frost[0]
	g.sample()
	check(not s.sample,"cannot bypass pressure")
	for m in s.monsters:
		if m.home.distance_to(g.Valley.POINTS.frost[0])<10:
			for i in 6:
				if m.hp==0: break
				s.p.pos=m.pos
				run(.52,true)
	s.p.pos=g.Valley.POINTS.frost[0]
	g.sample()
	check(s.sample and s.route=="清场取样","combat solution using melee hits")
	print("TOTAL pass=",checks," fail=",failures)
	quit(0 if failures==0 else 1)
