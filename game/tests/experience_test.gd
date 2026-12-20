extends SceneTree
const Game=preload("res://expedition.gd")
var pass_count=0
var failed=0
var id=Crypto.new().generate_random_bytes(8).hex_encode()
var g
func check(ok,label):
	if ok: pass_count+=1
	else: failed+=1
	print("PASS " if ok else "FAIL ",label)

func setup(section):
	g=Game.new("user://phase11-"+id+section)
	return g.s

func run_for(seconds,attack=false):
	for i in int(seconds*50): g.tick(.02,Vector2.ZERO,attack)

func reload():
	g=Game.new(g.vault.folder)
	return g.s

func at(pos):
	g.s.p.pos=pos
	g.s.x.pos=pos

func walk(dest):
	for i in 3500:
		if g.near(dest,0.8): return true
		var m=g.enemy(g.s.p.pos,7.8)
		if m and g.s.energy>=26 and g.s.spell_cd<=0: g.spell("fire")
		if g.s.p.hp<52: g.eat()
		g.tick(.02,g.map.step_to(g.s.p.pos,dest),g.enemy(g.s.p.pos,2.0)!=null)
	return false

func scenario():
	var s=setup("trips")
	at(g.CAMP)
	g.meet(true,35)
	s.monsters.clear()
	for phrase in ["不要跟我走","你说守住这里是什么意思？","能不能不要撤退","我开机关","你守得住吗？","别开机关","我说‘撤’了吗？"]:
		var plan=s.plan
		g.local_answer(phrase)
		check(s.plan==plan and s.mode=="follow","speech is not an order: "+phrase)
	g.local_answer("请守住这里。")
	check(s.mode=="hold","explicit guard order")
	g.order("follow")
	at(Vector2(39,96))
	s.p.hp=27
	run_for(.1)
	check(s.warned and s.mode=="follow","low HP reminder keeps companion")
	g.retreat(false)
	check(s.trust==1 and not s.warned,"first trip honored")
	g.retreat(false)
	check(s.trust==1,"duplicate retreat no points")
	run_for(.2)
	at(Vector2(39,96))
	s.p.hp=28
	run_for(.1)
	g.retreat(true)
	check(s.trust==0 and s.retreat_dispute,"later failure scored independently")
	run_for(.2)
	s.conflict="署名与约定不符"
	at(Vector2(39,96))
	s.p.hp=30
	run_for(.1)
	at(g.DESK)
	run_for(.1)
	check(s.trust==1 and not s.warned and not s.retreat_dispute and s.conflict!="","walking home resolves only retreat history")
	at(Vector2(39,96))
	run_for(.2)
	at(g.DESK)
	run_for(.2)
	check(s.trust==1,"walking out wounded cannot farm retreat trust")
	g.retreat(false)
	check(s.trust==1,"walking home and withdrawal cannot double claim")
	at(Vector2(54,88))
	s.ai_cool=0
	for i in 200:
		g.tick(.02,Vector2.ZERO,false)
		if s.readings.has("pipe"): break
	check(s.readings.has("pipe") and not s.done.has("pipe"),"actual field contact before reporting")
	g.order("hold")
	run_for(1.5)
	check(s.readings.is_empty() and not s.done.has("pipe"),"cancel fieldwork before delivery")
	g.order("follow")
	s.ai_cool=0
	run_for(6)
	check(s.done.has("pipe") and s.events.any(func(e):return e.xia and e.id=="pipe" and e.pos.distance_to(Vector2(60,87))<2),"autonomous return and sourced observation")
	s.food=0
	at(Vector2(60,45))
	run_for(6)
	check(s.food==2 and s.done.has("berry"),"real wild foraging while player idle")
	run_for(5)
	check(s.food==2,"no duplicate gathering")
	s=setup("geometry")
	s.p.pos=Vector2(39,114)
	run_for(.1)
	check(g.by_id("gate").warn>0,"first charge starts")
	s.p.pos=Vector2(39,118)
	run_for(1.8)
	check(g.by_id("gate").warn<=0 and g.by_id("gate").rush<=0,"leaving gate does not freeze charge")
	s.p.pos=Vector2(39,105.8)
	s.x.pos=Vector2(39,104.2)
	check(not g.meet(true,35) and not g.in_reach(s.x.pos,2.5),"cannot talk across closed terrain")
	s.p.pos=g.Valley.POINTS.storm[0]
	g.interact("storm")
	g.interact("storm")
	check(s.skills==["fire","bolt"] and s.done.has("storm"),"chest is unique")
	s.p.pos=g.Valley.POINTS.wind[0]
	var folder=g.vault.folder
	g.vault.folder+="/absent/folder"
	g.unseal("wind")
	g.vault.folder=folder
	check(not g.s.done.has("wind") and not "gale" in g.s.skills,"bad write rolls back unlock")
	g.unseal("wind")
	s=reload()
	check(s.skills==["fire","bolt","gale"],"hidden magic survives restart")
	s.p.pos=g.Valley.POINTS.plume[0]
	g.unseal("plume")
	check(not s.field_kit,"guardian protects rare accessory")
	var foe=g.by_id("watcher")
	duel(foe)
	check(foe.hp==0,"fought and defeated elite")
	walk(g.Valley.POINTS.plume[0])
	g.unseal("plume")
	run_for(2.8)
	s.dodge=0
	var before=s.energy
	g.dodge(Vector2.LEFT)
	check(s.field_kit and s.energy==before-8 and s.dodge<1,"equipped frost plume changes dodge")
	var invalid=s.duplicate(true)
	invalid.erase("energy")
	check(not g.vault.write(invalid),"invalid logical snapshot rejected")
	s=reload()
	check(s.field_kit,"retains last valid after bad snapshot")

