extends SceneTree
# Render and simulation timing wrappers, shared by the two unmodified games.
# Drive the regular application at one 60 Hz step per frame. The additional
# market pass runs only the Landscape with land574.gd's crowd fixture.
const COUNT=600
const STEP=1.0/60.0
const FACE=preload("res://NotoSansSC.ttf")

class TimedGuild extends "res://guild.gd":
	var guild_us=0
	func tick(g,dt):
		var start=Time.get_ticks_usec()
		super.tick(g,dt)
		guild_us=Time.get_ticks_usec()-start

class TimedWorld extends "res://expedition.gd":
	var tick_us=0
	var snapshot_us=0
	func _init(path):
		guild=TimedGuild.new()
		super(path)
	func tick(dt,dir,attack):
		var start=Time.get_ticks_usec()
		super.tick(dt,dir,attack)
		tick_us=Time.get_ticks_usec()-start
	func _write_snapshot():
		var start=Time.get_ticks_usec()
		var result=super._write_snapshot()
		snapshot_us+=Time.get_ticks_usec()-start
		return result

class TimedEast extends "res://reach_art.gd":
	var east_us=0
	func paint(l):
		var start=Time.get_ticks_usec()
		super.paint(l)
		east_us=Time.get_ticks_usec()-start

class TimedLand extends "res://landscape.gd":
	var scenery_us=0
	var actors_us=0
	var land_us=0
	var completed=0
	var frames=0
	func _init():
		east=TimedEast.new()
	func _draw():
		var start=Time.get_ticks_usec()
		actors_us=0
		super._draw()
		completed=Time.get_ticks_usec()
		land_us=completed-start
		frames+=1
	func scenery(s):
		var start=Time.get_ticks_usec()
		super.scenery(s)
		scenery_us=Time.get_ticks_usec()-start
	func actor(a,key):
		var start=Time.get_ticks_usec()
		super.actor(a,key)
		actors_us+=Time.get_ticks_usec()-start

class TimedHud extends "res://hud.gd":
	var hud_us=0
	var completed=0
	var frames=0
	func _draw():
		var start=Time.get_ticks_usec()
		super._draw()
		completed=Time.get_ticks_usec()
		hud_us=completed-start
		frames+=1

class TimedApp extends "res://main.gd":
	func _init():
		# The default landscape is not yet in the tree. Its layers are
		# attached in setup(), so release those unattached nodes explicitly.
		land.ground.free()
		land.details.free()
		land.free()
		hud.free()
		land=TimedLand.new()
		hud=TimedHud.new()

	func bind_world():
		# Main constructs a Game internally. Reopen the independent fixture
		# with the same Game subclass, before attaching any world signals.
		g=TimedWorld.new(snapshot_path)
		land.g=g
		land.map=g.map
		hud.g=g
		super.bind_world()

var folder
var market
var vp
var output
var device={}
var app
var pre=0
var post=0
var physics=0
var gap_ms=0
var plain=false

func _initialize():
	call_deferred("run")

func run():
	var args=OS.get_cmdline_user_args()
	folder=args[0].replace("\\","/")
	plain=args[3]=="plain"
	gap_ms=int(args[4])
	assert(folder.is_absolute_path() and DirAccess.dir_exists_absolute(folder))
	var saves=folder+"/saves"
	assert(not DirAccess.dir_exists_absolute(saves))
	var status=DirAccess.make_dir_recursive_absolute(saves)
	assert(status==OK)
	status=DirAccess.copy_absolute(args[1],saves+"/000000000001.sav")
	assert(status==OK)
	output=FileAccess.open(folder+"/samples.csv",FileAccess.WRITE)
	output.store_line("scene,frame,elapsed_us,prepare_us,tick_us,guild_us,snapshot_us,land_us,scenery_us,east_us,actors_us,hud_us,draw_calls,objects,viewport_cpu_us,viewport_gpu_us,render_us,after_render_us,physics_tail_us,reference_us,save")
	# The dummy display starts at 64x64 even with --resolution.
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1280,720)
	vp=root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp,true)
	RenderingServer.frame_pre_draw.connect(func(): pre=Time.get_ticks_usec())
	RenderingServer.frame_post_draw.connect(func(): post=Time.get_ticks_usec())
	physics_frame.connect(func(): physics=Time.get_ticks_usec())
	device={"version":Engine.get_version_info().string,"backend":DisplayServer.get_name(),
		"size":str(root.size),"visible":str(Vector2i(root.get_visible_rect().size)),
		"cpu":OS.get_processor_name(),"gpu":RenderingServer.get_video_adapter_name(),
		"gap_ms":gap_ms,"mode":args[3]}
	seed(574)
	app=preload("res://main.gd").new() if plain else TimedApp.new()
	app.snapshot_path=saves
	root.add_child(app)
	app.set_process(false)
	assert(app.g.vault.seq>0 and not app.g.vault.damaged and app.ai.direct==null and app.ai.mode=="")
	await process_frame
	app.show_page("pause")
	app.g.s.p.pos=Vector2(39,120)
	app.land.update_camera()
	await process_frame
	app.show_page("")
	# The paused page in bench574 advances no simulation; valley advances
	# 100 warmup + 600 sampling + 36*4 readback frames before the hall.
	for i in 844:
		if gap_ms: OS.delay_msec(gap_ms)
		if i==712: app.action("fire")
		app._process(STEP)
		await process_frame
	app.show_page("")
	app.g.s.p.pos=Vector2(99,111)
	app.land.update_camera()
	await sample("hall",app.land,100)
	app.music.stop()
	app.breeze.stop()
	app.free()
	app=null
	seed(574)
	# Invoke the unchanged market staging functions in an inert helper;
	# its SceneTree entry point never runs, and no image is read back.
	market=load(args[2]).new()
	market.g=preload("res://expedition.gd").new("")
	market.land=preload("res://landscape.gd").new() if plain else TimedLand.new()
	root.add_child(market.land)
	market.land.setup(market.g,FACE)
	market.stage("market")
	await sample("market",market.land,90)
	market.land.free()
	market.free()
	output.close()
	var summary=FileAccess.open(folder+"/conditions.json",FileAccess.WRITE)
	summary.store_string(JSON.stringify(device))
	summary.close()
	# Give any pending audio playback handles a chance to retire.
	for j in 10:
		OS.delay_msec(15)
		await process_frame
	quit()

