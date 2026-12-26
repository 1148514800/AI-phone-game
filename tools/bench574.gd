extends SceneTree
# Fixed simulation delta, uncapped wall-clock throughput. Do not time readbacks.
func _initialize(): call_deferred("run")
func dist(values):
	values.sort()
	return [snappedf(float(values.reduce(func(a,b):return a+b))/values.size(),0.001),values[values.size()/2],values[int(values.size()*.95)],values[int(values.size()*.99)],values[-1]]
func run():
	var args=OS.get_cmdline_user_args()
	var folder=args[0]
	assert(not DirAccess.dir_exists_absolute(folder))
	var saves=folder+"/saves"
	DirAccess.make_dir_recursive_absolute(saves)
	DirAccess.copy_absolute(args[1],saves+"/000000000001.sav")
	var output=FileAccess.open(folder+"/frames.jsonl",FileAccess.WRITE)
	var script=GDScript.new()
	script.source_code=FileAccess.get_file_as_string("res://main.gd").replace("func _notification(what):","func _notification(what):\n\tif what==NOTIFICATION_APPLICATION_FOCUS_OUT: return")
	assert(script.reload()==OK)
	seed(574)
	var start=Time.get_ticks_usec()
	var app=script.new()
	app.snapshot_path=saves
	root.add_child(app)
	var g=app.g
	assert(g.vault.seq>0 and not g.vault.damaged)
	var vp=root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp,true)
	await RenderingServer.frame_post_draw
	var intro={"init_first_frame_ms":(Time.get_ticks_usec()-start)*.001,"startup_ms":Time.get_ticks_msec(),"gpu":RenderingServer.get_video_adapter_name(),"cpu":OS.get_processor_name(),"size":str(root.size)}
	print(intro)
	output.store_line(JSON.stringify(intro))
	var scenes={"pause":Vector2(39,120),"valley":Vector2(39,120),"hall":Vector2(99,111),"forest":Vector2(99,90),"sea":Vector2(153,117)}
	for place in scenes:
		app.show_page("pause" if place=="pause" else "")
		g.s.p.pos=scenes[place]
		app.land.update_camera()
		for i in 100: await RenderingServer.frame_post_draw
		var frame=[]
		var draw=[]
		var objects=[]
		var gpu=[]
		var cpu=[]
		var peak=0
		var slow=0
		var stalls=0
		var begin=g.vault.seq
		var last=Time.get_ticks_usec()
		for i in 600:
			await RenderingServer.frame_post_draw
			var t=Time.get_ticks_usec()
			var ms=(t-last)*.001
			last=t
			frame.append(ms)
			if ms>16.667: slow+=1
			if ms>33.334: stalls+=1
			draw.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
			objects.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)))
			cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(vp))
			gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
			peak=maxi(peak,OS.get_static_memory_usage())
		var row={"scene":place,"page":app.page,"ms":dist(frame),"over16":slow,"over33":stalls,"draw":dist(draw),"objects":dist(objects),"gpu":dist(gpu),"cpu":dist(cpu),"heap":peak,"texture":Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED),"saves":g.vault.seq-begin,"nodes":get_node_count(),"pos":str(g.s.p.pos)}
		print(row)
		output.store_line(JSON.stringify(row))
		output.flush()
		for i in 36:
			if place in ["valley","forest"] and i==3: app.action("fire")
			for j in 4: await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg(folder+"/%s_%02d.jpg"%[place,i],0.96)
	output.close()
	app.music.stop()
	app.breeze.stop()
	app.free()
	# --fixed-fps runs timers faster than the audio mixer. Drain on wall time.
	var cleanup=Time.get_ticks_msec()+900
	while Time.get_ticks_msec()<cleanup:
		OS.delay_msec(10)
		await process_frame
	quit()
