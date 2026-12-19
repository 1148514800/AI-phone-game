extends SceneTree
var root_game
func _initialize():
	call_deferred("capture")

func shot(name_):
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	var img=root.get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path("res://../tmp/"+name_+".png"))

func capture():
	root_game=load("res://main.tscn").instantiate()
	root_game.snapshot_path="user://preview-%s"%Time.get_ticks_usec()
	root.add_child(root_game)
	await shot("title")
	root_game.action("begin")
	root_game.remaining=0
	await shot("field")
	var g=root_game.g
	g.s.p.pos=Vector2(41,119)
	root_game.action("use")
	await shot("invite")
	root_game.action("join")
	root_game.action("map")
	await shot("map")
	root_game.action("chat")
	await shot("chat")
	root_game.action("network")
	await shot("network")
	root_game.action("close")
	g.s.p.pos=Vector2(39,107)
	g.s.x.pos=Vector2(39,109)
	g.cast(false)
	g.s.p.cast=0.0
	g.cast(true)
	await shot("ford")
	g.s.p.pos=Vector2(56,78)
	g.s.x.pos=Vector2(57,79)
	await shot("valve")
	g.s.p.pos=Vector2(40,16)
	g.s.x.pos=Vector2(40,18)
	await shot("snow")
	root_game.music.stop()
	await create_timer(0.25).timeout
	root_game.queue_free()
	await process_frame
	quit()
