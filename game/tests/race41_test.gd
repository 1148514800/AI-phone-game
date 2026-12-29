extends SceneTree
# tools/race41.py runs the local HTTP fault server and independently counts POSTs.
const World=preload("res://expedition.gd")
var app
var ai
var pool
var work
var failures=0
var resolved=[]
var replies=[]

func _initialize():
	call_deferred("run")

func check(ok,label):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",label)
	return ok

func until(condition):
	var end=Time.get_ticks_msec()+4000
	while not condition.call() and Time.get_ticks_msec()<end: await process_frame
	return condition.call()

func answered():
	return await until(func():return ai.candidate!=null)

func both(tag):
	return FileAccess.file_exists(work.path_join(tag+"-shi")) and FileAccess.file_exists(work.path_join(tag+"-mi"))

func release(tag):
	var marker=FileAccess.open(work.path_join(tag+"-release"),FileAccess.WRITE)
	marker.close()

func finish():
	app.queue_free()
	await process_frame
	print("RACE41 failures=",failures)
	quit(1 if failures else 0)

func orphaned():
	# Exercise the safety net without switch_journey's explicit invalidation.
	var g=app.g
	check(ai.request(g,"守住这里") and await answered() and ai.valid(g,ai.candidate),"Legacy reply valid before reload")
	var restored=World.new(app.snapshot_path)
	var before=restored.s.duplicate(true)
	check(restored.s.world==g.s.world and restored.s.plan==g.s.plan
		and ai.invalid_reason(restored,ai.candidate)=="world_changed" and ai.poll(restored)=="world_changed"
		and restored.s==before and not replies,"Identical slot and plan cannot inherit a cached order")
	check(pool.ask(ai,g,"shi","orphan/路线")=="sent" and pool.ask(ai,g,"mi","orphan/路线")=="sent"
		and pool.ask(ai,g,"wu","orphan/排队")=="queued","Two HTTP flights and a waiting message")
	check(await until(func():return ai.candidate!=null and pool.second.candidate!=null)
		and ai.valid(g,ai.candidate) and pool.second.valid(g,pool.second.candidate),"Both original dialogue offers valid")
	pool.poll(ai,restored)
	check(not ai.flights() and not pool.queue and not replies and not resolved and restored.s==before
		and ai.outcomes.slice(-2).all(func(e):return e.reason=="world_changed"),
		"Reload drops both replies and queued text without signalling the new council")

func reloads():
	for i in 6:
		var old=app.g
		var plan=old.s.plan
		if not check(ai.request(old,"守住这里") and await answered() and ai.valid(old,ai.candidate)
			and ai.candidate.action=="hold","Round %d old order arrived"%i): return
		var reply=ai.candidate
		app.switch_journey()
		var other=app.g.s.world!=old.s.world and not ai.flights() and ai.candidate==null
		app.switch_journey()
		var g=app.g
		if not check(other and g!=old and g.s.world==old.s.world and g.s.plan==plan
			and ai.request(g,"跟我走"),"Round %d switch away, reload and send"%i): return
		var fresh=ai.pending.request_id
		# Replay bytes captured from the actual earlier HTTP callback, both
		# before and after the new response. No manufactured valid offer.
		var bytes=JSON.stringify(reply).to_utf8_buffer()
		ai.receive(HTTPRequest.RESULT_SUCCESS,200,[],bytes,reply.request_id)
		if not check(ai.candidate==null and reply.request_id!=fresh and reply.save_epoch!=ai.pending.save_epoch
			and await answered() and ai.valid(g,ai.candidate) and ai.candidate.action=="follow",
			"Round %d stale callback cannot claim the new flight"%i): return
		ai.receive(HTTPRequest.RESULT_SUCCESS,200,[],bytes,reply.request_id)
		var count=replies.size()
		if i%2:
			check(g.order("retreat") and ai.poll(g)=="plan_changed" and g.s.mode=="retreat"
				and ai.outcomes.back().id==fresh,"Round %d newer local order wins"%i)
		else:
			ai.poll(g)
			check(ai.last_request_id==fresh and ai.last_action=="follow" and g.s.mode=="follow",
				"Round %d new HTTP order wins"%i)
		ai.poll(g)
		check(g.s.plan==plan+1 and replies.size()==count+1 and not ai.flights(),"Round %d exactly one resolution"%i)

const FIRST=["shi","mi","wu","tao","xia"]

