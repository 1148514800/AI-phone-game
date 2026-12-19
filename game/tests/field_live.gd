extends SceneTree
# Opt-in live test. Let the game's own perception/signal path trigger the request.
var app
var sent=""
var departure=Vector2.ZERO
var steps=0

func _initialize():
	Engine.max_fps=60
	call_deferred("play")

func end_test(ok,reason):
	print("PASS " if ok else "FAIL ",reason)
	app.ai.invalidate()
	app.queue_free()
	await process_frame
	quit(0 if ok else 1)

func play():
	app=load("res://main.tscn").instantiate()
	app.snapshot_path="user://field-live-"+Crypto.new().generate_random_bytes(10).hex_encode()
	root.add_child(app)
	var ai=app.ai
	var g=app.g
	var url=OS.get_environment("MT_TEST_URL")
	if url=="" or not ai.configure(url,OS.get_environment("MT_TEST_TOKEN")):
		await end_test(false,"Requires an authorized gateway.")
		return
	var start=Time.get_ticks_msec()
	while ai.source=="checking" and Time.get_ticks_msec()-start<5500: await process_frame
	if ai.source!="configured":
		await end_test(false,"No cloud handshake.")
		return
	g.s.p.pos=g.CAMP
	g.meet(true,35)
	# Isolate a quiet observation site. No companion command or chat.
	g.s.monsters.clear()
	g.s.p.pos=Vector2(54,88)
	g.s.x.pos=Vector2(55,88)
	departure=g.s.x.pos
	var start_p=g.s.p.pos
	var seen=false
	app.action("begin")
	start=Time.get_ticks_msec()
	while Time.get_ticks_msec()-start<15000:
		await process_frame
		steps+=1
		if sent=="" and not ai.pending.is_empty():
			sent=ai.pending.request_id
			print("Game event triggered automatically: ",ai.pending.context.message," choices=",ai.pending.context.allowed)
			app.joystick=0
			app.stick=Vector2.RIGHT
		if steps==12:
			app.joystick=-1
			app.stick=Vector2.ZERO
		if not seen and ai.source=="cloud":
			print("Cloud choice=",ai.last_action," world mode=",g.s.mode," player moved=",start_p.distance_to(g.s.p.pos)," steps=",steps)
			print("Receipt (configured rates only) ",JSON.stringify(ai.last_receipt))
			print("Speech ",app.ai_line)
			seen=ai.last_receipt.get("request_id")==sent and ai.last_action=="scout" and g.s.mode=="scout" and not g.s.done.has("pipe")
			if not seen: break
		if g.s.done.has("pipe") or (sent!="" and not seen and ai.pending.is_empty()): break
	var copy=load("res://expedition.gd").new(app.snapshot_path)
	var matches=copy.s.events.filter(func(e):return e.id=="pipe" and e.xia and e.pos.distance_to(Vector2(60,87))<2)
	print("Reopened facts ",matches," current position ",g.s.x.pos)
	await end_test(seen and steps>12 and start_p!=g.s.p.pos and departure!=g.s.x.pos and matches.size()==1,"autonomous event to provider intent to survey, report and save")
