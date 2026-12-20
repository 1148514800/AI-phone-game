extends SceneTree
var app
var ai
var g
var failed=0

func _initialize():
	call_deferred("run")

func check(ok,label):
	if not ok: failed+=1
	print("PASS " if ok else "FAIL ",label)

func ask(id,msg):
	app.show_page("folk_"+id)
	app.action("exchange")
	app.fields[0].text=msg
	app.action("send_letter")

func until(condition,ms):
	var end=Time.get_ticks_msec()+ms
	while not condition.call() and Time.get_ticks_msec()<end: await process_frame
	return condition.call()

func run():
	Engine.max_fps=60
	app=load("res://main.tscn").instantiate()
	app.snapshot_path="user://concurrent-"+Crypto.new().generate_random_bytes(9).hex_encode()
	root.add_child(app)
	ai=app.ai
	g=app.g
	g.s.saga.next=20.0 # Reserve both lanes for the original slow Shi / fast chat fixture.
	ai.configure("http://127.0.0.1:"+OS.get_cmdline_user_args()[0],"mountain-local")
	check(await until(func():return ai.supports_dialog,3500),"Mock connected")
	app.action("begin")
	check(await until(func():return ai.pool.active(ai,"shi"),3500),"Autonomous plan starts")
	var start=g.s.clock
	ask("mi","你去哪？")
	check(ai.flights().size()==2,"Chat does not cancel a slower planner")
	ask("mi","为什么？")
	ask("tao","药草够吗？")
	check(ai.pool.queue.size()==2,"Same speaker serial and bounded overflow queue")
	check(await until(func():return g.s.folk.tao.dialog.size()==1,1350) and ai.pool.active(ai,"shi"),"Another traveller can answer before the slow planner")
	check(g.radio.context("mi").size()==2 and g.radio.context("mi")[1]["旅人"]=="为什么？","Follow-up arrives after the first answer")
	check(await until(func():return not g.s.folk.shi.jobs.is_empty(),3500),"Original planner completes")
	check(g.s.clock-start>2 and g.s.folk.shi.mission=="survey","Slow HTTP did not freeze the world or redirect the plan")
	for item in ai.outcomes: print("timing ",item.actor," ",item.kind," ",item.ms,"ms ",item.reason)
	ask("shi","准备去哪？")
	ask("wu","缺什么？")
	ask("tao","需要药吗？")
	app._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	check(ai.flights().is_empty() and ai.pool.queue.is_empty(),"Background cancels both lanes and unsent messages")
	ai.configure("","")
	check(ai.pool.second.token=="" and ai.token=="" and ai.outcomes.is_empty(),"Disconnect forgets both credentials and history")
	app.queue_free()
	await process_frame
	print("PASS scheduling" if not failed else "FAIL scheduling")
	quit(1 if failed else 0)
