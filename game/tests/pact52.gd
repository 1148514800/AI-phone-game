extends SceneTree
const W=preload("res://expedition.gd")
const Plan=preload("res://intentions.gd")
func _initialize(): call_deferred("run")
func run():
	var dir="user://pact52-"+Crypto.new().generate_random_bytes(10).hex_encode()
	var g=W.new(dir)
	var s=g.s
	s.begun=true
	s.reach.seed=71
	var ai=preload("res://ai.gd").new()
	root.add_child(ai)
	ai.start_pool()
	ai.plan_resolved.connect(func(id,kind,ok):g.council.resolved(g,id,kind,ok))
	if not ai.configure("http://127.0.0.1:18151",OS.get_environment("MT_TEST_TOKEN")): quit(2);return
	while ai.source=="checking": await process_frame
	if ai.mode!="cloud": quit(2);return
	# Let the local simulation run until an invitation awaits a reply.
	for i in 4800:
		g.tick(.1,Vector2.ZERO,false)
		for id in s.sea.crew:
			var f=s.folk[id]
			var a=f.shore
			if a.offer=="" or not Plan.field(g,id): continue
			var other=a.offer
			print("proposal t=",s.clock," ",other," to ",id," scores=",Plan.rank(g,id)," review=",a.past)
			if not ai.request_plan(id,g,"","field"): continue
			while ai.flights():
				ai.pool.poll(ai,g)
				await process_frame
			print("choice=",ai.last_action," by=",ai.last_actor," reason=",ai.failure," receipt=",ai.last_receipt)
			print("result ",f.mem.back()," other ",s.folk[other].mem.back())
			var accepted=ai.last_actor==id and ai.last_action in ["agree","reserve","decline"] and a.offer==""
			for j in 250: g.tick(.1,Vector2.ZERO,false)
			print("later ",f.mem.slice(-6).map(func(e):return e.result))
			var saved=g.save() and W.new(dir).s.folk[id]==f
			print("accepted=",accepted," saved=",saved)
			ai.queue_free()
			await process_frame
			quit(int(not (accepted and saved)))
			return
	print("no outstanding invitation within 480s")
	quit(2)
