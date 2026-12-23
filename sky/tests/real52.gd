extends SceneTree
# Loopback only. Separate from the recorded playthrough.
var app
var failures=0
func check(ok,line):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",line)

func _initialize(): call_deferred("run")
func request(key):
	app.do_action(key)
	var limit=Time.get_ticks_msec()+12000
	while app.ai.flights() and Time.get_ticks_msec()<limit: await process_frame
	print("RECEIPT ",app.ai.last_receipt," reason=",app.ai.failure," status=",app.talk_log)
	await process_frame

func run():
	app=preload("res://main.gd").new()
	app.slot="user://mlx52-"+Crypto.new().generate_random_bytes(6).hex_encode()
	root.add_child(app)
	await process_frame
	var ai=app.ai
	var g=app.g
	var s=g.s
	var actor=s.folk.lian
	var initial=g.society.wealth(g)
	if not app.link.begin(ai,"http://127.0.0.1:18151",OS.get_environment("MT_TEST_TOKEN"),false):
		quit(2);return
	while ai.source=="checking": await process_frame
	check(ai.mode=="cloud" and ai.model_name.contains("MLX"),"real local MLX via gateway")
	if ai.mode!="cloud": quit(2);return
	app.do_action("back")
	app.do_action("talk")
	check(app.person=="lian","3D nearest companion")
	app.fields[0].text="你还记得港口的那封家书吗？"
	await request("send")
	check(ai.last_actor=="lian" and ai.last_action=="talk","memory conversation")
	await request("trade")
	check(ai.last_action=="ration" and actor.rations==1 and s.food==4 and s.reach.credit==2 and actor.study.credit==1 and g.society.wealth(g)==initial,"real traded resources")
	await request("invite")
	if ai.last_action=="suggest": app.do_action("accept")
	check(ai.last_action in ["sail_with","suggest"] and g.party.id(g)=="lian","real proposal or acceptance, party formed")
	app.do_action("back")
	app.do_action("go:cache")
	var last=s.clock
	while s.clock-last<17.0:
		if g.enemy(s.p.pos,7)!=null and s.p.cast<=0 and s.energy>=26: app.do_action("magic")
		if g.enemy(s.p.pos,2)!=null: app.do_action("sword")
		await process_frame
		if app.session.site()=="cache" and g.by_id("reef_eel").hp==0: break
	app.do_action("read")
	check(actor.shore.uses>0 and s.sea.archive and actor.xp>=1,"combat, tide, rescue and XP")
	app.do_action("go:pool")
	while s.clock-last<28.0 and app.session.site()!="pool": await process_frame
	app.do_action("mail")
	app.proof()
	print("RECEIPTS ",ai.outcomes)
	var restored=app.session.World.new(app.slot)
	check(restored.s.done.has("sea_mail") and restored.s.folk.lian.mem==actor.mem and g.society.wealth(restored)==initial,"restored ledger, memories and letter")
	app.queue_free()
	await process_frame
	await process_frame
	print("REAL52 failures=",failures)
	quit(int(failures>0))