func duel(m):
	var s=g.s
	for i in 3250:
		if m.hp<=0 or s.p.pos.distance_to(m.home)>25: break
		var d=g.map.step_to(s.p.pos,m.pos)
		var out=m.pos.direction_to(s.p.pos)
		var dist=m.pos.distance_to(s.p.pos)
		if out.is_zero_approx(): out=Vector2.DOWN
		if m.get("roar",0)>0 or m.get("stomp",0)>0:
			d=out if dist<3.6 else Vector2.ZERO
		elif m.warn>0 and m.warn<0.45:
			d=m.aim.orthogonal()
			if not g.clear(s.p.pos,s.p.pos+2.3*d): d=-d
		if m.get("echo",0)>0: d=-out
		if s.p.hp<52 or (s.energy<22 and s.food>1): g.eat()
		if m.warn>0 and m.warn<0.24 and s.energy>=20: g.dodge(d)
		if s.p.cast<=0 and s.spell_cd<=0:
			if m.wet>0: g.spell("bolt")
			elif m.warn>0 and s.energy>=50: g.cast(false)
			elif m.get("opening",0)>0 and "gale" in s.skills: g.spell("gale")
		g.tick(0.02,d,true)

func repeated():
	var s=setup("bounty")
	at(g.CAMP)
	g.meet(true,35)
	# Seed a previous expedition at its handoff. All subsequent walks,
	# attacks, return and rewards use the actual expedition logic.
	s.sample=true
	s.pack.append("frost")
	at(g.DESK)
	check(g.finish(true),"previous journey settled")
	s.upgrade="ice"
	check(g.bounty() and not g.bounty(),"exactly one active bounty")
	var first=s.hunt_target
	check(walk(Vector2(39,107)),"returning player walks to river")
	g.cast(false)
	run_for(.4)
	g.cast(true)
	check(walk(Vector2(39,98)),"repeat ice bridge")
	g.interact("storm")
	var foe=g.by_id(first)
	check(walk(foe.home),"second adventure reaches bounty")
	duel(foe)
	check(s.hunt_state=="won" and not g.bounty(),"elite killed, remote redemption refused")
	if s.loot.has(first):
		walk(s.loot[first])
		g.interact(first)
	check(s.pack.has(first),"new boss ore recovered")
	s=reload()
	check(s.hunt_state=="won" and s.paid and s.xia_pack==["frost"],"reward pending across restart, old pact kept")
	check(walk(g.DESK),"walk back from hunt")
	check(g.bounty() and not g.finish(true) and s.pack.count("bounty1")==1,"claim without duplicating crystal")
	check(g.forge() and s.power==1 and not g.forge(),"two ore consumed, no repeated upgrade")
	check(g.bounty() and s.hunt==2 and s.hunt_target!=first and not s.pack.has("bounty1"),"next hunt varies, no payout exploit")
	s=reload()
	check(s.power==1 and s.hunt_state=="active" and g.by_id(s.hunt_target).thorn,"saves new target and growth")

func _init():
	scenario()
	repeated()
	print("EXPERIENCE pass=",pass_count," fail=",failed)
	quit(1 if failed else 0)
