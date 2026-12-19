extends SceneTree
# Scripted two-finger play through the normal input handler and action buttons.
var app
var g
var at=Vector2(170,570)
var touched=false
var attacking=false
var frames=0
var snaps=0
var fast=false
var capture_dir="res://../dist/screens/"
var script_id=Crypto.new().generate_random_bytes(10).hex_encode()

func _initialize():
	fast="fast" in OS.get_cmdline_user_args()
	call_deferred("play")

func tick(n=1):
	for i in n:
		frames+=1
		await process_frame

func shot(name_):
	print("scene ",name_, " t=",snapped(g.s.clock,0.1)," p=",g.s.p.pos," x=",g.s.x.pos," page=",app.page)
	if fast: return
	await RenderingServer.frame_post_draw
	var dir=ProjectSettings.globalize_path(capture_dir)
	DirAccess.make_dir_recursive_absolute(dir)
	var pic=root.get_texture().get_image()
	pic.save_png(dir+name_+".png")
	snaps+=1

func fail(reason):
	print("FAIL ",reason," p=",g.s.p.pos," x=",g.s.x.pos," page=",app.page, " mode=",g.s.mode)
	quit(1)
	
func touch(id,pos,pressed):
	var e=InputEventScreenTouch.new()
	e.position=pos
	e.index=id
	e.pressed=pressed
	root.push_input(e,true)

func tap(id):
	for h in app.hud.hits:
		if h[1]==id:
			touch(2,h[0].get_center(),true)
			touch(2,h[0].get_center(),false)
			await tick(3)
			return
	fail("missing button "+id)
	await tick(2)

func steer(d):
	if not touched:
		touch(0,at,true)
		touched=true
	var drag=InputEventScreenDrag.new()
	drag.index=0
	drag.position=at+d*69
	root.push_input(drag,true)

func fight(active):
	if active==attacking: return
	touch(1,app.get_viewport_rect().size-Vector2(108,115),active)
	attacking=active

func stop():
	touch(0,at,false)
	touched=false
	fight(false)

func travel(dest):
	var i=0
	while g.s.p.pos.distance_to(dest)>0.75:
		if i>1600 or app.page!="":
			fail("path to "+str(dest))
			await tick()
			return
		var dir=g.map.step_to(g.s.p.pos,dest)
		steer(dir)
		fight(g.enemy(g.s.p.pos,2.0)!=null)
		if g.s.p.hp<49 and g.s.food>0: await tap("eat")
		i+=1
		await tick()
	stop()
	await tick(2)

func play():
	app=load("res://main.tscn").instantiate()
	app.snapshot_path="user://touch-"+script_id
	root.add_child(app)
	g=app.g
	var pts=g.Valley.POINTS
	await tick(50)
	await shot("01-title")
	await tap("begin")
	await tick(24)
	await shot("02-inn")
	await travel(g.CAMP)
	await tap("use")
	await tick(22)
	await shot("03-pact")
	await tick(55)
	await tap("join")
	await travel(Vector2(39,107))
	await tap("water")
	await tick(13)
	await tap("ice")
	await tick(8)
	await shot("04-ford")
	await travel(Vector2(39,99))
	await tap("map")
	await tick(54)
	await shot("05-map")
	await tap("close")
	await travel(pts.pipe[0])
	await tap("use")
	await tick(52)
	await tap("close")
	await travel(pts.valve[0]+Vector2(1.6,0.2))
	fight(true)
	await tick(22)
	await shot("06-winch")
	await tick(188)
	fight(false)
	if not g.s.done.has("valve"): fail("no cooperation")
	await travel(Vector2(54,67))
	await travel(pts.camp[0])
	await tap("use")
	await travel(pts.note[0])
	await tap("use")
	await tick(50)
	await tap("close")
	await travel(Vector2(30,36))
	await tap("water")
	await tick(14)
	await tap("ice")
	await travel(Vector2(30,30))
	await travel(pts.vent[0])
	await tap("water")
	await tick(14)
	await tap("ice")
	await shot("07-vent")
	await travel(pts.frost[0])
	await tap("use")
	await tick(59)
	await shot("08-sample")
	await tap("take")
	await tick(47)
	await tap("close")
	await travel(Vector2(50,39))
	await travel(Vector2(54,76))
	await travel(g.DESK)
	await tick(100)
	await tap("use")
	await tick(42)
	await tap("joint")
	await tick(80)
	await shot("09-settlement")
	await tap("learn_ice")
	await tap("journal")
	await tick(50)
	await shot("10-journal")
	await tap("close")
	app._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	var before=g.s.clock
	await tick(8)
	app._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	await tick(8)
	if g.s.clock!=before or app.page!="pause": fail("world not frozen")
	if not g.s.paid or g.s.upgrade!="ice" or g.s.xia_pack!=["frost"]: fail("handoff")
	if g.s.events.any(func(e):return e.id=="return"): fail("route involved an unplanned retreat")
	var copy=load("res://expedition.gd").new(app.snapshot_path)
	if not copy.s.paid or copy.s.clock!=before or copy.s.xia_pack!=["frost"]: fail("restart")
	print("PASS live route, onscreen controls, multi-touch, combat, partner, handoff, study, forced lifecycle notifications, restore. frames=",frames," shots=",snaps)
	app.queue_free()
	await process_frame
	quit()
