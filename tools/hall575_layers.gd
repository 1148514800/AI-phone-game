extends SceneTree
# Preserve visible content while requesting a redraw of selected CanvasItems.
# Time the gap before the script starts and the gap after its last command.
const FACE=preload("res://NotoSansSC.ttf")
const STEP=1.0/60.0

class MeasuredLand extends "res://landscape.gd":
	var begin=0
	var end=0
	func _draw():
		begin=Time.get_ticks_usec()
		super._draw()
		end=Time.get_ticks_usec()

class MeasuredHud extends "res://hud.gd":
	var begin=0
	var end=0
	func _draw():
		begin=Time.get_ticks_usec()
		super._draw()
		end=Time.get_ticks_usec()

class App extends "res://main.gd":
	func _init():
		land.ground.free()
		land.details.free()
		land.free()
		hud.free()
		land=MeasuredLand.new()
		hud=MeasuredHud.new()

var pre=0
var post=0
var output
var reverse=false

func _initialize():
	call_deferred("run")

func run():
	var args=OS.get_cmdline_user_args()
	reverse=args[3]=="reverse"
	var folder=args[0].replace("\\","/")
	var saves=folder+"/saves"
	assert(folder.is_absolute_path() and not DirAccess.dir_exists_absolute(saves))
	var status=DirAccess.make_dir_recursive_absolute(saves)
	assert(status==OK)
	status=DirAccess.copy_absolute(args[1],saves+"/000000000001.sav")
	assert(status==OK)
	output=FileAccess.open(folder+"/layers.csv",FileAccess.WRITE)
	output.store_line("scene,frame,redraw,elapsed_us,prepare_us,before_land_us,land_us,before_hud_us,hud_us,before_render_us,render_us,after_render_us,calls,objects,cpu,gpu")
	assert(root.size==Vector2i(1280,720) and DisplayServer.get_name()=="Windows")
	RenderingServer.frame_pre_draw.connect(func(): pre=Time.get_ticks_usec())
	RenderingServer.frame_post_draw.connect(func(): post=Time.get_ticks_usec())
	seed(574)
	var app=App.new()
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
	# Advance to the beginning of hall sampling without rendering every
	# intermediate frame. Stop simulation completely for this test.
	for i in 944:
		if i==712: app.action("fire")
		if i==844:
			app.g.s.p.pos=Vector2(99,111)
			app.land.update_camera()
		app._process(STEP)
		if i%30==0: await process_frame
	assert(absf(app.g.s.clock-944*STEP)<0.0001 and app.page=="" and app.ai.flights().is_empty())
	await sample("hall",app.land,app.hud)
	app.music.stop()
	app.breeze.stop()
	app.free()
	seed(574)
	var market=load(args[2]).new()
	market.g=preload("res://expedition.gd").new("")
	market.land=MeasuredLand.new()
	root.add_child(market.land)
	market.land.setup(market.g,FACE)
	market.stage("market")
	market.animate("market",0)
	await sample("market",market.land,null)
	market.land.free()
	market.free()
	output.close()
	for j in 10:
		OS.delay_msec(15)
		await process_frame
	quit()

func sample(scene,land,hud):
	var clock=land.g.s.clock
	var seq=land.g.vault.seq
	# Keep every visible item and the transform identical. Compare a pure
	# redraw against update_camera() and each same-value transform setter.
	var modes=["hold","land","hud","both","camera","scale","position"] if hud else ["hold","land","camera","scale","position"]
	var n=modes.size()
	var transform=land.transform
	var zoom=land.scale
	var origin=land.position
	var rows=[]
	var vp=root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp,true)
	for j in 48:
		OS.delay_msec(4)
		land.update_camera()
		if hud: hud.queue_redraw()
		await process_frame
	# 48 repetitions, changing order in every block, in each process.
	for i in 48*n:
		OS.delay_msec(4)
		var index=i%n if ((i/n)%2==0)!=reverse else n-1-i%n
		var mode=modes[(index+i/(2*n))%n]
		var draw_land=mode!="hold" and mode!="hud"
		var draw_hud=hud!=null and mode!="hold" and mode!="land"
		var stamp=Time.get_ticks_usec()
		if mode=="camera":
			land.update_camera()
		elif draw_land:
			if mode=="scale": land.scale=zoom
			if mode=="position": land.position=origin
			land.queue_redraw()
		if draw_hud: hud.queue_redraw()
		var done=Time.get_ticks_usec()
		await process_frame
		var end=Time.get_ticks_usec()
		assert(land.transform==transform and land.t==clock)
		var cursor=done
		var spans=[scene,i,mode,end-stamp,done-stamp]
		for layer in [land,hud]:
			var redraw=draw_land if layer==land else draw_hud
			if redraw:
				assert(layer.begin>=cursor and layer.end>layer.begin)
				spans.append(layer.begin-cursor)
				spans.append(layer.end-layer.begin)
				cursor=layer.end
			else:
				assert(layer==null or layer.end<=stamp)
				spans.append_array([0,0])
		assert(cursor<=pre and pre<post and post<=end)
		spans.append_array([pre-cursor,post-pre,end-post,
			int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
			int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
			roundi(RenderingServer.viewport_get_measured_render_time_cpu(vp)*1000),
			roundi(RenderingServer.viewport_get_measured_render_time_gpu(vp)*1000)])
		rows.append(spans)
	assert(land.g.s.clock==clock and land.g.vault.seq==seq)
	for row in rows: output.store_line("%s,%d,%s,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d"%row)
	output.flush()
