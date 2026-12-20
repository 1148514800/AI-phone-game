extends "res://tests/touch_run.gd"
# Use real screen touch events at the centres of rendered buttons.
func has_button(id):
	for h in app.hud.hits:
		if h[1]==id: return true
	return false

func layout():
	var buttons=app.hud.hits
	var bounds=app.get_viewport_rect()
	for i in buttons.size():
		var rect=buttons[i][0]
		if not bounds.encloses(rect): fail("outside viewport "+buttons[i][1])
		if rect.size.y<54: fail("tiny target "+buttons[i][1])
		for j in i:
			if rect.intersects(buttons[j][0]): fail("overlap "+buttons[i][1]+" "+buttons[j][1])

func start_game():
	app=load("res://main.tscn").instantiate()
	app.snapshot_path="user://chronicle-"+script_id
	root.add_child(app)
	g=app.g
	if "demo" in OS.get_cmdline_user_args(): g.s.reach.seed=71
	await tick(25)
	await tap("begin")
	await tick(16)
	print("World seed ",g.s.reach.seed," clock ",g.s.clock)

func play():
	capture_dir="res://../tmp/chronicle32/"
	if "review" in OS.get_cmdline_user_args(): capture_dir="res://../tmp/chronicle32-review/"
	await start_game()
	if "demo" in OS.get_cmdline_user_args():
		await demo()
		return
	await tap("guild")
	layout()
	await shot("01-commissions")
	await tap("saga")
	layout()
	await shot("02-recruit")
	var held_clock=g.s.clock
	for i in 3:
		var who=""
		for id in g.guild.IDS:
			if has_button("saga_lead_"+id):
				who=id
				break
		if who=="": return fail("cannot recruit member "+str(i+1))
		await tap("saga_lead_"+who)
		if who not in g.s.saga.team.get("ids",[]): return fail("invitation")
		layout()
	if g.s.saga.team.ids.size()!=3 or g.s.saga.team.lead!="player": return fail("four-person roster")
	await shot("03-formed")
	await tap("saga_story")
	layout()
	await shot("04-diary")
	if has_button("saga_next"):
		await tap("saga_next")
		layout()
		await tap("saga_prev")
	await tap("saga_names")
	if g.s.clock!=held_clock: return fail("paused commission clock")
	await tap("saga_depart")
	if app.page!="" or g.s.navigation!="saga": return fail("departure")
	for _step in 600:
		if g.s.saga.team.phase=="out": break
		await tick()
	if g.s.saga.team.phase!="out" or not g.s.saga.team.ids.all(func(id):return g.s.folk[id].rations>0): return fail("unprepared group")
	await shot("05-group")
	await tap("saga")
	layout()
	await shot("06-party")
	await tap("saga_leave")
	if g.s.saga.team: return fail("player disband")
	await tap("guild")
	await tap("saga")
	await tap("saga_track")
	if app.page!="" or g.s.navigation!="saga": return fail("track")
	print("PASS chronicle32 touch; guild, recruitment, log, navigation, party and disband. Frames=",frames)
	app.queue_free()
	await process_frame
	quit()

func demo():
	var s=g.s
	var previous=s.reach.credit
	var consulted=false
	for i in 1800:
		if s.saga.team: break
		if not consulted and has_button("saga_story_open") and s.saga.dialog.get("step","")=="reply":
			consulted=true
			await tick(18)
			await tap("saga_story_open")
			await tick(49)
			await shot("d00-negotiation")
			await tap("close")
		await tick()
	if not s.saga.team: return fail("party did not form")
	var t=s.saga.team
	var e=s.saga.event
	var lead=t.lead
	print("AUTONOMOUS ",lead," crew=",t.ids," terms=",t.split," target=",e.title," ",e.at)
	await tick(20)
	await tap("guild")
	await tick(32)
	await shot("d01-invitation")
	await tap("saga")
	await tick(45)
	await shot("d02-offer")
	await tap("saga_story")
	await tick(72)
	await shot("d03-terms")
	await tap("saga_names")
	if not has_button("saga_join") and g.tales.can_join(g): return fail("missing join control")
	if not g.tales.can_join(g):
		await tap("saga_follow")
		for i in 300:
			if g.tales.can_join(g): break
			steer(g.map.step_to(s.p.pos,g.guild.actor(s,lead).pos))
			await tick()
		stop()
		await tick(3)
		await tap("guild")
		await tap("saga")
	if not has_button("saga_join"): return fail("could not reach leader")
	await tick(22)
	await tap("saga_join")
	if not t.player: return fail("not a member")
	await tick(25)
	await tap("saga")
	await tick(40)
	await shot("d04-joined")
	await tap("close")
	var stage=""
	var turns=[]
	var strikes=false
	var attack_shot=false
	var counts={}
	for i in 4800:
		if s.saga.team.is_empty(): break
		if t.phase!=stage:
			stage=t.phase
			turns.append(stage)
			print("MARCH ",stage," at ",snappedf(s.clock,0.1)," party=",t.ids," hits=",t.hits," here=",s.p.pos)
			await shot("d05-"+stage)
		var destination=g.guild.actor(s,lead).pos
		var dist=s.p.pos.distance_to(destination)
		var enemy=g.enemy(s.p.pos,6.0)
		var strike=enemy!=null and s.p.pos.distance_to(enemy.pos)<2.0
		fight(strike)
		if enemy!=null and s.energy>=26 and s.spell_cd<=0 and s.p.cast<=0:
			await tap("fire")
			strikes=true
		if s.p.hp<55 and s.food and s.meal_cd<=0: await tap("eat")
		if stage=="out" and not attack_shot and t.hits:
			await shot("d06-skirmish")
			attack_shot=true
		if i%360==210: await shot("d07-path-"+str(i))
		counts=t.hits.duplicate()
		steer(g.map.step_to(s.p.pos,destination) if dist>1.5 else Vector2.ZERO)
		await tick()
	stop()
	fight(false)
	await tick(29)
	if s.saga.team or "return" not in turns or s.reach.credit<=previous:
		print(s.saga.log.slice(0,4))
		return fail("reward or return missing")
	await tap("guild")
	await tap("saga")
	await tap("saga_story")
	await tick(82)
	await shot("d08-reward")
	if has_button("saga_next"):
		await tap("saga_next")
		await tick(55)
		await shot("d09-earlier")
	print("PASS chronicle32 local team journey. Leader=",lead," hit counts=",counts," player spell=",strikes," credits=",previous,"->",s.reach.credit," frames=",frames," shots=",snaps)
	app.queue_free()
	await process_frame
	quit()