func load_pool(tag):
	var g=app.g
	var actors=FIRST
	var sent=[]
	for id in actors: sent.append(pool.ask(ai,g,id,tag+"/你有什么打算？"))
	check(sent==["sent","sent","queued","queued","queued"] and await until(func():return both(tag)),
		tag+" both lanes received by server and three queued")

func background():
	var count=replies.size()
	var start=resolved.size()
	await load_pool("background")
	app.show_page("")
	app._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	app._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	check(app.paused and not ai.flights() and not pool.queue and resolved.size()==start+2
		and resolved.slice(start).all(func(e):return not e[2]),"Background releases each lane once and drops queued messages")
	var saved=app.g.s.duplicate(true)
	release("background")
	check(await until(func():return both("done")),"Both cancelled server handlers finished during pause")
	app._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	app._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	pool.poll(ai,app.g)
	check(not app.paused and app.page=="pause" and app.g.s==saved and replies.size()==count
		and resolved.size()==start+2,"Foreground retains the paused save and no late delivery")

func stress():
	var start=resolved.size()
	await load_pool("load")
	var busy=0
	for i in 5000:
		if pool.ask(ai,app.g,"shi","load/重复")=="busy": busy+=1
	check(busy==5000 and pool.queue.size()==3 and ai.flights().size()==2,
		"5000 excess requests bounded while both actors held")
	release("load")
	var end=Time.get_ticks_msec()+4000
	while (ai.flights() or pool.queue) and Time.get_ticks_msec()<end:
		await process_frame
		pool.poll(ai,app.g)
	var events=resolved.slice(start)
	check(events.size()==5 and FIRST.all(func(id):return events.has([id,"chat",true]))
		and not ai.flights() and not pool.queue,"Five travellers answered once each after saturation")

	# Saturation still means two running plus three queued. The four
	# additional travellers need their own wave with distinct receipts.
	var sent=[]
	for id in ai.CAST:
		if id not in FIRST: sent.append(pool.ask(ai,app.g,id,"island/你有什么打算？"))
	check(sent==["sent","sent","queued","queued"],"Island wave after saturation")
	end=Time.get_ticks_msec()+4000
	while (ai.flights() or pool.queue) and Time.get_ticks_msec()<end:
		await process_frame
		pool.poll(ai,app.g)
	events=resolved.slice(start)
	check(events.size()==9 and ai.CAST.keys().all(func(id):return events.count([id,"chat",true])==1)
		and not ai.flights() and not pool.queue,"Nine travellers each resolved once")

func faults():
	var g=app.g
	var plan=g.s.plan
	var began=Time.get_ticks_msec()
	var frames=0
	check(ai.request(g,"slow/守住这里"),"Slow request dispatched")
	while ai.candidate==null and Time.get_ticks_msec()-began<4000:
		await process_frame
		frames+=1
		if frames==4: check(g.order("retreat") and g.save(),"Local order persists during slow transfer")
	var elapsed=Time.get_ticks_msec()-began
	check(ai.code==200 and elapsed>=1040 and frames>4 and ai.poll(g)=="plan_changed" and g.s.plan==plan+1
		and g.s.mode=="retreat" and World.new(app.snapshot_path).s.plan==plan+1,
		"Slow reply cannot roll back save (%d ms, %d frames)"%[elapsed,frames])
	check(ai.request(g,"drop/断线") and await answered() and ai.poll(g)=="network" and ai.source=="fallback"
		and g.s.plan==plan+1 and not ai.flights(),"Socket closed after POST preserves the current order")
	check(ai.request(g,"跟我走") and await answered(),"Explicit retry reaches recovered service")
	ai.poll(g)
	check(g.s.plan==plan+2 and g.s.mode=="follow" and ai.source=="mock" and ai.failure=="",
		"Recovered service applies only the new order")

func run():
	Engine.max_fps=60
	var args=OS.get_cmdline_user_args()
	work=args[1]
	app=load("res://main.tscn").instantiate()
	app.snapshot_path=work.path_join("journey")
	root.add_child(app)
	ai=app.ai
	pool=ai.pool
	ai.reply.connect(func(msg):replies.append(msg))
	ai.plan_resolved.connect(func(id,kind,ok):resolved.append([id,kind,ok]))
	app.action("begin")
	app.show_page("pause")
	app.g.s.p.pos=app.g.CAMP
	check(app.g.meet(true,35) and app.g.save(),"Isolated paired journey persisted")
	check(ai.configure("http://127.0.0.1:"+args[0],"mountain-local") and await until(func():return ai.supports_dialog),
		"Loopback mock handshake")
	for scenario in [orphaned,reloads,background,stress,faults]:
		if failures: break
		await scenario.call()
	await finish()
