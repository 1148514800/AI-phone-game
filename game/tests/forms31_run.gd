extends "res://tests/touch_run.gd"
# A separate, controlled combat reel. Load a mastered kit and training targets
# before beginning; all subsequent casts, switches and meals use touch events.
func play():
	app=load("res://main.tscn").instantiate()
	app.snapshot_path="user://forms-"+script_id
	root.add_child(app)
	g=app.g
	var s=g.s
	s.p.pos=Vector2(95,90)
	s.skills=["spike","gale","bolt","quake","fire"]
	g.study.normalize(g)
	s.study.quick=s.skills.duplicate()
	for key in s.skills:
		g.study.study_hint(g,"player",key)
		for n in 3: g.study.practice(g,"player",key)
	g.study.equip(g,"player","lens")
	s.monsters.clear()
	g.reach.spawn(g)
	for m in s.monsters: m.hp=0
	for f in s.folk.values(): f.at=600.0
	for pos in [Vector2(99,90),Vector2(100,88),Vector2(100,92)]:
		var mob=g.make_enemy("drill"+str(s.monsters.size()),pos,true,430)
		mob.cd=2.0
		s.monsters.append(mob)
		if not g.clear(s.p.pos,mob.pos): fail("arena geometry")
	var focus=g.enemy(s.p.pos,6.5)
	await tap_start()
	await tap("study_magic")
	await tap("focus_spike")
	await tick(45)
	await tap("close")
	await tick(12)
	await tap("spike")
	await tick(3)
	await shot("f01-fan")
	await tick(21)
	if not focus.frozen>0: return fail("freeze")
	await tick(7)
	await tap("gale")
	await tick(8)
	await shot("f02-shatter")
	await tick(15)
	await shot("f03-return")
	await tick(19)
	await tap("study_next")
	await tick(15)
	await tap("quake")
	await tick(7)
	await shot("f04-field")
	await tick(41)
	await tap("fire")
	await tick(12)
	await shot("f05-lava")
	await tick(8)
	await shot("f06-burn")
	await tick(34)
	await tap("eat")
	await tick(10)
	await tap("study_next")
	await tap("water")
	if focus.wet<=0: return fail("water missed")
	await tick(12)
	await tap("bolt")
	await shot("f07-chain")
	await tick(24)
	await shot("f08-echo")
	await tick(53)
	print("Controlled trio HP ",s.monsters.slice(-3).map(func(m):return m.hp)," focus ",focus.hp)
	if focus.hp>215 or s.food!=2 or s.p.hp<=0: return fail("control damage and resources")
	print("PASS mastered elements touch, swaps and recovery. frames=",frames," shots=",snaps)
	app.queue_free()
	await process_frame
	quit()

func tap_start():
	await tick(12)
	await tap("begin_east")
	g.study.mark(g,"ember")
	app.remaining=0
	await tick(6)
