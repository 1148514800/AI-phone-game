extends "eyes510.gd"
# Reuse the independent tester’s exact touch packets, sample the actual viewport.
# Observer thinking time is absent. A fresh world can (and should) diverge.
var tick_index=0
func snap():
	if tick_index%6==0:
		RenderingServer.force_draw(false,0)
		var pic=root.get_texture().get_image()
		var status=pic.save_jpg(out+"/frames/%06d.jpg"%[tick_index/6],.91)
		assert(status==OK)
	tick_index+=1

func start():
	out=OS.get_cmdline_user_args()[0].replace("\\","/")
	var entries=OS.get_cmdline_user_args()[1].replace("\\","/")
	root.size=Vector2i(800,450)
	Engine.max_fps=60
	var script=GDScript.new()
	script.source_code=FileAccess.get_file_as_string("res://main.gd").replace("func _notification(what):","func _notification(what):\n\tif what==NOTIFICATION_APPLICATION_FOCUS_OUT: return")
	if script.reload()!=OK: quit(2); return
	app=script.new()
	app.name="SnowGarden"
	app.snapshot_path=out+"/save"
	root.add_child(app)
	app.set_process(false)
	process_frame.connect(snap)
	await play([.3])
	var observations=[]
	while true:
		var commands=JSON.parse_string(FileAccess.get_file_as_string(entries+"/%03d.json"%seq))
		RenderingServer.force_draw(false,0)
		root.get_texture().get_image().save_jpg(out+"/%03d.jpg"%seq,.91)
		var state={"seq":seq,"seconds":tick_index/60.0,"page":app.page}
		if app.g!=null:
			var s=app.g.s
			state.merge({"clock":s.clock,"player":str(s.p.pos),"hp":s.p.hp,"skills":s.skills.duplicate(),"player_routes":s.voyages.reports.get("player",{}).duplicate(),"done":str(s.done)})
		observations.append(state)
		if not commands: break
		for cmd in commands: await play(cmd)
		seq+=1
	process_frame.disconnect(snap)
	var file=FileAccess.open(out+"/replay.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(observations,"  "))
	file.close()
	print("REPLAY ",seq," ticks ",tick_index)
	app.music.stop()
	app.breeze.stop()
	root.remove_child(app)
	app.free()
	app=null
	await create_timer(.5).timeout
	quit()
