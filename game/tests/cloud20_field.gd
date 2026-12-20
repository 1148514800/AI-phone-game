extends SceneTree
# Isolate the pre-company solo proposal. No orders or edits to actor, enemy or inventory state.
var app
var route={}
var max_distance=0.0
var last_step=""
var frames_waited=0
var requested=0
var origin=Vector2.ZERO
var started=0
var chosen=""
var live=false
var refusal=false

func _initialize():
	Engine.max_fps=60
	call_deferred("run")

func finish(ok,reason):
	print("PASS " if ok else "FAIL ",reason)
	app.ai.invalidate()
	app.queue_free()
	await process_frame
	quit(0 if ok else 1)

func log_actor(g,actor):
	var f=g.s.folk[actor]
	var pos=g.guild.actor(g.s,actor).pos
	var job=f.jobs[0] if not f.jobs.is_empty() else "rest"
	var step=job+"-"+str(f.mem.size())
	if step!=last_step:
		last_step=step
		print("t=",snapped(g.s.clock,0.1)," ",actor," job=",job," pos=",pos.snapped(Vector2(0.1,0.1))," coins=",f.coin," rations=",f.rations," bag=",f.bag," history=",f.last)
	max_distance=maxf(max_distance,pos.distance_to(origin))

func run():
	var args=OS.get_cmdline_user_args()
	live="live" in args
	refusal="decline" in args
	app=load("res://main.tscn").instantiate()
	app.snapshot_path="user://autonomy-"+Crypto.new().generate_random_bytes(12).hex_encode()
	root.add_child(app)
	var ai=app.ai
	var g=app.g
	g.s.saga.next=220.0 # This legacy test models a day before the first group contract.
	if not ai.configure(OS.get_environment("MT_TEST_URL"),OS.get_environment("MT_TEST_TOKEN")):
		return await finish(false,"Test gateway unavailable")
	var timeout=Time.get_ticks_msec()+6000
	while ai.source=="checking" and Time.get_ticks_msec()<timeout: await process_frame
	if not ai.supports_plans or ai.source!=("configured" if live else "mock"):
		return await finish(false,"Unexpected gateway handshake")
	print("Start ",ai.plan_label()," mode=",ai.mode," participants=",g.s.folk.keys()," hostiles=",g.s.monsters.size()," party=",g.s.joined)
	if g.s.folk.size()!=5 or g.s.monsters.size()<18 or g.s.joined:
		return await finish(false,"Expected intact starting world")
	app.action("begin")
	started=Time.get_ticks_msec()
	var seen=""
	while Time.get_ticks_msec()-started<45000:
		await process_frame
		if not ai.pending.is_empty():
			if seen!=ai.pending.request_id:
				requested+=1
				frames_waited=0
				seen=ai.pending.request_id
				var id=ai.pending.actor_id
				origin=g.guild.actor(g.s,id).pos
				var f=g.s.folk[id]
				route={"id":id,"start":g.s.clock,"trips":f.trips,"xp":f.xp,"revision":f.revision}
				print("t=",snapped(g.s.clock,0.1)," request=",seen," actor=",id," legal=",ai.pending.context.allowed," position=",origin)
			frames_waited+=1
		if ai.last_actor!="":
			chosen=ai.last_action
			var id=ai.last_actor
			var f=g.s.folk[id]
			print("accepted actor=",id," plan=",chosen," steps=",f.jobs," simulation frames waiting=",frames_waited," game seconds=",snapped(g.s.clock-route.start,0.001))
			print("source=",ai.source," actor origin=",f.origin," usage=",JSON.stringify(ai.last_receipt))
			if id!=route.id or f.mission!=chosen or f.revision<=route.revision or g.s.joined or frames_waited<1:
				return await finish(false,"Plan did not apply to the requested actor")
			if live:
				if ai.source!="cloud" or f.origin!="云端" or ai.last_receipt.get("request_id")!=seen:
					return await finish(false,"No matched provider receipt")
			elif ai.source!="mock" or f.origin!="模拟" or not ai.last_receipt.is_empty():
				return await finish(false,"Mock mislabelled as live")
			if refusal and chosen!="decline":
				return await finish(false,"Expected explicit refusal")
			# One accepted proposal suffices. Prevent additional billing. World logic stays live.
			ai.configure("","")
			break
		if requested>=3 and ai.pending.is_empty(): break
	if chosen=="":
		return await finish(false,"No accepted natural plan, status "+ai.status_text()+" HTTP "+str(ai.code))
	var actor=route.id
	var begin=g.s.clock
	# After the request, fast-forward simulation only. No actor state is mutated.
	Engine.time_scale=3.0
	while g.s.clock-begin<160 and Time.get_ticks_msec()-started<105000:
		await process_frame
		var f=g.s.folk[actor]
		log_actor(g,actor)
		if chosen=="decline":
			if f.mission!="decline" or f.jobs.size() or max_distance>0.2:
				return await finish(false,"Refusal overwritten by local fallback")
			if g.s.clock-begin>=25:
				var stored=g.vault.restore()
				var saved=stored.folk[actor]
				var held=saved.mission=="decline" and saved.jobs.is_empty() and saved.at>stored.clock and saved.mem.any(func(e):return e.key=="decline")
				print("Persisted 25s refusal=",held,". No completed travel claimed.")
				return await finish(refusal and held,"Mock refusal held across simulation and save" if refusal else "Provider declined, no physical trip to verify")
		elif f.trips>route.trips:
			var stored=g.vault.restore()
			var saved=stored.folk[actor]
			var facts=saved.mem.map(func(e):return e.key)
			print("Reloaded ",actor," max displacement=",snapped(max_distance,0.1)," history=",facts," known=",saved.known," tool=",saved.tool," xp=",saved.xp," trips=",saved.trips)
			var evidence=saved.trips>route.trips and saved.xp>route.xp and chosen in saved.known and "report" in facts and chosen in facts
			return await finish(evidence and max_distance>5 and not g.s.joined and f.mission==chosen,"Unprompted "+("cloud" if live else "Mock")+" choice -> route -> reward -> restored")
		elif f.lost or f.mission!=chosen:
			return await finish(false,"Journey interrupted or rerouted, no completed travel claimed")
	await finish(false,"Chosen route did not finish within the observation window")
