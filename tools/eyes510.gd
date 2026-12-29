extends SceneTree
# A screen-only tester. Advance real UI with touches at 60 Hz. Freeze between observations.
var app
var out
var seq=0

func _initialize(): start.call_deferred()

func touch(id,at,down):
	var e=InputEventScreenTouch.new()
	e.index=id
	e.pressed=down
	e.position=at
	root.push_input(e,true)

func play(cmd):
	var n=clampi(roundi(float(cmd[0])*60),2,600)
	var origin=Vector2(cmd[1],cmd[2]) if cmd.size()>1 else Vector2.ZERO
	var target=origin+Vector2(cmd[3],cmd[4]) if cmd.size()>3 else origin
	var other=Vector2(cmd[5],cmd[6]) if cmd.size()==7 else Vector2.ZERO
	if cmd.size()>1: touch(0,origin,true)
	for i in n:
		if i==1 and target!=origin:
			var e=InputEventScreenDrag.new()
			e.index=0
			e.position=target
			e.relative=target-origin
			root.push_input(e,true)
		if i==2 and other!=Vector2.ZERO: touch(1,other,true)
		app._process(1.0/60)
		await process_frame
	if cmd.size()>1: touch(0,target,false)
	if n>2 and other!=Vector2.ZERO: touch(1,other,false)
	for j in 4:
		app._process(1.0/60)
		await process_frame

func start():
	out=OS.get_cmdline_user_args()[0].replace("\\","/")
	DirAccess.make_dir_recursive_absolute(out)
	if FileAccess.file_exists(out+"/000.jpg"): quit(2); return
	Engine.max_fps=60
	root.size=Vector2i(800,450)
	root.title="山外旅人 QA · "+out.get_file()
	var script=GDScript.new()
	script.source_code=FileAccess.get_file_as_string("res://main.gd").replace("func _notification(what):","func _notification(what):\n\tif what==NOTIFICATION_APPLICATION_FOCUS_OUT: return")
	assert(script.reload()==OK)
	app=script.new()
	app.name="SnowGarden"
	app.snapshot_path=out+"/save"
	root.add_child(app)
	app.set_process(false)
	await play([.3])
	while true:
		RenderingServer.force_draw(false,0.0)
		var pic=root.get_texture().get_image()
		var filename=out+"/%03d"%seq
		pic.resize(800,450,Image.INTERPOLATE_BILINEAR)
		pic.save_jpg(filename+".jpg",.91)
		var marker=FileAccess.open(filename+".ready",FileAccess.WRITE)
		marker.close()
		while not FileAccess.file_exists(filename+".json"):
			await create_timer(.14).timeout
		var commands=JSON.parse_string(FileAccess.get_file_as_string(filename+".json"))
		if not commands: break
		for cmd in commands: await play(cmd)
		seq+=1
	app.music.stop()
	app.breeze.stop()
	root.remove_child(app)
	app.free()
	app=null
	await create_timer(.5).timeout
	quit()
