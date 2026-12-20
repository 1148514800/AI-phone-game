extends "res://tests/touch_run.gd"
# Desktop touch demonstration. Only local rules, no network, no teleports.
func play():
	app=load("res://main.tscn").instantiate()
	app.snapshot_path="user://team23-"+script_id
	root.add_child(app)
	g=app.g
	g.s.saga.next=100.0 # Isolate the original solo summon before group departures.
	await tick(20)
	await tap("begin")
	await tick(14)
	await tap("guild")
	await tap("folk_shi")
	await tick(40)
	await shot("d01-hire")
	await tap("escort")
	if g.s.market.team!="shi" or g.s.folk.shi.jobs: return fail("idle member did not join")
	await travel(Vector2(36,116))
	await tick(30)
	await shot("d02-follow")
	await tap("team")
	await tap("separate")
	if g.s.market.team!="": return fail("disband")
	await travel(Vector2(36,118))
	for i in 660:
		if g.plan_context("wu","chat","来找我").options.has("meet_up"): break
		await tick()
	if not g.plan_context("wu","chat","来找我").options.has("meet_up"): return fail("no genuine ongoing route")
	await tap("guild")
	await tap("folk_wu")
	await tap("exchange")
	app.fields[0].text="来找我"
	await tick(39)
	await shot("d03-ask")
	await tap("send_letter")
	for i in 420:
		if g.guild.offered(g,"wu"): break
		await tick()
	if not g.guild.offered(g,"wu"): return fail("did not meet")
	await tick(42)
	await shot("d04-arrival")
	await tap("road_reply")
	await tick(50)
	await shot("d05-offer")
	await tap("accept_meet")
	if g.s.market.team!="wu": return fail("invitation not accepted")
	for i in 192:
		var a=g.guild.actor(g.s,"wu")
		steer(g.map.step_to(g.s.p.pos,a.pos) if not g.in_reach(a.pos,1.7) else Vector2.ZERO)
		fight(g.enemy(g.s.p.pos,2.0)!=null)
		await tick()
	stop()
	await shot("d06-escort")
	await tap("pause")
	var h=load("res://expedition.gd").new(app.snapshot_path)
	if h.s.market.team!="wu" or h.s.folk.wu.jobs.has("meet"): return fail("party not restored")
	print("PASS touch follow, disband, local meeting, confirmation and persisted escort. frames=",frames," shots=",snaps)
	app.queue_free()
	await process_frame
	quit()
