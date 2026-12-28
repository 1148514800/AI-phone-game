extends "res://tests/play55.gd"
func run():
	var args=OS.get_cmdline_user_args()
	out=args[0]
	var capture=args[1]=="record"
	var log=FileAccess.open(out+"/stats.csv",FileAccess.WRITE)
	log.store_line("frame,total_us,network_intro,simulation,steps,save,encode,validate,compare,wait_io,record,draw_calls")
	app=capture_script().new()
	app.snapshot_path=out+"/save"
	root.size=Vector2i(960,540)
	root.add_child(app)
	for i in 6: await process_frame
	Engine.max_fps=60
	var stamp=Time.get_ticks_usec()
	var rows=[[1,"close"],[3,153,567,64,0],[2,153,567,0,-64],[2,153,567,-64,0],[1,"fire"],[2,153,567,0,64],[1,"dash"],[1,"map"],[1,"close"]]
	var step=0
	for i in 3600:
		frames=i/2
		if frames>=until:
			released()
			apply(rows[step])
			step=1 if step==rows.size()-1 else step+1
		var cost=Time.get_ticks_usec()
		if capture and i%10==0: root.get_texture().get_image().save_jpg(out+"/%d.jpg"%i,.88)
		cost=Time.get_ticks_usec()-cost
		await process_frame
		var now=Time.get_ticks_usec()
		log.store_line(",".join([i,now-stamp]+app.trace59+app.g.vault.timings+[cost,Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)]))
		app.trace59.fill(0)
		app.g.vault.timings.fill(0)
		stamp=now
	print("END ",app.g.s.clock," ",app.g.vault.seq)
	log.close()
	app.ai.invalidate()
	app.music.stop()
	app.breeze.stop()
	root.remove_child(app)
	app.free()
	await create_timer(.4).timeout
	quit()
