extends SceneTree
# Isolated HTTP and lifecycle fixture. This does not count as a real decision or a journey.
const AI=preload("res://ai.gd")

class Fixture:
	var s={"world":"mock-state"}
	var revision=3
	var consent=true
	var selected="弥朔"
	var history=[]
	var accept=true
	func plan_context(id,kind,message):
		var offers={"aid":"和"+selected+"一起退回火塘","trade":"去柜台换药"}
		if kind=="chat": offers={"talk":"仅回答，保留路线","aid":"和"+selected+"一起退回火塘"}
		if not consent: return {}
		return {"name":AI.CAST[id],"revision":revision,"traits":"看重承诺","goal":"去找同路人",
			"options":offers,"memories":["听说西桥很滑"],"status":{"ally":selected,"asked":message!="","conversation":[{"来源":"模拟","旅人":"刚刚"},{"来源":"本地","旅人":"offline"},{"来源":"云端","旅人":"cloud"}]}}
	func accept_plan(id,action,say,source,kind):
		if not accept: return false
		history.append([id,action,source,kind,say])
		return true

var failures=0
var ai=AI.new()
var g=Fixture.new()
var results=[]
var replies=[]

func _initialize():
	call_deferred("run")

func check(ok,label):
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures+=1

func wait_reply():
	var until=Time.get_ticks_msec()+4000
	while ai.candidate==null and not ai.pending.is_empty() and Time.get_ticks_msec()<until:
		await process_frame
	return ai.candidate

func verify_connection():
	var until=Time.get_ticks_msec()+5400
	while ai.source=="checking" and Time.get_ticks_msec()<until:
		await process_frame
	return ai.source=="mock" and ai.supports_dialog

func finish():
	ai.invalidate()
	ai.queue_free()
	await process_frame
	print("Cloud21 guard failures=",failures)
	quit(int(failures>0))

func council(url):
	# Exercise the actual council separately. This regression advances game time and
	# skips the wall-clock wait between Mock requests. It is not a live comparison.
	var world=preload("res://expedition.gd").new("user://mock21-"+Crypto.new().generate_random_bytes(8).hex_encode())
	# This fixture fast-forwards four game seconds between HTTP results.
	# Keep its ten individual planning turns separate from time-limited group replies.
	world.s.saga.next=250.0
	if not ai.configure(url,"mountain-local") or not await verify_connection():
		check(false,"Council cannot connect to loopback")
		return
	var callback=func(id,kind,ok):world.council.resolved(world,id,kind,ok)
	ai.plan_resolved.connect(callback)
	# Bind the same departure hook as main.gd. Otherwise world.tick() always
	# chooses locally, leaving only mid-trip field interventions under test.
	world.plan_request=func(id):return world.council.dispatch(world,ai,id)
	var selected=[]
	for i in 10:
		ai.next_auto=0
		for j in 250:
			if not ai.pending.is_empty() or world.council.dispatch(world,ai): break
			world.tick(0.04,Vector2.ZERO,false)
		if ai.pending.is_empty():
			for j in 150: world.tick(0.04,Vector2.ZERO,false)
			continue
		var id=ai.pending.actor_id
		var kind=ai.pending.context.kind
		await wait_reply()
		ai.poll(world)
		if results.back()==[id,kind,true]:
			selected.append(id)
		for j in 100: world.tick(0.04,Vector2.ZERO,false)
		if AI.CAST.keys().all(func(actor):return actor in selected): break
	world.plan_request=Callable()
	print("Accelerated Mock council turns=",selected)
	check(AI.CAST.keys().all(func(id):return id in selected),"Each traveller gets a successful automatic turn in the real council")
	for id in AI.CAST:
		var f=world.s.folk[id]
		var jobs=f.jobs.duplicate()
		var before=f.mission
		if not ai.request_plan(id,world,"今天打算去哪？"):
			check(false,"Cannot ask "+id)
			continue
		await wait_reply()
		ai.poll(world)
		var saved=world.vault.restore()
		var ok=results.back()==[id,"chat",true] and f.jobs==jobs and f.mission==before
		check(ok and saved.folk[id].dialog.back().who=="模拟" and saved.folk[id].dialog.back().text==ai.last_say,
			"Real world retains "+id+"'s plan and saves the simulated answer")
	ai.plan_resolved.disconnect(callback)
	ai.configure("","")

