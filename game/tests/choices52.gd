extends SceneTree
const W=preload("res://expedition.gd")
const P=preload("res://intentions.gd")
func _initialize(): call_deferred("run")
func run():
	var real="model" in OS.get_cmdline_user_args()
	var path="user://choices52-"+Crypto.new().generate_random_bytes(8).hex_encode()
	var g=W.new(path)
	var s=g.s
	s.begun=true
	s.reach.seed=71
	var counts={}
	var money=g.society.wealth(g)
	var home=g.People.shell_total(s)
	var ai=preload("res://ai.gd").new()
	root.add_child(ai)
	if real:
		ai.start_pool()
		ai.plan_resolved.connect(func(id,kind,ok):g.council.resolved(g,id,kind,ok))
		if not ai.configure("http://127.0.0.1:18151",OS.get_environment("MT_TEST_TOKEN")): quit(2);return
		while ai.source=="checking": await process_frame
		if ai.mode!="cloud" or not ai.model_name.contains("MLX"): quit(2);return
	g.sea.folk.news(s,"北灯熄灭，渡口等着下一艘盐船",true)
	var got=0
	for id in s.sea.crew:
		var f=s.folk[id]
		f.shore.review=0.0
		var scores=P.rank(g,id)
		var predicted=P.favorite(scores)
		print("dispatch ",id," ",P.context(g,id,"field").status["刚收到的潮报"])
		if real:
			var deadline=Time.get_ticks_msec()+19000
			while not ai.ready_for_plan() and Time.get_ticks_msec()<deadline: await create_timer(.1).timeout
			if ai.request_plan(id,g,"","field"):
				while ai.flights():
					ai.pool.poll(ai,g)
					await process_frame
				print("model ",id," ",ai.last_actor," ",ai.last_action," reason=",ai.failure," receipt=",ai.last_receipt)
				if ai.last_actor==id and f.shore.aim!="": got+=1
		if f.shore.aim=="":
			g.sea.folk.decide(g,id)
			print("LOCAL ",id)
		counts[f.shore.aim]=true
		print(id," motive=",P.R.PEOPLE[id][2]," scores=",scores," preference=",predicted," choice=",f.shore.aim," why=",f.shore.why," stops=",[f.shore.dest]+f.shore.steps)
	for i in 1030: g.tick(.1,Vector2.ZERO,false)
	var ok=g.save()
	var restored=W.new(path)
	var visits=0
	for id in s.sea.crew:
		var f=s.folk[id]
		print(id," visits=",f.shore.visits," lessons=",f.shore.past," active=",f.shore.aim," work=",f.jobs," position=",f.actor.pos)
		if f.shore.visits>0 and f.mem==restored.s.folk[id].mem: visits+=1
	print("real_selected=",got," distinct=",counts.size()," moved_and_restored=",visits," teaching=",s.sea.lessons," deliveries=",s.sea.ships)
	ok=ok and (not real or got==4) and money==g.society.wealth(g) and home==g.People.shell_total(s) and counts.size()>=2 and visits==4
	ai.queue_free()
	await process_frame
	quit(int(not ok))
