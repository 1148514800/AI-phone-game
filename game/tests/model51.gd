extends SceneTree
# A real loopback inference server, separate from network_test's Mock.
const G=preload("res://expedition.gd")
func _initialize(): call_deferred("run")
func run():
	var success=0
	var attempts=0
	for id in G.People.R.ISLAND:
		var ai=preload("res://ai.gd").new()
		root.add_child(ai)
		var path="user://mlx51-"+Crypto.new().generate_random_bytes(12).hex_encode()
		var g=G.new(path)
		var f=g.s.folk[id]
		g.s.reach.seed=71
		g.s.begun=true
		f.at=0.0
		var start=f.actor.pos
		if not ai.configure("http://127.0.0.1:18151",OS.get_environment("MT_TEST_TOKEN")): quit(2);return
		while ai.source=="checking": await process_frame
		var ok=ai.request_plan(id,g)
		attempts+=1
		if ok:
			while ai.pending:
				ai.poll(g)
				await process_frame
		print("MLX local ",id," sent=",ok," verdict=",ai.last_action," line=",ai.last_say," reason=",ai.failure," receipt=",ai.last_receipt," jobs=",f.jobs)
		if ok and ai.last_action!="" and f.jobs:
			var chosen=f.mission
			var reached=false
			for j in 2600:
				g.tick(0.10,Vector2.ZERO,false)
				if f.mem.any(func(e):return e.key==chosen) or chosen in f.known:
					reached=true
					break
			var saved=g.save() and G.new(path).s.folk[id].mem==f.mem
			print(id," elapsed=",g.s.clock," from=",start," to=",f.actor.pos," choice=",chosen," arrived=",reached," verified reload=",saved," latest=",f.mem.slice(-3).map(func(e):return e.result))
			if reached and saved and start.distance_to(f.actor.pos)>3: success+=1
		ai.invalidate()
		ai.queue_free()
		await process_frame
	print("MLX local real inference completed routes=",success," / ",attempts)
	quit(int(success!=attempts))