func run():
	root.add_child(ai)
	ai.plan_resolved.connect(func(id,kind,ok):results.append([id,kind,ok]))
	ai.reply.connect(func(words):replies.append(words))
	var port=int(OS.get_cmdline_user_args()[0])
	var url="http://127.0.0.1:"+str(port)
	var code=url+"/v1   mountain-local"
	check(not ai.configure("","mountain-local"),"A token alone cannot choose a destination")
	check(not ai.configure("","https://example.invalid?token=sample test-only"),"No token in query string")
	check(not ai.configure("","example.invalid sk-fake"),"Refuse provider-like keys")
	check(not ai.configure("","http://example.invalid test-only"),"Cleartext is restricted to loopback")
	check(ai.configure("",code) and await verify_connection() and ai.url==url,"One-paste mobile setup and capability discovery")
	if failures: return await finish()
	var basic="我应该如何准备？"
	for id in AI.CAST:
		var before=g.history.size()
		check(ai.request_plan(id,g,basic),"Start natural-language request for "+id)
		check(ai.pending.context.status.conversation==[{"来源":"模拟","旅人":"刚刚"}],"No local or cloud messages leaked to mock")
		check(ai.pending.context.kind=="chat" and ai.pending.context.message==basic,"Binding dialogue kind and message")
		var bound=ai.pending.request_id
		check(not ai.request_plan("xia",g,basic) and ai.pending.request_id==bound,"No concurrent conversation")
		await wait_reply()
		check(g.history.size()==before,"No action before main-loop poll")
		ai.poll(g)
		check(g.history.size()==before+1 and g.history.back()[0]==id and g.history.back()[1]=="talk" and
				ai.last_actor==id and ai.last_kind=="chat" and ai.last_request_id==bound and
				g.history.back()[4]==ai.last_say and ai.last_receipt.is_empty() and results.back()==[id,"chat",true],
				"Mock speech-only answer delivered once to "+id)
	check(replies.is_empty(),"Journey success belongs to the speaking actor")
	check(not ai.request_plan("shi",g,"mountain-local"),"Never transmit the game token as dialogue")
	check(ai.request_plan("shi",g,"","field") and not ai.ready_for_plan(),"Field choice starts a global throttle")
	var prior=ai.pending.request_id
	var count=results.size()
	check(ai.request_plan("tao",g,basic) and ai.pending.request_id!=prior,"Player dialogue supersedes automatic request")
	check(results.size()==count+1 and results.back()==["shi","field",false],"Cancelled field request releases exactly one actor")
	await wait_reply()
	ai.poll(g)
	check(results.size()==count+2 and results.back()==["tao","chat",true] and ai.last_actor=="tao","Late reply cannot replace chat")
	check(not ai.request_plan("wu",g) and ai.next_auto>Time.get_ticks_msec(),"Manual dialogue did not erase throttle")
	ai.next_auto=0
	check(ai.request_plan("wu",g,"","field"),"Dispatch an interruption for Wu")
	await wait_reply()
	ai.poll(g)
	check(ai.last_kind=="field" and results.back()==["wu","field",true] and g.history.back()[3]=="field","Field response and result routed together")
	ai.next_auto=0
	ai.request_plan("mi",g,"","field")
	var r=await wait_reply()
	check(r is Dictionary and ai.valid(g,r),"Original field offer valid")
	if failures: return await finish()
	var spoof=r.duplicate(true)
	spoof.action="aid"
	check(ai.valid(g,spoof),"Second legal action still available")
	g.selected="石遥"
	check(not ai.valid(g,spoof),"Different ally invalidates old coordination")
	g.revision+=1
	var calls=g.history.size()
	ai.poll(g)
	check(results.back()==["mi","field",false] and calls==g.history.size(),"Actor revision mismatch has no side effects")
	check(ai.request_plan("tao",g,basic),"Player enquiry during cooldown")
	await wait_reply()
	g.consent=false
	ai.poll(g)
	check(results.back()==["tao","chat",false] and replies.size()==1 and calls==g.history.size(),"Dialogue target gone before response")
	g.consent=true
	ai.request_plan("wu",g,basic)
	await wait_reply()
	g.accept=false
	ai.poll(g)
	check(results.back()==["wu","chat",false] and calls==g.history.size(),"A failed local transaction never confirms the choice")
	g.accept=true
	ai.request_plan("shi",g,basic)
	var old=ai.pending.request_id
	ai.receive(HTTPRequest.RESULT_CANT_CONNECT,0,[],PackedByteArray(),old)
	ai.poll(g)
	check(ai.source=="fallback" and not ai.ready_for_plan() and ai.mode=="mock" and results.back()==["shi","chat",false],"Transport interruption preserves configured mode, not an accepted plan")
	check(ai.request_plan("shi",g,basic),"Manual retry after link interruption")
	await wait_reply()
	ai.poll(g)
	check(ai.source=="mock" and ai.failure=="" and results.back()==["shi","chat",true],"Service recovery after failed response")
	ai.supports_dialog=false
	ai.next_auto=0
	check(not ai.request_plan("mi",g,basic) and not ai.request_plan("shi",g,"","field"),"Old gateways never receive unsupported kinds")
	check(ai.request_plan("shi",g) and not ai.pending.context.has("kind"),"Legacy journey request shape preserved")
	ai.configure("","")
	check(ai.token=="" and not ai.supports_dialog and results.back()==["shi","plan",false],"Disconnect forgets transient credential and releases wait")
	await council(url)
	await finish()
