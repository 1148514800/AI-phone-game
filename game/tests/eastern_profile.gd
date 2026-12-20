extends SceneTree
# Sample the full scene at three locations, including AI, drawing and HUD.
func _initialize():
	Engine.max_fps=60
	call_deferred("profile")

func profile():
	var app=load("res://main.tscn").instantiate()
	app.snapshot_path="user://east-perf-"+Crypto.new().generate_random_bytes(10).hex_encode()
	root.add_child(app)
	app.action("begin_east")
	var g=app.g
	var ok=true
	for id in ["hall","mill","bell"]:
		g.s.p.pos=g.reach.SITES[id][0]
		g.s.p.hp=100
		var samples=[]
		var then=Time.get_ticks_usec()
		for frame in 350:
			await process_frame
			var now=Time.get_ticks_usec()
			if frame>=50: samples.append((now-then)/1000.0)
			then=now
			g.s.p.hp=100
			if frame%50==0 and g.enemy(g.s.p.pos,7)!=null: g.spell("fire")
		samples.sort()
		print("East desktop 1280x720 ",id," n=300 p50_ms=",samples[149]," p95_ms=",samples[284]," p99_ms=",samples[296]," max_ms=",samples[-1])
		ok=ok and samples[284]<33.34 and app.page==""
	app.queue_free()
	await process_frame
	await create_timer(.2).timeout
	print("PASS eastern frame sample" if ok else "FAIL eastern frame sample")
	quit(int(not ok))
