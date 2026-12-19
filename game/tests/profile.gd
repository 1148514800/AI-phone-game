extends SceneTree
# Wall-clock desktop profile only. No fixed FPS or movie writer.
var samples=[]
var pausing=false

func _initialize():
	Engine.max_fps=60
	call_deferred("profile")

func profile():
	var app=load("res://main.tscn").instantiate()
	app.snapshot_path="user://bench-"+Crypto.new().generate_random_bytes(10).hex_encode()
	root.add_child(app)
	app.action("begin")
	var g=app.g
	var s=g.s
	s.p.pos=g.CAMP
	g.meet(true,35)
	s.skills=["fire","gale","bolt"]
	s.p.pos=Vector2(56,78)
	s.x.pos=Vector2(57,79)
	s.monsters.clear()
	# Hold the encounter constant even after several bursts.
	for i in 6:
		var pos=Vector2(51+i*2,78+(2 if i%2==1 else -2))
		s.monsters.append(g.make_enemy("bench"+str(i),pos,i%2==1,10000,i==0))
	var prev=Time.get_ticks_usec()
	var spells=0
	var peak=0
	for frame in 960:
		await process_frame
		var now=Time.get_ticks_usec()
		if frame>=60: samples.append((now-prev)/1000.0)
		prev=now
		s.p.hp=100
		s.x.hp=82
		s.energy=100
		if frame%30==0 and g.spell(s.skills[spells%3]): spells+=1
		peak=maxi(peak,s.effects.size())
	samples.sort()
	var mean=samples.reduce(func(a,b): return a+b,0.0)/samples.size()
	print("Windows rendered 6 enemies + companion / ",root.get_visible_rect().size," 60fps cap. Spells=",spells," peak FX=",peak)
	print("n=",samples.size()," mean_ms=%.2f median_ms=%.2f p95_ms=%.2f p99_ms=%.2f worst_ms=%.2f effective_fps=%.2f"%[mean,samples[449],samples[854],samples[890],samples[-1],1000/mean])
	app.queue_free()
	await process_frame
	await create_timer(0.2).timeout
	var ok=samples[854]<33.34 and spells>=6 and peak>1
	print("PASS desktop frame sample" if ok else "FAIL sample")
	quit(0 if ok else 1)
