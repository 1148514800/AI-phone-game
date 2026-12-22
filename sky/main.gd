extends Node3D
const HUD=preload("res://overlay.gd")
var art=preload("res://island.gd").new()
var cam=Camera3D.new()
var hero
var guide
var npc
var joints
var torso
var beast=Node3D.new()
var hud
var flame
var t=0.0
var hp=100
var energy=100.0
var enemy=154
var phase=0
var timer=0.0
var warning=0.0
var hurt=0.0
var attack=0.0
var spell=0.0
var roll=0.0
var inv=0.0
var yaw=0.0
var tilt=0.0
var stick=Vector2.ZERO
var finger=-1
var orbit=-1
var start=Vector2.ZERO
var look=Vector2.ZERO
var move=Vector3.ZERO
var banner=""
var show_until=0.0
var effects=[]
var music=AudioStreamPlayer.new()
var coin=0
var spent=0
var monitor_time=0
var frames=0
var held=-1
var measured=0.0
var distance_walked=0.0
var frozen=false
var recording=false
var motes=[]

func _ready():
	if OS.get_name()=="Android":
		get_viewport().scaling_3d_scale=.7
	art.build(self)
	for i in 28:
		motes.append(art.part(self,"box","ffb4c1",Vector3.ZERO,Vector3(.10,.015,.17)))
	var model=art.person(Vector3(0,0,15.6),"236690",true)
	hero=model[0]
	torso=model[1]
	joints=model[2]
	npc=art.person(Vector3(-1.34,0,10.2),"9b3650",false)
	guide=npc[0]
	guide.rotation.y=-2.9
	add_child(beast)
	beast.position=Vector3(0,0,-8)
	art.part(beast,"ball","6c396a",Vector3.ZERO,Vector3(2,1.45,1.7))
	for i in [-1,1]:
		art.part(beast,"cone","db5345",Vector3(.58*i,.91,0),Vector3(.58,1.04,.59),Vector3(0,0,-.3*i))
		art.part(beast,"box","ffd476",Vector3(.37*i,.11,.793),Vector3(.4,.18,.1),Vector3(0,0,.37*i))
		art.part(beast,"ball","ae4169",Vector3(1.11*i,-.1,.28),Vector3(.63,.72,.74))
	art.part(beast,"box","78ffff",Vector3(0,.55,.66),Vector3(.31,.31,.12),Vector3(0,0,.78))
	flame=art.part(self,"ball","78ffff",Vector3(0,1,-14.45),Vector3.ONE*.47)
	add_child(cam)
	cam.current=true
	cam.fov=57
	var layer=CanvasLayer.new()
	add_child(layer)
	hud=HUD.new()
	hud.game=self
	layer.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(music)
	music.stream=preload("res://first_snow.ogg")
	music.volume_db=-14
	music.finished.connect(func(): music.play())
	if DisplayServer.get_name()!="headless": music.play()
	monitor_time=Time.get_ticks_usec()
	camera()

func audio(id):
	var sound=AudioStreamPlayer.new()
	add_child(sound)
	sound.stream=load("res://"+id+".wav")
	sound.volume_db=-7
	sound.finished.connect(sound.queue_free)
	sound.play()

func say(line):
	banner=line
	show_until=t+3.6

func goal():
	return [guide.position,beast.position,flame.position,guide.position,guide.position][phase]

func face(pos):
	var d=pos-hero.position
	if d.length_squared()>.001: hero.rotation.y=atan2(-d.x,-d.z)

