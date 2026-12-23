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
var hp=0
var energy=0.0
var enemy=0
var phase=0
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
var monitor_time=0
var frames=0
var held=-1
var measured=0.0
var distance_walked=0.0
var frozen=false
var recording=false
var motes=[]

var slot="user://copy51"
var session=preload("res://fusion.gd").new()
var post=Vector3(3.3,0,13.93)
var light_mode=false
var shot_nodes=[]
var obstacles=[]
var cam_length=4.7

func _ready():
	if not session.open(slot):
		push_error("No valid isolated snapshot")
		set_process(false)
		return
	light_mode=OS.get_name()=="Android" or "low" in OS.get_cmdline_user_args()
	if FileAccess.file_exists("user://quality.txt"):
		light_mode=FileAccess.get_file_as_string("user://quality.txt")=="low"
	art.economy=light_mode
	if light_mode: get_viewport().scaling_3d_scale=.7
	for sign_ in [-1,1]:
		for z in [3.6,-12.4]: obstacles.append(Vector3(sign_*3,0,z))
		for z in [5,10,15,-17,-12,-7]: obstacles.append(Vector3(sign_*2.48,0,z))
	art.build(self)
	for i in (6 if light_mode else 28):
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
	for i in 9:
		var dot=art.part(self,"ball","ffa642" if i<4 else "ea69ff",Vector3.ZERO,Vector3.ONE*.4)
		dot.visible=false
		shot_nodes.append(dot)
	obstacles.append(post)
	art.part(self,"box","b03323",Vector3(3.3,.77,13.93),Vector3(.83,1.54,.59))
	art.part(self,"box","ffeabd",Vector3(3.3,1.16,13.93),Vector3(.59,.14,.61))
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
	read_world()
	yaw=PI if phase>=3 else 0.0
	camera()
	print("QUALITY ", "low" if light_mode else "full"," slot=",slot)
	session.proof()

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
	return [guide.position,beast.position,Vector3(0,0,-14.46),post,post][phase]

func read_world():
	var g=session.g
	var s=g.s
	var ally=s.folk.lian.actor
	var m=g.by_id("reef_eel")
	hp=s.p.hp
	energy=s.energy
	enemy=m.hp
	coin=s.reach.credit
	phase=session.phase
	hero.position=session.project(s.p.pos)
	guide.position=session.project(ally.pos)
	# Lateral formation only affects the model, never attack or visibility tests.
	if session.phase>0:
		var right=Vector3(cos(yaw),0,-sin(yaw))
		var gap=(guide.position-hero.position).dot(right)
		if absf(gap)<1.18 and guide.position.distance_to(hero.position)<4.5:
			var side=-1.0 if absf(guide.position.x-right.x)<1.8 else 1.0
			guide.position+=right*(side*1.18-gap)
	beast.visible=m.hp>0
	beast.position=session.project(m.pos)+Vector3.UP*(1.04+sin(t*3)*.13)
	hurt=m.hurt
	beast.scale=Vector3.ONE*(1.12 if hurt>.5 else 1.0)
	beast.rotation.y=atan2(m.aim.y,-m.aim.x)
	warning=m.warn
	attack=s.p.swing
	inv=s.roll
	roll=s.dodge
	spell=s.spell_cd
	for i in shot_nodes.size():
		var row=s.missiles if i<4 else s.shots
		var j=i if i<4 else i-4
		var dot=shot_nodes[i]
		dot.visible=j<row.size()
		if dot.visible: dot.position=session.project(row[j].pos)+Vector3.UP*1.03
	flame.visible=phase==2 or ally.cast>0
	if ally.cast>0:
		flame.position=guide.position+Vector3.UP*2
		if enemy>0 and not light_mode and effects.is_empty():
			var ray=art.part(self,"box","78ffff",(flame.position+beast.position)/2,Vector3(.085,.085,flame.position.distance_to(beast.position)))
			ray.look_at(beast.position)
			effects.append([ray,t+.075])
	else: flame.position=Vector3(0,1.56+sin(t*3)*.13,-14.46)

func face(pos):
	var d=pos-hero.position
	if d.length_squared()>.001: hero.rotation.y=atan2(-d.x,-d.z)

