extends "res://tests/play55.gd"
# Real-time presentation pacing on an existing save. Fixed locations, no injected enemies.
const SPOTS={"valley":Vector2(39,120),"hall":Vector2(99,111),"forest":Vector2(99,90),"sea":Vector2(185,91)}
func report(values):
	values.sort()
	if values.is_empty(): return {}
	var count=values.size()
	var total=values.reduce(func(a,b): return a+b)
	return {"frames":count,"fps":count*1000/total,"ms":total/count,"p95":values[int(count*.95)],"p99":values[int(count*.99)],"max":values[-1],"over50":values.filter(func(v):return v>50).size()}
var last_draw=-1
var fallback_frames=0
# The remote Windows desktop can suppress presentation for an occluded test
# window. Only request an offscreen render if no frame was drawn between ticks.
func check_render():
	var drawn=Engine.get_frames_drawn()
	if drawn==last_draw:
		fallback_frames+=1
		RenderingServer.force_draw(false,0.0)
	last_draw=Engine.get_frames_drawn()

func run():
	process_frame.connect(check_render,CONNECT_DEFERRED)
	var args=OS.get_cmdline_user_args()
	out=args[0]
	assert(not DirAccess.dir_exists_absolute(out))
	DirAccess.make_dir_recursive_absolute(out)
	var log_=FileAccess.open(out+"/paced.jsonl",FileAccess.WRITE)
	for mode in [0,1,2]:
		for scene in SPOTS:
			seed(574)
			app=capture_script().new()
			app.snapshot_path=out+"/"+scene+str(mode)
			DirAccess.make_dir_recursive_absolute(app.snapshot_path)
			DirAccess.copy_absolute(args[1],app.snapshot_path+"/000000000001.sav")
			root.add_child(app)
			app.set_display(mode,false)
			var g=app.g
			g.s.p.pos=SPOTS[scene]
			app.show_page("")
			for i in 10: await RenderingServer.frame_post_draw
			var timings=[]
			var save_frames=[]
			var offscreen=fallback_frames
			var begin=Time.get_ticks_usec()
			var stamp=begin
			var start_game=g.s.clock
			var seq=g.vault.seq
			var draws=0.0
			while stamp-begin<8500000:
				await RenderingServer.frame_post_draw
				var now=Time.get_ticks_usec()
				var frame=(now-stamp)*.001
				timings.append(frame)
				if seq!=g.vault.seq:
					save_frames.append(frame)
					seq=g.vault.seq
				draws+=Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
				stamp=now
			var data={"scene":scene,"mode":mode,"page":app.page,"elapsed":(stamp-begin)*.000001,
				"sim":g.s.clock-start_game,"fallback_frames":fallback_frames-offscreen,"timing":report(timings),"saved_frames":report(save_frames),
				"draw":draws/timings.size(),"heap":OS.get_static_memory_usage()}
			print(data)
			log_.store_line(JSON.stringify(data))
			log_.flush()
			app.music.stop()
			app.breeze.stop()
			app.free()
			await create_timer(.35).timeout
	log_.close()
	quit()
