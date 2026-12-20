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
var capture_dir="res://../dist/Phase2.3.1/screens/"
var script_id=Crypto.new().generate_random_bytes(10).hex_encode()

func _initialize():
	fast="fast" in OS.get_cmdline_user_args()
	call_deferred("play")

func tick(n=1):
	for i in n:
		frames+=1
		await process_frame

func shot(name_):
	print("supplies ",name_," hp=",g.s.p.hp," xia=",g.s.x.hp," food=",g.s.food," energy=",roundi(g.s.energy))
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
		if i>1300 or app.page!="":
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

func use_site(key):
	var found=g.nearby()
	for i in found.size():
		if app.shown_site==key:
			await tap("use")
			return
		await tap("cycle")
	fail("missing site "+key)
	await tick(1)

func play():
	app=load("res://main.tscn").instantiate()
	app.snapshot_path="user://touch-"+script_id
	root.add_child(app)
	g=app.g
	var pts=g.Valley.POINTS
	await tick(50)
	await shot("01-title")
	await tap("begin")
	await tick(100)
	await shot("02-inn")
	await travel(g.CAMP)
	await tap("use")
	await tick(22)
	await shot("03-pact")
	await tick(55)
	await tap("join")
	await travel(Vector2(39,116))
	await tick(12)
	await tap("fire")
	await tick(15)
	await shot("04-fire")
	await tick(28)
	if g.by_id("gate").hp>0: fail("gate not defeated by first fire")
	await travel(g.s.loot.gate)
	await tap("use")
	await travel(Vector2(39,107))
	await tap("water")
	await tick(13)
	await tap("ice")
	await tick(8)
	await shot("05-ford")
	await travel(pts.storm[0])
	await tick(15)
	await tap("use")
	if app.page!="storm": fail("storm chest")
	await shot("06-learn")
	await tick(60)
	await tap("close")
	await travel(Vector2(44,94))
	await tap("bolt")
	await shot("07-bolt")
	await tick(18)
	await travel(Vector2(48,92))
	fight(true)
	await tick(22)
	fight(false)
	if g.s.loot.has("ore1"):
		await travel(g.s.loot.ore1)
		await tap("use")
	await travel(pts.cache[0])
	await travel(pts.wind[0])
	await tap("use")
	if app.page!="wind": fail("wind chest")
	await tick(48)
	await shot("08-wind")
	await tap("close")
	await travel(Vector2(27,92))
	print("Wind target within range: ",g.enemy(g.s.p.pos,8.6)!=null)
	await tap("gale")
	await tick(6)
	await shot("09-gale")
	await tick(15)
	await tap("map")
	await tick(54)
	await shot("10-map")
	await tap("close")
	await travel(Vector2(54,88))
	await tick(36)
	await shot("11-scout")
	await tick(105)
	if not g.s.events.any(func(e):return e.id=="pipe" and e.xia and e.pos.distance_to(pts.pipe[0])<2):
		fail("companion did not bring back copper evidence")
	await travel(pts.valve[0]+Vector2(1.6,0.2))
	fight(true)
	await tick(22)
	await shot("12-winch")
	await tick(188)
	fight(false)
	if not g.s.done.has("valve"): fail("no cooperation")
	await travel(Vector2(54,67))
	await travel(pts.camp[0])
	await tap("use")
	await travel(pts.note[0])
	await use_site("note")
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
	await shot("13-vent")
	await travel(pts.frost[0])
	await use_site("frost")
	await tick(59)
	await shot("14-sample")
	await tap("take")
	await tick(47)
	await tap("close")
	await travel(pts.garden_gate[0])
	await use_site("garden_gate")
	await tick(73)
	await shot("15-gate")
	await tap("garden_keep")
	await tick(64)
	await tap("garden_confirm")
	await tick(47)
	await shot("16-keep")
	await tap("close")
	await travel(pts.garden_bed[0])
	await use_site("garden_bed")
	await tick(35)
	await tap("garden_collect")
	await tick(54)
	await shot("17-garden")
	await travel(pts.garden_roof[0])
	await use_site("garden_roof")
	await tick(38)
	await tap("garden_read")
	await tick(74)
	await shot("18-roof")
	await tap("close")
	if not g.s.garden.charted or g.s.garden.seed!="full" or g.s.garden.mode!="keep": fail("chapter incomplete")
	await travel(Vector2(50,39))
	await travel(Vector2(54,76))
	await travel(g.DESK)
	await tick(100)
	await use_site("desk")
	await tick(42)
	await tap("joint")
	await tick(80)
	await shot("19-settlement")
	await tap("learn_ice")
	if g.ore()>=2:
		await use_site("desk")
		await tap("forge")
	await tap("journal")
	await tick(50)
	await shot("20-journal")
	await tap("close")
	await use_site("desk")
	await tap("bounty")
	await tick(18)
	await shot("21-bounty")
	if g.s.hunt_state!="active": fail("next expedition")
	app._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	var before=g.s.clock
	await tick(8)
	app._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	await tick(8)
	if g.s.clock!=before or app.page!="pause": fail("world not frozen")
	if not g.s.paid or g.s.upgrade!="ice" or g.s.xia_pack!=["frost"]: fail("handoff")
	if g.s.events.any(func(e):return e.id=="return"): fail("route involved an unplanned retreat")
	var copy=load("res://expedition.gd").new(app.snapshot_path)
	if not copy.s.garden.charted or not copy.s.paid or copy.s.clock!=before or copy.s.xia_pack!=["frost"]: fail("restart")
	print("PASS live route, onscreen controls, multi-touch, combat, partner, handoff, study, forced lifecycle notifications, restore. frames=",frames," shots=",snaps)
	app.queue_free()
	await process_frame
	quit()
