extends SceneTree
# Separately time the same moving actors at three camera speeds. All image
# readbacks take place after timing, using the regular Landscape and HUD.
const FACE=preload("res://NotoSansSC.ttf")
const COUNT=240
const WARM=32
const STEP=1.0/60.0
const CENTER=Vector2(99,113)
const FINE=[-1.51,-1.50,-1.49,-0.51,-0.50,-0.49,0.0,0.49,0.50,0.51,1.49,1.50,1.51]
var folder
var market
var frames

func _initialize():
	call_deferred("run")

func run():
	var args=OS.get_cmdline_user_args()
	folder=args[0].replace("\\","/")
	assert(DisplayServer.get_name()=="Windows" and root.size==Vector2i(1280,720))
	assert(folder.is_absolute_path() and DirAccess.dir_exists_absolute(folder))
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	seed(574)
	market=load(args[2]).new()
	market.g=preload("res://expedition.gd").new("")
	market.land=preload("res://landscape.gd").new()
	root.add_child(market.land)
	market.land.setup(market.g,FACE)
	var csv=FileAccess.open(folder+"/motion.csv",FileAccess.WRITE)
	csv.store_line("scene,frame,changed,dx,dy,elapsed_us,prepare_us,calls,objects")
	for scene in ["still","quarter","walking"]:
		await measure(scene,csv)
	csv.close()
	if args[3]=="capture":
		frames=FileAccess.open(folder+"/views.csv",FileAccess.WRITE)
		frames.store_line("scene,frame,source_x,source_y,offset_x,offset_y,time_us,calls,objects")
		await capture_market()
	market.land.free()
	market.free()
	if frames:
		await capture_hall(args[1])
		frames.close()
		for i in 10:
			OS.delay_msec(15)
			await process_frame
	quit()

func path(scene,i):
	# A triangle wave keeps the hero within a few tiles of the same crowd.
	var px=40-absi(posmod(i,80)-40)
	if scene=="walking": return CENTER+Vector2(2*px,px)/48.0
	if scene=="quarter": return CENTER+Vector2(px*0.25,0)/48.0
	return CENTER

func check(land,want,extra=0.0):
	var size=land.get_viewport_rect().size
	assert(land.camera==want and land.scale==Vector2(3,3))
	assert(land.position==(size*0.5-want*48).round())
	assert(land.bounds==Rect2(want-size/96,size/48).grow(5))
	assert(is_equal_approx(land.t,land.g.s.clock+extra))

func measure(scene,csv):
	seed(574)
	market.stage("market")
	var land=market.land
	var rows=[]
	for i in range(-WARM,COUNT):
		OS.delay_msec(5)
		var old=land.position
		var hero=path(scene,i)
		var stamp=Time.get_ticks_usec()
		market.g.s.p.pos=hero
		market.animate("market",i+WARM)
		var done=Time.get_ticks_usec()
		await process_frame
		var end=Time.get_ticks_usec()
		check(land,hero)
		if i<0: continue
		var drift=land.position-old
		rows.append([scene,i,int(old!=land.position),int(drift.x),int(drift.y),end-stamp,done-stamp,
			int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
			int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))])
	for row in rows: csv.store_line("%s,%d,%d,%d,%d,%d,%d,%d,%d"%row)
	csv.flush()

func save_view(scene,i,land,want,extra=0.0):
	check(land,want,extra)
	var offset=land.get_viewport_rect().size*0.5-want*48
	var line=[scene,i,offset.x,offset.y,land.position.x,land.position.y,roundi(land.t*1000000),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))]
	frames.store_line("%s,%d,%.6f,%.6f,%d,%d,%d,%d,%d"%line)
	var img=root.get_texture().get_image()
	assert(img.get_size()==Vector2i(1280,720))
	var status=img.save_png(folder+"/%s_%03d.png"%[scene,i])
	assert(status==OK)

func capture_market():
	var g=market.g
	var land=market.land
	for scene in ["still","quarter","walking","ties","watch","shot","spells","spells_low"]:
		seed(574)
		var fixture=scene if scene.begins_with("spells") else "market"
		g.guild.watch="mi" if scene in ["watch","shot"] else ""
		market.stage(fixture)
		for i in (2*FINE.size() if scene=="ties" else 24):
			OS.delay_msec(5)
			var extra=0.0
			if fixture=="market": g.s.p.pos=path(scene,i)
			if scene=="ties":
				# Exercise exact half pixels and both neighbours at negative
				# and positive on-screen offsets.
				var center=CENTER if i<FINE.size() else Vector2(12,7)
				g.s.p.pos=center+Vector2(FINE[i%FINE.size()],-FINE[i%FINE.size()])/48.0
			if scene=="still" and i in [5,17]:
				land.position=Vector2.ZERO
				land.scale=Vector2(2,2)
			market.animate(fixture,i+WARM)
			var want=g.s.p.pos if g.guild.watch=="" else g.guild.actor(g.s,g.guild.watch).pos
			if scene=="shot":
				extra=i/120.0
				want=CENTER+Vector2(0.5,i)/48
				land.update_camera(want,extra)
			if fixture!="market":
				assert(g.s.effects.size()==32 and g.s.missiles.size()==6)
			await process_frame
			save_view(scene,i,land,want,extra)

func capture_hall(fixture):
	# Also check the ordinary camera with running simulation and HUD.
	var saves=folder+"/saves"
	assert(not DirAccess.dir_exists_absolute(saves))
	var status=DirAccess.make_dir_recursive_absolute(saves)
	assert(status==OK)
	status=DirAccess.copy_absolute(fixture,saves+"/000000000001.sav")
	assert(status==OK)
	seed(574)
	var app=preload("res://main.gd").new()
	app.snapshot_path=saves
	root.add_child(app)
	app.set_process(false)
	assert(app.g.vault.seq>0 and not app.g.vault.damaged and app.ai.direct==null and app.ai.mode=="")
	await process_frame
	app.show_page("")
	app.g.s.p.pos=Vector2(39,120)
	for i in 944:
		if i==712: app.action("fire")
		if i==844: app.g.s.p.pos=Vector2(99,111)
		app._process(STEP)
		if i%30==0: await process_frame
	for i in 36:
		OS.delay_msec(5)
		app._process(STEP)
		await process_frame
		assert(app.page=="" and app.ai.flights().is_empty())
		save_view("hall",i,app.land,Vector2(99,111))
	app.music.stop()
	app.breeze.stop()
	app.free()
