extends SceneTree
# Isolated renderer benchmark. Both revisions receive the same staged world
# states, with no AI, save writes, HUD or combat resolution. This exercises
# the shipped Landscape, including the normal camera and low-effects path.
const Game=preload("res://expedition.gd")
const Land=preload("res://landscape.gd")
const FACE=preload("res://NotoSansSC.ttf")
const WARM=90
const COUNT=600
const FIREWORKS=["burst","strike","fall","shatter","snow","sweep","bolt","quake"]
const SHOTS=["fire","gale","spike","arc","cinder","fire"]
var g
var land
var allies=[]

func _initialize():
	call_deferred("run")

func stage(scene):
	var s=g.s
	Engine.set_meta("mt_low",scene=="spells_low")
	s.p.pos=Vector2(99,113) if scene=="market" else Vector2(57,17)
	s.p.look=Vector2.RIGHT
	s.reach.flow="town"
	s.monsters.clear()
	s.missiles.clear()
	s.effects.clear()
	allies.clear()
	for id in ["shi","mi","wu","xia","tao"]:
		allies.append(g.guild.actor(s,id))
	if scene=="market":
		for j in 36:
			var m=g.make_enemy("queue%d"%j,s.p.pos,j%3==1)
			var x=(j%9-4)*2.6+(1.25 if j/9%2==0 else 0.0)
			m.home=s.p.pos+Vector2(x,[-3.5,-1.6,3.5,5.4][j/9])
			m.walk=true
			s.monsters.append(m)
		return
	var guard=g.make_enemy("watcher",s.p.pos+Vector2(4,1),false,145,true)
	guard.aim=guard.pos.direction_to(s.p.pos)
	s.monsters.append(guard)
	for j in 32:
		var at=s.p.pos+Vector2((j%8-3.5)*3,(j/8-1.5)*3.3)
		s.effects.append({"kind":FIREWORKS[(j+j/8*3)%8],"span":0.6,"ttl":0.4,
			"pos":at,"ray":Vector2(1.2,-2.1)})
	for kind in SHOTS:
		s.missiles.append({"kind":kind,"pos":s.p.pos,"dir":Vector2.RIGHT,
			"age":0.3,"advanced":true,"rays":[]})
	assert(s.effects.size()==32 and s.missiles.size()==6)

func animate(scene,frame):
	var s=g.s
	s.clock=5.75+frame/60.0
	var t=s.clock
	s.roll=0.0
	s.p.cast=0.0
	s.p.swing=0.0
	s.p.walk=scene=="market"
	if scene=="market":
		for j in allies.size():
			var a=allies[j]
			a.look=Vector2.RIGHT if j%2 else Vector2.LEFT
			a.pos=Vector2([88,98.5,100,101.5,110][j]+sin(t)*0.28,114.5)
			a.walk=true
		for j in s.monsters.size():
			var m=s.monsters[j]
			var theta=t*1.7+j*1.2
			m.pos=m.home+Vector2(sin(theta)*0.52,cos(theta)*0.26)
			m.look=Vector2(cos(theta),-sin(theta)*0.5).normalized()
			m.hurt=maxf(0,0.16-fposmod(t+0.07*j,2.1)) if j%5==0 else 0.0
	else:
		for a in allies: a.pos=Vector2(35,119)
		s.p.cast=0.31-fposmod(t,0.31)
		s.monsters[0].warn=0.8-fposmod(t,0.8)
		for j in s.effects.size():
			s.effects[j].ttl=0.6-fposmod(t+j*0.173,0.6)
		for j in s.missiles.size():
			var b=s.missiles[j]
			var angle=j*TAU/6+t*0.4
			b.dir=Vector2.from_angle(angle)
			b.pos=s.p.pos+b.dir*Vector2(5.8,3.2)
			b.age=0.25+fposmod(t,0.4)
			if b.kind=="spike":
				b.rays.clear()
				for k in [-1,0,1]:
					var d=b.dir.rotated(k*0.28)
					b.rays.append({"dir":d,"pos":s.p.pos+d*4.5})
	land.update_camera()

func run():
	var args=OS.get_cmdline_user_args()
	assert(args.size()==1 and args[0].is_absolute_path())
	var folder=args[0]
	assert(DirAccess.dir_exists_absolute(folder))
	var stream=FileAccess.open(folder+"/samples.csv",FileAccess.WRITE)
	assert(stream!=null)
	stream.store_line("scene,frame,frame_us,draw_calls,objects,render_cpu_ms,render_gpu_ms,heap_bytes,texture_bytes")
	seed(574)
	g=Game.new("")
	land=Land.new()
	root.add_child(land)
	land.setup(g,FACE)
	var vp=root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp,true)
	for scene in ["market","spells","spells_low"]:
		stage(scene)
		for i in WARM:
			animate(scene,i)
			await RenderingServer.frame_post_draw
		var rows=[]
		var stamp=Time.get_ticks_usec()
		for i in COUNT:
			animate(scene,i)
			await RenderingServer.frame_post_draw
			var now=Time.get_ticks_usec()
			rows.append([scene,i,now-stamp,
				int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
				int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
				RenderingServer.viewport_get_measured_render_time_cpu(vp),
				RenderingServer.viewport_get_measured_render_time_gpu(vp),
				OS.get_static_memory_usage(),int(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED))])
			stamp=now
		# PNG readback and file writes happen outside the timed loops.
		for row in rows: stream.store_line("%s,%d,%d,%d,%d,%.5f,%.5f,%d,%d"%row)
		var path=folder+"/"+scene+".png"
		var result=root.get_texture().get_image().save_png(path)
		assert(result==OK)
		print("captured ",scene)
	stream.close()
	var info={"godot":Engine.get_version_info().string,"cpu":OS.get_processor_name(),
		"gpu":RenderingServer.get_video_adapter_name(),"viewport":str(root.size),
		"warmup":WARM,"samples":COUNT}
	var meta=FileAccess.open(folder+"/device.json",FileAccess.WRITE)
	meta.store_string(JSON.stringify(info))
	meta.close()
	land.free()
	quit()