func reference():
	# Same fixed arithmetic in both versions. Only a drift indicator.
	# Never subtract it from elapsed time or the script measurements.
	var start=Time.get_ticks_usec()
	var x:int=173
	for k in 6000: x=(x*53+k)%65537
	var duration=Time.get_ticks_usec()-start
	assert(x>0)
	return duration

func sample(scene,land,warmup):
	var hall=scene=="hall"
	for i in warmup:
		if gap_ms: OS.delay_msec(gap_ms)
		if hall: app._process(STEP)
		else: market.animate(scene,i)
		await process_frame
	var begin_frames=land.frames if not plain else 0
	var hud_frames=app.hud.frames if hall and not plain else 0
	var seq=land.g.vault.seq
	var clock_start=land.g.s.clock
	var rows=[]
	for i in COUNT:
		if gap_ms: OS.delay_msec(gap_ms)
		var ref_us=reference() if i%20==0 else 0
		var before=land.g.vault.seq
		if hall and not plain: app.g.snapshot_us=0
		var stamp=Time.get_ticks_usec()
		if hall: app._process(STEP)
		else: market.animate(scene,i)
		var done=Time.get_ticks_usec()
		await process_frame
		var end=Time.get_ticks_usec()
		var measured=hall and not plain
		var rendered=post>=pre and pre>=done and post<=end
		if rendered and not plain:
			rendered=land.completed<=pre and (not hall or app.hud.completed<=pre)
		rows.append([scene,i,end-stamp,done-stamp,app.g.tick_us if measured else 0,
			app.g.guild.guild_us if measured else 0,app.g.snapshot_us if measured else 0,
			land.land_us if not plain else 0,land.scenery_us if not plain else 0,
			land.east.east_us if not plain else 0,land.actors_us if not plain else 0,
			app.hud.hud_us if measured else 0,
			int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
			int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
			roundi(RenderingServer.viewport_get_measured_render_time_cpu(vp)*1000),
			roundi(RenderingServer.viewport_get_measured_render_time_gpu(vp)*1000),
			post-pre if rendered else 0,end-post if rendered else 0,
			end-physics if physics>=done else 0,ref_us,land.g.vault.seq-before])
	for row in rows: output.store_line("%s,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d"%row)
	output.flush()
	var actors=[]
	for id in land.g.guild.IDS:
		actors.append([id,land.g.guild.actor(land.g.s,id).pos,land.g.s.folk[id].jobs])
	device[scene]={"draws":land.frames-begin_frames if not plain else 0,
		"hud_draws":app.hud.frames-hud_frames if hall and not plain else 0,
		"saves":land.g.vault.seq-seq,"start":clock_start,"end":land.g.s.clock,
		"position":str(land.g.s.p.pos),"monsters":land.g.s.monsters.size(),"actors":hash(actors)}
	print(scene," ",device[scene])
	if not plain: assert(land.frames-begin_frames==COUNT)
	if hall:
		if not plain: assert(app.hud.frames-hud_frames==COUNT)
		assert(app.page=="" and app.ai.flights().is_empty() and not app.is_processing())