func act(what):
	if frozen: return
	var g=session.g
	if what=="again" and phase==4:
		var fresh="user://replay-"+Crypto.new().generate_random_bytes(6).hex_encode()
		if session.open(fresh):
			session.actor_hits=0
			read_world()
			yaw=0.0
			hero.rotation.y=0.0
			say("新副本 · 已保留上次旅程")
		return
	if what=="quality":
		var file=FileAccess.open("user://quality.txt",FileAccess.WRITE)
		if file:
			file.store_string("high" if light_mode else "low")
			file.close()
			session.save()
			get_tree().reload_current_scene.call_deferred()
		return
	if what=="use":
		var previous=phase
		say(session.use())
		read_world()
		if previous==2 and phase==3:
			yaw=PI
			face(post)
		audio("seal")
	elif phase==1:
		if what=="dash" and roll<=0:
			var d=Vector2(-move.z,move.x) if move.length()>.1 else Vector2.LEFT
			if absf(hero.position.x)>1.25: d.y=0
			g.dodge(d)
			if g.s.roll>0: audio("dodge")
		elif what=="magic" and spell<=0:
			if g.Actions.execute(g,"fire").ok:
				print("PLAYER spell=fire energy=",g.s.energy)
				face(beast.position)
				audio("spell_bolt")
			else: say("靠近桥上的刺鳗，再用火球")
		elif what=="sword" and g.Actions.execute(g,"sword").ok:
			face(beast.position)
			audio("sword")

func reset():
	if session.reload():
		read_world()
		yaw=PI if phase>=3 else 0.0
		say("已回到上一次保存的位置")

func _notification(what):
	if what==NOTIFICATION_WM_CLOSE_REQUEST or what==NOTIFICATION_WM_GO_BACK_REQUEST:
		session.save()
		get_tree().quit()
	if what==NOTIFICATION_APPLICATION_PAUSED:
		session.save()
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
	var desired=4.85
	for q in obstacles:
		var rel=q-p
		var along=rel.dot(back)
		if along<.6 or along>5.6: continue
		var across=(rel-back*along).length()
		if across<.79: desired=minf(desired,maxf(1.12,along-.76))
	cam_length=minf(desired,cam_length+.09)
	cam.position=p+Vector3.UP*(1.66+(1.48+tilt)*cam_length/4.85)+back*cam_length
	cam.look_at(p+Vector3.UP*1.38-back*1.5)

func limit_motion(dir,dt):
	var p=hero.position
	var dest=p+dir*dt*6.3
	var span=1.82 if dest.z<4.9 and dest.z> -5.6 else 3.83
	if absf(dest.x)>span:
		if absf(p.x)>span: dir.z=0
		if dir.x*p.x>0: dir.x=0
	if (dest.z>16.7 and dir.z>0) or (dest.z< -15.3 and dir.z<0): dir.z=0
	for q in obstacles:
		if dest.distance_to(q)<.63 and dir.dot(q-p)>0:
			dir=dir.slide((p-q).normalized())
	return dir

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
	for pair in effects.duplicate():
		if t>pair[1]:
			pair[0].queue_free()
			effects.erase(pair)
	var raw=stick if finger>=0 else Input.get_vector("ui_left","ui_right","ui_up","ui_down")
	if Input.is_physical_key_pressed(KEY_W): raw.y=-1
	if Input.is_physical_key_pressed(KEY_S): raw.y=1
	if Input.is_physical_key_pressed(KEY_D): raw.x=1
	if Input.is_physical_key_pressed(KEY_A): raw.x=-1
	if inv<=.07:
		move=Vector3(raw.x,0,raw.y).limit_length().rotated(Vector3.UP,yaw)
		if move.length()>.08: face(hero.position+move)
	var clamped=limit_motion(move,dt)
	var before=hero.position
	var prev_phase=phase
	var prev_hp=hp
	var prev_cd=session.g.s.p.cd
	session.advance(dt,Vector2(-clamped.z,clamped.x),held>=0 and phase==1)
	read_world()
	if prev_phase==1 and phase==2: say("刺鳗退了 · 到蓝灯前取船员的信")
	if hp<prev_hp: audio("hit")
	if session.g.s.p.cd>prev_cd: audio("sword")
	distance_walked+=before.distance_to(hero.position)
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
	var ally=session.g.s.folk.lian.actor
	for j in 4: npc[2][j].rotation.x=sin(t*12)*(.51 if ally.walk else 0.0)*(1 if j in [0,3] else -1)
	if ally.cast>0 or ally.swing>0: npc[2][3].rotation.x=1.5
	for i in motes.size():
		var particle=motes[i]
		particle.position=Vector3(6*sin(7*i+t*.48),fposmod(i*1.47-t*1.2,6),14-fposmod(2.26*i+t*.48,29))
		particle.rotation=Vector3(t*3+i,t+i*2,0)
	if hero.position.distance_to(guide.position)<6:
		var d=guide.position-(beast.position if phase==1 else hero.position)
		guide.rotation.y=lerp_angle(guide.rotation.y,atan2(d.x,d.z),minf(dt*5,1))
	camera()
	hud.queue_redraw()

func proof(): session.proof()
