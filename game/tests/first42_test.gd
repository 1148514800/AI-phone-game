extends SceneTree
var failures=0
var app
var slot="user://path-test-"+Crypto.new().generate_random_bytes(8).hex_encode()

func check(ok,label):
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures+=1

func open():
	app=load("res://main.tscn").instantiate()
	app.snapshot_path=slot
	root.add_child(app)

func _initialize(): call_deferred("run")

func run():
	open()
	app.action("intro")
	app.action("free_walk")
	check(app.g.s.begun and not app.opening.active(app.g) and app.g.by_id("gate").hp==48,"skip before taking the letter")
	app.g.s.food=7
	app.g.s.trust=3
	app.show_page("pause")
	var before=app.g.s.duplicate(true)
	app.action("rehearse")
	var lesson=root.get_child(-1)
	check(lesson!=app and lesson.practice and lesson.g.s.world!=before.world,"distinct practice world")
	for i in 4: lesson.action("turn")
	lesson.g.s.food=1
	lesson.g.s.p.pos=lesson.g.DESK
	lesson.shown_site="desk"
	lesson.action("use")
	lesson.action("first_accept")
	check(lesson.g.s.first.has("letter") and lesson.g.vault.folder=="","practice takes the real quest without a disk slot")
	lesson.action("return_save")
	await process_frame
	check(app.visible and app.page=="pause" and app.g.s==before,"practice leaves original world byte values unchanged")
	app.action("switch")
	app.action("intro")
	for i in 4: app.action("turn")
	var g=app.g
	g.s.x.pos=Vector2(60,87)
	check(g.target()[1]==g.DESK,"absent scout cannot block delivery")
	app.shown_site="desk"
	app.action("use")
	check(not g.s.first.has("letter") and app.page=="","reject distant desk")
	g.s.p.pos=g.DESK
	app.shown_site="desk"
	app.action("use")
	app.action("first_accept")
	app.queue_free()
	await process_frame
	open()
	g=app.g
	check(app.second and g.s.first.has("letter") and g.target()[1]==Vector2(46,120),"resume first mission in slot two")
	g.s.first.merge({"well":true,"cut":true,"roll":true,"chart":true,"sign":true,"rubbing":true})
	g.by_id("gate").hp=0
	g.s.p.pos=Vector2(39,100)
	g.s.ice[0]=1.0
	check(g.target()[1]==Vector2(39,107),"target opposite bank while frozen")
	g.s.ice.clear()
	check(g.target()[1]==Vector2(39,100),"thaw restores reachable bank target")
	g.s.p.pos=g.DESK
	app.show_page("first_back")
	var folder=g.vault.folder
	g.vault.folder=folder+"/missing"
	var food=g.s.food
	app.action("first_paid")
	check(g.s.first.active and g.s.food==food and g.ore()==0,"failed save rolls back reward and quest")
	g.vault.folder=folder
	app.action("first_paid")
	app.action("first_paid")
	check(not g.s.first.active and g.s.food==food+2 and g.ore()==1 and not g.s.paid,"one reward, original frost story intact")
	app.action("switch")
	check(app.g.s.world==before.world and app.g.s.food==7 and app.g.s.trust==3,"original slot persists after replay and switching")
	app.queue_free()
	await process_frame
	print("FIRST42 failures=",failures)
	quit(1 if failures else 0)
