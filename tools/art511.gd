extends SceneTree
# Reproducible screenshots of the production renderer. Pose the camera, world
# clock and actors, don't run AI or play back a route. Use only an empty folder.
func _initialize(): call_deferred("run")

func capture(app,dest,tag,pos,page=""):
	app.show_page(page)
	app.g.s.p.pos=pos
	app.land.update_camera()
	app.hud.queue_redraw()
	for i in 3: await RenderingServer.frame_post_draw
	var result=root.get_texture().get_image().save_png(dest+"/"+tag+".png")
	assert(result==OK)
	print(tag, "  ", pos, "  ", app.g.map.area(pos), "  ", app.page, "  ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))

func audit_cast(app):
	var e=app.land.east
	var atlas=e.atlas.texture.get_image()
	var seated=[]
	var faces=[]
	for id in app.g.guild.IDS:
		var rect=e.atlas.actors[id]
		assert(rect.size==Vector2(96,144) and e.tiles.has(id))
		for col in 4:
			var previous=[]
			for row in 6:
				var start=Vector2i(rect.position)+Vector2i(col,row)*24
				var pose=atlas.get_region(Rect2i(start,Vector2i(24,24)))
				assert(pose.get_used_rect().get_area()>=140)
				var data=pose.get_data()
				assert(not previous.has(data))
				previous.append(data)
				if col==0 and row==0:
					assert(not seated.has(data))
					seated.append(data)
		for face in app.board.expressions[id]:
			var image=face.get_image()
			assert(image.get_size()==Vector2i(40,40))
			assert(not faces.has(image.get_data()))
			faces.append(image.get_data())
	assert(seated.size()==9 and faces.size()==27)
	print("PASS 9 cast, 216 map poses, 27 portrait variants and 9 tool icons")

func run():
	var folder=OS.get_cmdline_user_args()[0]
	assert(folder.is_absolute_path() and DirAccess.dir_exists_absolute(folder))
	assert(not DirAccess.dir_exists_absolute(folder+"/saves"))
	seed(511)
	var app=load("res://main.gd").new()
	app.snapshot_path=folder+"/saves"
	root.add_child(app)
	app.set_process(false)
	var g=app.g
	var s=g.s
	s.clock=24.55
	s.reach.seed=511
	var counts={}
	var images={}
	var opaque={}
	var frequency={}
	var n=0
	for row in app.land.scenery_rows.values():
		for prop in row:
			if not prop[5]: continue
			var q=Vector2i(prop[0])
			for y in range(-2,2):
				for x in range(-2,3):
					var at=q+Vector2i(x,y)
					if not g.map.roads.has(at) or not g.map.open(at) or not prop[3].has_point(Vector2(at)*16): continue
					counts[at]=counts.get(at,0)+1
					if not images.has(prop[1]): images[prop[1]]=prop[1].get_image()
					var uv=(Vector2(at)*16-prop[3].position)/prop[3].size
					var src=prop[2].position+prop[2].size*uv
					if images[prop[1]].get_pixelv(Vector2i(src)).a>=0.95:
						opaque[at]=true
						var k=Vector2i(x,y)
						frequency[k]=frequency.get(k,0)+1
					n+=1
	print("Road cells behind foliage bounds: ",counts.size()," intersections: ",n)
	print("Road centers behind opaque foliage: ",opaque.size(),"  from ",frequency)
	if ResourceLoader.exists("res://cast511.gd"):
		audit_cast(app)
		assert(opaque.size()==1 and opaque.has(Vector2i(65,44)))
	await capture(app,folder,"title",s.p.pos,"title")
	await capture(app,folder,"map",s.p.pos,"map")
	await capture(app,folder,"journal",s.p.pos,"journal")
	await capture(app,folder,"understory",Vector2(39,92))
	for id in ["valley","pass","hall","forest","vault","snow","port"]:
		var pos={"valley":Vector2(39,120),"pass":Vector2(40,112),"hall":Vector2(99,113),
			"forest":Vector2(99,90),"vault":Vector2(108,21),"snow":Vector2(39,16),"port":Vector2(153,117)}[id]
		await capture(app,folder,id,pos)
	await capture(app,folder,"guild",Vector2(39,120),"guild")
	app.board.roster_page=1
	await capture(app,folder,"isles",Vector2(39,120),"guild")
	for i in g.guild.IDS.size():
		var a=g.guild.actor(s,g.guild.IDS[i])
		a.pos=Vector2(92.5+1.625*i,90)
		a.look=Vector2.DOWN
		a.walk=false
	await capture(app,folder,"cast",Vector2(99,91.6))
	for i in g.guild.IDS.size():
		var a=g.guild.actor(s,g.guild.IDS[i])
		a.look=[Vector2.LEFT,Vector2.UP,Vector2.RIGHT][i%3]
		a.walk=true
	await capture(app,folder,"walk",Vector2(99,91.6))
	s.clock=480
	await capture(app,folder,"night",Vector2(99,113))
	s.clock=24.55
	for i in 3:
		var effect=["mantle59","vortex59","beacon59"][i]
		s.effects.append({"kind":effect,"span":0.6,"ttl":0.35,"pos":Vector2(55+i*6,18),"ray":Vector2(1.2,-2.1)})
	await capture(app,folder,"seal",Vector2(59,17))
	s.effects.clear()
	s.p.pos=Vector2(174,92)
	g.sea.tick(g)
	var boss=g.by_id("reef_mother")
	boss.foam=s.clock+1.15
	s.p.cast=0.2
	s.p.look=Vector2.RIGHT
	s.missiles.append({"kind":"fire","pos":Vector2(177,92),"dir":Vector2.RIGHT,"age":0.3,"advanced":true,"rays":[]})
	await capture(app,folder,"reef",s.p.pos)
	s.missiles.clear()
	s.p.cast=0.0
	for i in g.guild.IDS.size():
		var id=g.guild.IDS[i]
		var a=g.guild.actor(s,id)
		if i%2: s.folk[id].trust.player=9
		else: a.hp=20
	app.board.roster_page=0
	await capture(app,folder,"mood",Vector2(39,120),"guild")
	app.music.stop()
	app.breeze.stop()
	app.free()
	var finish=Time.get_ticks_msec()+600
	while Time.get_ticks_msec()<finish:
		OS.delay_msec(10)
		await process_frame
	quit()
