extends SceneTree
# Interactive desktop touch recorder. No world reads, waypoints, or gameplay calls.
# Feed lines of [seconds, x, y, drag_x, drag_y, optional_second_x, second_y].
# Stop at a rendered frame between batches so an operator can review the view.

var folder=ProjectSettings.globalize_path("user://")
var frame=0
var log_file
var replay=false

func _initialize(): call_deferred("run")

func touch(index,x,y,down):
	var event=InputEventScreenTouch.new()
	event.index=index
	event.position=Vector2(x,y)
	event.pressed=down
	root.push_input(event,true)

func run():
	var app=preload("res://main.gd").new()
	app.slot="user://take-"+Crypto.new().generate_random_bytes(10).hex_encode()
	var bench="bench" in OS.get_cmdline_user_args()
	app.recording=not bench
	root.add_child(app)
	replay=bench or "replay" in OS.get_cmdline_user_args()
	if not replay: log_file=FileAccess.open(folder+"touches.ndjson",FileAccess.WRITE)
	await process_frame
	await process_frame
	while true:
		var batch=[]
		if replay:
			for row in FileAccess.get_file_as_string("res://tests/demo.ndjson").split("\n",false):
				batch.append(JSON.parse_string(row))
				if bench and "quick" in OS.get_cmdline_user_args() and batch.size()>=38: break
		else:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(folder+"view.png")
			print("VIEW ",frame)
			while not FileAccess.file_exists(folder+"input.json"):
				DisplayServer.process_events()
				OS.delay_msec(50)
			batch=JSON.parse_string(FileAccess.get_file_as_string(folder+"input.json"))
			DirAccess.remove_absolute(folder+"input.json")
		if not batch: break
		for cmd in batch:
			if not replay:
				log_file.store_line(JSON.stringify(cmd))
				log_file.flush()
			var n=maxi(1,roundi(cmd[0]*30))
			var stop=Time.get_ticks_usec()+int(cmd[0]*1000000)
			if cmd.size()>1:
				touch(0,cmd[1],cmd[2],true)
				if cmd.size()>3:
					var swipe=InputEventScreenDrag.new()
					swipe.index=0
					swipe.position=Vector2(cmd[1]+cmd[3],cmd[2]+cmd[4])
					root.push_input(swipe,true)
				if cmd.size()>5: touch(1,cmd[5],cmd[6],true)
			if bench:
				while Time.get_ticks_usec()<stop:
					await process_frame
					frame+=1
			else:
				for i in n: await process_frame
				frame+=n
			if cmd.size()>1: touch(0,cmd[1],cmd[2],false)
			if cmd.size()>5: touch(1,cmd[5],cmd[6],false)
		if replay: break
	print("END ",frame)
	app.proof()
	app.music.stop()
	app.queue_free()
	await process_frame
	await process_frame
	quit()