func act(what):
	if frozen: return
	var p=hero.position
	var dist=p.distance_to(beast.position)
	if what=="use":
		if p.distance_to(goal())>3.1:
			say("再走近一点 · 跟着金色菱形")
			return
		if phase==0:
			say("涟青　海雾里有守潮兽。帮我点亮桥那头的灯。")
			phase=1
		elif phase==1:
			say("先放蓝焰，靠近后挥剑，红圈亮时闪避。")
			return
		elif phase==2:
			phase=3
			yaw=PI
			face(guide.position)
			say("潮灯亮了 · 带潮芯回桥南，找涟青")
		elif phase==3:
			coin=3
			phase=4
			say("涟青　认得回家的路了。收下这三枚灯铢吧。")
		elif coin>0:
			coin-=1
			spent+=1
			hp=100
			say("买了碗热米汤，生命恢复。")
		else:
			reset()
			return
		audio("seal")
	elif what=="dash" and roll<=0 and energy>=16:
		energy-=16
		roll=.88
		inv=.36
		if stick.length()<.1: move=hero.basis.z if phase==1 else -hero.basis.z
		audio("dodge")
	elif what=="magic" and spell<=0:
		if phase!=1 or dist>13:
			say("蓝焰需要 13 步内有守潮兽")
			return
		if energy<22: return
		energy-=22
		spell=1.1
		face(beast.position)
		var orb=art.part(self,"ball","78ffff",p+Vector3.UP*1.35,Vector3.ONE*.47)
		effects.append({"orb":orb,"ttl":1.25})
		audio("spell_bolt")
	elif what=="sword" and attack<=0:
		attack=.41
		audio("sword")
		if phase==1 and dist<3.25:
			face(beast.position)
			damage(23)

func damage(n):
	if phase!=1: return
	hurt=.21
	enemy=maxi(enemy-n,0)
	if enemy==0:
		show_until=0
		beast.visible=false
		phase=2
		warning=0.0
		say("拾得潮芯 · 继续向前，点亮神社前的潮灯")

func reset():
	hero.position=Vector3(0,0,15.6)
	hero.rotation.y=0
	beast.position=Vector3(0,0,-8)
	beast.visible=true
	hp=100
	energy=100
	enemy=154
	warning=0
	phase=0
	yaw=0
	coin=0
	spent=0
	show_until=0
	for e in effects: e.orb.queue_free()
	effects.clear()

func _notification(what):
	if what==NOTIFICATION_APPLICATION_PAUSED:
		frozen=true
		stick=Vector2.ZERO
		finger=-1
		held=-1
		orbit=-1
	elif what==NOTIFICATION_APPLICATION_RESUMED:
		frozen=false
		monitor_time=Time.get_ticks_usec()
		frames=0

func _input(e):
	if hud==null: return
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_E: act("use")
			KEY_J: act("sword")
			KEY_K: act("magic")
			KEY_SPACE: act("dash")
			KEY_R: reset()
			KEY_C: yaw=0
	if e is InputEventScreenTouch or (e is InputEventMouseButton and e.button_index==1 and e.device!=-1):
		var i=e.index if e is InputEventScreenTouch else 50
		if not e.pressed:
			if i==finger:
				finger=-1
				stick=Vector2.ZERO
			if i==orbit: orbit=-1
			if i==held: held=-1
			return
		for key in hud.buttons:
			if e.position.distance_to(hud.buttons[key])<62:
				if key=="sword": held=i
				if key=="align": yaw=PI if phase>=3 else 0.0
				else: act(key)
				return
		if e.position.x<hud.size.x*.42 and finger<0:
			start=e.position
			finger=i
		else:
			look=e.position
			orbit=i
	if e is InputEventScreenDrag or (e is InputEventMouseMotion and e.device!=-1):
		var i=e.index if e is InputEventScreenDrag else 50
		if i==finger: stick=((e.position-start)/85.0).limit_length()
		if i==orbit:
			yaw-=(e.position.x-look.x)*.005
			tilt=clampf(tilt+(e.position.y-look.y)*.012,-1.15,3)
			look=e.position

func camera():
	var p=hero.position
	var back=Vector3(sin(yaw),0,cos(yaw))
	cam.position=p+Vector3.UP*(3.27+tilt)+back*5
	cam.look_at(p+Vector3.UP*1.48-back*1.75)

func patrol(dt):
	var d=hero.position-beast.position
	d.y=0
	if warning>0:
		warning-=dt
		if warning<=0:
			timer=1.85
			if d.length()<3.85 and inv<=0:
				hp-=20
				audio("hit")
				say("守潮兽掀起环浪 · 红圈收拢时闪避")
				if hp<=0: reset()
	elif d.length()<12:
		if d.length()>2.2: beast.position+=d.normalized()*dt*2.1
		elif timer<=0: warning=1.25
	beast.rotation.y=atan2(d.x,d.z)
	beast.scale=Vector3.ONE*(1.14 if hurt>0 else 1.0)
	beast.position.y=1.04+sin(t*3)*.15

