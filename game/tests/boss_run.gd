extends "res://tests/touch_run.gd"
# Two controlled encounters, not a continuous quest or cloud run.
# The initial snapshots isolate the bosses. After unpausing, all attacks,
# movement, spell costs and ally choices go through the ordinary player HUD.
var seen={}
func cue(name_):
	if seen.has(name_): return
	seen[name_]=true
	await shot(name_)

func arena(id,team):
	app=load("res://main.tscn").instantiate()
	app.snapshot_path="user://duel-"+script_id+id
	root.add_child(app)
	g=app.g
	var s=g.s
	var m=g.by_id(id)
	for other in s.monsters:
		if other.id!=id: other.hp=0
	s.skills=["fire","bolt","gale"]
	s.done.storm=true
	s.done.wind=true
	if team:
		s.p.pos=g.CAMP
		if not g.meet(true,35): fail("partner")
	s.p.pos=g.map.safe(m.pos+(Vector2(3.4,0.5) if team else Vector2(-1,3.4)))
	if team: s.x.pos=g.map.safe(s.p.pos+Vector2(-1.3,-0.9))
	s.in_field=true
	app.action("begin")
	app.remaining=0
	print("Controlled encounter started ",id," hp=",m.hp," joined=",team)
	await tick(5)
	return m

func play():
	var king=await arena("watcher",false)
	var s=g.s
	var paired=false
	var bolt=false
	var rolled=false
	for i in 1450:
		if king.hp<=0: break
		if app.page!="": return fail("watchman interrupted")
		var d=s.p.pos.distance_to(king.pos)
		var away=king.pos.direction_to(s.p.pos)
		if away.is_zero_approx(): away=Vector2.DOWN
		var dir=Vector2.ZERO
		var strike=d<1.9
		if not bolt:
			if king.warn>0 and not paired:
				await tap("water")
				paired=true
			elif king.wet>0 and s.p.cast<=0:
				await tap("bolt")
				bolt=true
				await cue("b01-lightning")
		elif king.get("roar",0)>0:
			if d<3.6: dir=away
			if king.roar<0.78: await cue("b02-roar")
		elif king.get("stomp",0)>0:
			if d<3: dir=away
			if king.stomp<0.49: await cue("b03-stomp")
		elif king.get("echo",0)>0:
			if d>1.1: dir=-away
			if king.echo<0.7: await cue("b04-hollow")
		elif king.warn>0 and king.warn<0.24:
			dir=king.aim.orthogonal()
			if not g.clear(s.p.pos,s.p.pos+dir*2.8): dir=-dir
			if not rolled:
				steer(dir)
				await tap("dash")
				rolled=true
		elif king.rush<=0:
			if d>1.2: dir=g.map.step_to(s.p.pos,king.pos)
			if g.combat.boss.open(king) and king.hp*2<=king.max_hp:
				await cue("b05-punish")
				if s.spell_cd<=0 and s.energy>=20: await tap("gale")
			strike=d<2
		steer(dir)
		fight(strike)
		if s.p.hp<48 and s.meal_cd==0 and s.food>0: await tap("eat")
		await tick()
	stop()
	print("Watchman hp=",king.hp," player=",s.p.hp," time=",snapped(s.clock,0.01))
	if king.hp>0 or not seen.has("b04-hollow") or not seen.has("b05-punish"): fail("watchman phase")
	await tick(45)
	app.queue_free()
	await process_frame
	var vine=await arena("briar",true)
	s=g.s
	for i in 1450:
		if vine.hp<=0: break
		if app.page!="": return fail("briar interrupted")
		var d=s.p.pos.distance_to(vine.pos)
		var dir=Vector2.ZERO
		if d>5.2:
			dir=g.map.step_to(s.p.pos,vine.pos)
		elif vine.get("roar",0)>0:
			if d<3.8: dir=vine.pos.direction_to(s.p.pos)
		elif vine.root_warn>0:
			if vine.root_warn<0.95:
				await cue("b08-frost" if vine.get("flank",false) else "b06-lock")
			if s.p.pos.distance_to(vine.patch)<2.45:
				dir=vine.pos.direction_to(vine.patch)
				if vine.pos.distance_to(vine.patch)>=2.9: dir=-dir
		elif vine.warn>0:
			if vine.warn<0.45: dir=vine.aim.orthogonal()
		elif vine.get("echo",0)>0:
			await cue("b07-echo")
			if vine.echo<0.45: dir=-vine.aim.orthogonal()
		elif d>1.4: dir=g.map.step_to(s.p.pos,vine.pos)
		steer(dir)
		fight(d<=1.98)
		if (g.combat.boss.open(vine) or seen.has("b08-frost")) and s.spell_cd<=0 and s.energy>=26 and (vine.hp*2>vine.max_hp or seen.has("b08-frost")):
			await tap("fire")
			await tick(6)
		if (s.p.hp<50 or (s.energy<19 and s.p.hp<78)) and s.meal_cd<=0 and s.food>0: await tap("eat")
		await tick()
	stop()
	print("Briar hp=",vine.hp," player=",s.p.hp," ally=",s.x.hp," time=",snapped(s.clock,0.01))
	if vine.hp>0 or not seen.has("b07-echo") or not seen.has("b08-frost"): fail("briar phase")
	if not s.folk.xia.mem.any(func(e):return e.key=="boss"): fail("no team action")
	await tick(40)
	print("PASS two boss duels with movement, elemental counter, opening, paired second phase. frames=",frames," shots=",snaps)
	app.queue_free()
	await process_frame
	quit()
