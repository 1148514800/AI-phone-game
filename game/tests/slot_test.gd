extends SceneTree
var app
var path="user://slot-test-"+Crypto.new().generate_random_bytes(10).hex_encode()
var errors=0

func check(ok,name):
	if not ok: errors+=1
	print("PASS " if ok else "FAIL ",name)

func start():
	app=load("res://main.tscn").instantiate()
	app.snapshot_path=path
	root.add_child(app)

func _initialize(): call_deferred("play")

func play():
	start()
	var s=app.g.s
	# Construct a schema-1-style record with no new fields.
	var old=s.duplicate(true)
	old.schema=1
	old.begun=true
	old.trust=4
	old.clock=81.0
	old.pack=["ore0"]
	old.monsters=old.monsters.slice(0,18)
	for key in ["sea","roster","econ","society","careers","study","reach","rules21","folk","market","garden","power","spell_cd","spell_total","missiles","effects","hunt","trip","story11","task_id","task_start","save_hint","skills","answered","ai_cool","retreat_armed","hunt_state"]:
		old.erase(key)
	check(not app.g.vault.write(old),"reject schema 1 with 5.8 expedition data")
	old.erase("currents")
	check(app.g.vault.write(old),"write schema 1 test snapshot")
	app.queue_free()
	await process_frame
	start()
	check(app.g.s.schema==3 and app.g.s.save_hint and app.g.s.trust==4 and app.g.s.skills==["fire"] and app.g.s.pack==["ore0"],"legacy save migrates, identity and inventory retained")
	var world=app.g.s.world
	app.action("switch")
	check(app.second and app.page=="title" and app.g.s.world!=world,"slot two starts clean")
	app.action("begin")
	var second=app.g.s.world
	app.g.save()
	app.queue_free()
	await process_frame
	start()
	check(app.second and app.g.s.world==second and app.page=="pause","relaunch selected slot while paused")
	app.action("switch")
	check(not app.second and app.g.s.world==world and app.g.s.trust==4 and app.g.s.pack==["ore0"],"return to original without overwriting")
	app.action("close")
	app._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	app._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	app._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	var t=app.g.s.clock
	await process_frame
	await process_frame
	check(t==app.g.s.clock and app.page=="pause" and app.held<0 and app.joystick<0,"lifecycle pause clears input")
	app.action("close")
	var g=app.g
	g.s.p.pos=g.s.folk.mi.actor.pos
	g.interact("folk_mi")
	app.action("observe")
	check(g.guild.watch=="mi","direct field interaction selects correct traveller")
	app.action("watch_end")
	g.s.p.pos=g.CAMP
	app.action("folk_xia")
	app.action("track")
	app.action("invite")
	app.action("join")
	check(g.s.joined and g.s.market.track=="" and not g.target()[0].contains("去找夏芒"),"joining tracked traveller restores story guidance")
	var start_pos=g.s.p.pos
	var down=InputEventScreenTouch.new()
	down.position=Vector2(165,475)
	down.index=1
	down.pressed=true
	app._input(down)
	var drag=InputEventScreenDrag.new()
	drag.index=1
	drag.position=Vector2(85,475)
	app._input(drag)
	down.pressed=false
	app._input(down)
	app._process(0.04)
	check(g.s.p.pos.x<start_pos.x and app.joystick<0,"short swipe entirely between frames moves player once")
	app.show_page("pause")
	check(app.pulse_left==0 and app.stick==Vector2.ZERO,"pause clears queued swipe")
	app.queue_free()
	await process_frame
	print("SLOT failures=",errors)
	quit(0 if errors==0 else 1)