func _process(delta):
	if frozen: return
	var dt=minf(delta,.09)
	t+=dt
	frames+=1
	var now=Time.get_ticks_usec()
	if now-monitor_time>=3000000:
		measured=frames*1000000.0/(now-monitor_time)
		print("SKY fps=%.2f phase=%d hp=%d energy=%.1f z=%.2f draws=%d static_mib=%.1f"%[measured,phase,hp,energy,hero.position.z,Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),OS.get_static_memory_usage()/1048576.0])
		monitor_time=now
		frames=0
	attack-=dt
	spell-=dt
	timer-=dt
	hurt-=dt
	roll-=dt
	inv-=dt
	if spell<.35: energy=minf(100,energy+dt*11)
	var raw=stick if finger>=0 else Input.get_vector("ui_left","ui_right","ui_up","ui_down")
	if Input.is_physical_key_pressed(KEY_W): raw.y=-1
	if Input.is_physical_key_pressed(KEY_S): raw.y=1
	if Input.is_physical_key_pressed(KEY_D): raw.x=1
	if Input.is_physical_key_pressed(KEY_A): raw.x=-1
	if inv<=.07:
		move=Vector3(raw.x,0,raw.y).limit_length().rotated(Vector3.UP,yaw)
		if move.length()>.08: face(hero.position+move)
	var step=move*dt*(10 if inv>.07 else 4.55)
	var dest=hero.position+step
	dest.z=clampf(dest.z,-15.1,16.9)
	if absf(dest.x)>2.0 and dest.z<2.88 and dest.z> -4.8:
		if absf(hero.position.x)>2.0: dest.z=hero.position.z
		else: dest.x=clampf(dest.x,-2.,2.)
	if phase==1 and inv<=0:
		var delta_flat=(dest-beast.position)*Vector3(1,0,1)
		if delta_flat.length()<1.86:
			dest=beast.position*Vector3(1,0,1)+delta_flat.normalized()*1.86
	if dest.distance_to(guide.position)<.82: dest=guide.position+guide.position.direction_to(dest)*.82
	dest.x=clampf(dest.x,-4.35,4.35)
	hero.position=dest
	distance_walked+=step.length()
	var stride=sin(distance_walked*2.65)*minf(1,move.length()*2)
	torso.position.y=.03+abs(stride)*.077+sin(t*4)*.019
	torso.rotation.x=-.25 if inv>0 else 0
	npc[1].position.y=.048*sin(t*3)
	for j in 4: joints[j].rotation.x=stride*(.72 if j in [0,3] else -.72)
	joints[3].rotation.z=.08
	torso.rotation.y=0
	if attack>0:
		joints[3].rotation.x=1.3
		joints[3].rotation.z=attack*5.9-1.22
		torso.rotation.y=(attack-.2)*3
	if held>=0: act("sword")
	for e in effects.duplicate():
		var orb=e.orb
		orb.position=orb.position.move_toward(beast.position,dt*18)
		e.ttl-=dt
		if orb.position.distance_to(beast.position)<.62 or e.ttl<=0 or phase!=1:
			if e.ttl>0: damage(41)
			effects.erase(e)
			orb.queue_free()
	if phase==1: patrol(dt)
	for i in motes.size():
		var particle=motes[i]
		particle.position=Vector3(6*sin(7*i+t*.48),fposmod(i*1.47-t*1.2,6),14-fposmod(2.26*i+t*.48,29))
		particle.rotation=Vector3(t*3+i,t+i*2,0)
	if hero.position.distance_to(guide.position)<6:
		var d=guide.position-hero.position
		guide.rotation.y=lerp_angle(guide.rotation.y,atan2(d.x,d.z),minf(dt*5,1))
	flame.position.y=(3.95 if phase>=3 else 1.45)+sin(t*3)*.22
	flame.scale=Vector3.ONE*(.75 if phase>=3 else .47)
	camera()
	hud.queue_redraw()
