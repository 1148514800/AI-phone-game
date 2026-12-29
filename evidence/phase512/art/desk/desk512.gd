extends SceneTree
# Compare the original and restored branch without advancing the simulation.
# Run with the frozen game on an isolated desktop and a fresh output directory.
var dest
var errors=0
func _initialize():
	call_deferred("run")

func shot(app,tag,pos,restored):
	var g=app.g
	g.s.p.pos=pos
	if restored: g.s.done["valve"]=true
	else: g.s.done.erase("valve")
	g.map.refresh(g.s)
	app.land.update_camera()
	app.hud.queue_redraw()
	for i in 3: await RenderingServer.frame_post_draw
	var frame=root.get_texture().get_image()
	var bar=Vector2i(app.land.to_global(Vector2(33,117)*16))
	var lip=Vector2i(app.land.to_global(Vector2(46,120)*16+Vector2(5,0)))
	var count=0
	for y in range(bar.y,bar.y+15):
		for x in range(bar.x,bar.x+336):
			if frame.get_pixel(x,y).to_rgba32()==0x60d6ecff: count+=1
	var ok=frame.get_size()==Vector2i(1280,720) and frame.save_png(dest+"/"+tag+".png")==OK
	print("PASS " if ok else "FAIL ",tag," camera=",pos," valve=",restored," desk origin=",bar," spout origin=",lip," matching RGB pixels=",count)
	if not ok: errors+=1

func run():
	dest=OS.get_cmdline_user_args()[0]
	if not dest.is_absolute_path() or not DirAccess.dir_exists_absolute(dest) or DirAccess.dir_exists_absolute(dest+"/saves"):
		quit(2)
		return
	seed(512)
	var app=load("res://main.gd").new()
	app.snapshot_path=dest+"/saves"
	root.add_child(app)
	app.set_process(false)
	app.show_page("")
	var g=app.g
	var s=g.s
	s.clock=24.55
	s.begun=true
	s.reach.seed=511
	s.joined=false
	s.monsters.clear()
	s.p.look=Vector2.DOWN
	for id in g.guild.IDS: g.guild.actor(s,id).pos=Vector2(80,112)
	await shot(app,"desk_closed",Vector2(39.5,119.5),false)
	await shot(app,"desk_open",Vector2(39.5,119.5),true)
	var i=0
	for id in ["xia","wu","mi","tao"]:
		var a=g.guild.actor(s,id)
		a.pos=Vector2(33.8+i*1.48,117.2+i%2*0.45)
		a.look=Vector2.DOWN
		a.walk=false
		i+=1
	await shot(app,"desk_group",Vector2(35.25,117.6),true)
	app.silence_effects()
	app.music.stop()
	app.breeze.stop()
	app.free()
	var end=Time.get_ticks_msec()+680
	while Time.get_ticks_msec()<end:
		OS.delay_msec(10)
		await process_frame
	print("desk512 failures=",errors)
	quit(1 if errors else 0)
