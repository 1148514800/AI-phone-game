extends "res://tests/touch_run.gd"
# A player-only trip. The demo opens books, buys spells and uses real touch hit boxes.
func go(dest):
	var i=0
	while g.s.p.pos.distance_to(dest)>0.72:
		if i>1400 or app.page!="":
			fail("travel "+str(dest))
			await tick()
			return
		steer(g.map.step_to(g.s.p.pos,dest))
		await fight_step()
		i+=1
		await tick()
	stop()
	await tick(3)

var seq=0
var pictured=false
func fight_step():
	var foe=g.enemy(g.s.p.pos,6.2)
	fight(foe!=null and g.s.p.pos.distance_to(foe.pos)<2)
	if g.s.p.hp<64 and g.s.food and g.s.meal_cd<=0: await tap("eat")
	if foe==null or g.s.spell_cd>0 or g.s.p.cast>0: return
	var key=g.study.bar(g)[seq%3]
	if g.s.energy<g.combat.cost(g,key): return
	await tap(key)
	if g.s.spell_cd>0:
		if not pictured:
			await tick(6)
			await shot("m06-ice")
			pictured=true
		seq+=1

func read(site):
	var pos=g.study.SITES[site][0]
	await go(pos)
	for i in 240:
		if not g.enemy(g.s.p.pos,6.2): break
		await fight_step()
		await tick()
	fight(false)
	await use_site("rune_"+site)
	await tick(35)
	if site=="ember": await shot("m07-scroll")
	await tap("read_"+site)
	await tick(20)

func play():
	app=load("res://main.tscn").instantiate()
	app.snapshot_path="user://school-"+script_id
	root.add_child(app)
	g=app.g
	await tick(40)
	await tap("begin_east")
	await travel(g.CAMP)
	await tick(26)
	await use_site("xia")
	await tick(33)
	await tap("study_peer_xia")
	await tick(30)
	await shot("m01-lesson")
	await tap("teach_xia_player_learn_spike")
	await tick(56)
	await tap("study_exchange")
	await tick(20)
	await tap("teach_player_xia_learn_fire")
	await tick(26)
	await shot("m02-share")
	await tap("study_magic")
	await tick(43)
	await shot("m03-book")
	await tap("slot_0")
	await tick(32)
	await tap("close")
	await travel(g.reach.SITES.post[0])
	await use_site("far_post")
	await tap("ride_pier")
	await tick(44)
	await travel(g.reach.SITES.tutor[0])
	await use_site("far_tutor")
	await tick(42)
	await shot("m04-tutor")
	await tap("learn_quake30")
	await tap("study_magic")
	await tap("focus_quake")
	await tap("slot_1")
	await tick(63)
	await shot("m05-bind")
	await tap("close")
	await go(g.reach.SITES.campfire[0])
	await tick(17)
	await go(Vector2(110,80))
	await read("ember")
	await tap("study_magic")
	await tap("focus_fire")
	await tick(40)
	await shot("m08-mastery")
	await tap("focus_gale")
	await tick(15)
	await tap("find_reed")
	await tap("map")
	await tick(44)
	await shot("m09-route")
	await tap("close")
	await read("reed")
	await go(g.reach.SITES.glade[0])
	await use_site("far_glade")
	await tick(35)
	await tap("close")
	await tap("study_magic")
	await tap("study_gear")
	await tap("focus_lens")
	await tick(42)
	await shot("m10-lens")
	await tap("close")
	await tap("study_next")
	await tick(41)
	await shot("m11-swap")
	await tap("study_next")
	await go(g.reach.SITES.mouth[0])
	await go(g.study.SITES.sun[0])
	var m=g.by_id("spectrum")
	if m==null: return fail("guardian was absent")
	for frame in 760:
		if frame==4: await shot("m12-duel")
		if m.hp<=0: break
		steer(g.map.step_to(g.s.p.pos,m.pos) if g.s.p.pos.distance_to(m.pos)>1.5 else Vector2.ZERO)
		await fight_step()
		await tick()
	stop()
	if m.hp!=0: return fail("guardian")
	await read("sun")
	await tap("study_magic")
	await tap("study_gear")
	await tap("focus_shell")
	await tick(49)
	await shot("m13-kit")
	await tap("close")
	await tick(25)
	app._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	await tick(4)
	app._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	await tick(7)
	var saved=load("res://expedition.gd").new(app.snapshot_path)
	var s=saved.s
	print("Study route ",s.skills," ",s.study," xia=",s.folk.xia.study," casts=",seq," hp=",s.p.hp)
	if not pictured or seq<2 or not s.study.reads.has("sun") or not "fire" in s.folk.xia.study.skills or not "spike" in s.skills or s.skills.size()<4 or s.study.slots.charm!="lens" or s.study.slots.armor!="shell" or s.events.any(func(e):return e.id=="return"):
		fail("Learning, combat and persistence")
		return
	print("PASS school route exchange, tutor, study, switching, prism, equipment and reload. frames=",frames," shots=",snaps)
	app.queue_free()
	await process_frame
	quit()
