extends Node3D
const HUD=preload("res://overlay.gd")
const Art=preload("res://island.gd")
var art=Art.new()
var cam=Camera3D.new()
var session=preload("res://fusion.gd").new()
var ai=preload("res://ai.gd").new()
var link=preload("res://link_session.gd").new()
var slot="user://archipelago52"
var g
var hud
var music=AudioStreamPlayer.new()
var low=false
var recording=false
var bodies={}
var monsters={}
var effects=[]
var sparks=[]
var particles=[]
var t=0.0
var yaw=0.0
var tilt=0.0
var boom=6.2
var finger=-1
var orbit=-1
var held=-1
var start=Vector2.ZERO
var stick=Vector2.ZERO
var look=Vector2.ZERO
var page=""
var person=""
var banner=""
var expires=0.0
var fields=[]
var frozen=false
var sample=0
var frames=0
var monitored=0.0
var talk_log=""
var residents=[]

func connect_game():
	g=session.g
	g.notice.connect(func(line,_sfx): say(line))
	g.council.applied.connect(func(id,kind,choice,source,line):
		print("CHOICE ",id," ",kind," ",source," ",choice," ",line)
		if kind=="chat" or id==person:
			talk_log=g.guild.tag(id)+" · "+source_name(source)+"  "+line
			say(talk_log)
	)
	g.plan_request=func(id):return g.council.dispatch(g,ai,id)

func source_name(origin):
	if origin=="云端" and ai.model_name.begins_with("MLX"): return "本机模型"
	return origin

func _ready():
	if not session.open(slot):
		push_error("Snapshot unavailable")
		set_process(false)
		return
	connect_game()
	add_child(ai)
	ai.start_pool()
	ai.plan_resolved.connect(func(id,kind,ok):
		g.council.resolved(g,id,kind,ok)
		if not ok and kind=="chat":
			talk_log="未采纳 · "+ai.failure
			say(talk_log)
	)
	ai.reply.connect(func(line):say(line))
	if slot=="user://archipelago52": link.setup(ai)
	low=OS.get_name()=="Android" or "low" in OS.get_cmdline_user_args()
	if FileAccess.file_exists("user://quality52") and not recording: low=FileAccess.get_file_as_string("user://quality52")=="low"
	art.economy=low
	if low: get_viewport().scaling_3d_scale=.76
	art.build(self,g)
	add_child(cam)
	cam.current=true
	cam.fov=62
	cam.far=255
	var layer=CanvasLayer.new()
	add_child(layer)
	hud=HUD.new()
	hud.game=self
	layer.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter=Control.MOUSE_FILTER_IGNORE
	for i in 2:
		var box=LineEdit.new()
		box.add_theme_font_override("font",preload("res://NotoSansSC.ttf"))
		box.add_theme_font_size_override("font_size",24)
		box.max_length=220
		box.secret=i==1
		box.hide()
		hud.add_child(box)
		fields.append(box)
	for i in (8 if low else 28):
		particles.append(art.part(self,"box","ffd7ca" if i%2 else "ffeaa4",Vector3.ZERO,Vector3(.11,.025,.09)))
	add_child(music)
	music.stream=preload("res://first_snow.ogg")
	music.volume_db=-16
	music.finished.connect(func(): music.play())
	if DisplayServer.get_name()!="headless": music.play()
	build_cast()
	sample=Time.get_ticks_usec()
	if g.s.clock<1: show_page("welcome")
	update_view(.1)
	print("START quality=","low" if low else "full"," world=",g.s.world)

func build_cast():
	bodies.player=art.person(Art.project(g.s.p.pos),"16669d",true)
	for id in g.guild.IDS:
		var p=g.guild.actor(g.s,id)
		var model=art.person(Art.project(p.pos),g.People.R.COLOR[id].trim_prefix("#"),false)
		bodies[id]=model
		if id=="xiu": art.part(model[1],"cone","e8b256",Vector3.UP*2,Vector3(1.32,.57,1.32))
		if id=="lian": art.part(model[1],"box","bd6439",Vector3(0,1,.52),Vector3(.7,.82,.48))
		if id=="yan": art.part(model[1],"pole","78ffff",Vector3(.49,1.35,0),Vector3(.09,2.65,.09))
		if id=="wan": art.part(model[1],"ball","feb0bc",Vector3(.31,1.91,-.17),Vector3.ONE*.38)
	for i in 6:
		var node=Node3D.new()
		add_child(node)
		art.part(node,"skirt",["d79a6c","6185a8","5aa992"][i%3],Vector3.UP*.64,Vector3(.63,1.19,.55))
		art.part(node,"ball","ffcd9f",Vector3.UP*1.38,Vector3.ONE*.6)
		art.part(node,"cone","e4ad51",Vector3.UP*1.73,Vector3(.96,.45,.96))
		residents.append(node)
	for id in g.sea.FOES:
		var m=g.by_id(id)
		var monster=Node3D.new()
		add_child(monster)
		monsters[id]=monster
		var col={"reef_crab":"e25047","reef_eel":"7849bc","reef_manta":"227fad","reef_mother":"9f3663"}[id]
		var big=id=="reef_mother"
		monster.scale=Vector3.ONE*(1.65 if big else 1)
		art.part(monster,"ball",col,Vector3.UP*.84,Vector3(1.92,1.43,1.55))
		for side in [-1,1]:
			art.part(monster,"cone","ffab56",Vector3(.61*side,1.56,0),Vector3(.51,1.08,.52),Vector3(0,0,-.35*side))
			art.part(monster,"ball","ffeaa4",Vector3(.31*side,.99,-.74),Vector3(.26,.22,.18))
			for j in 3:
				art.part(monster,"cone",col,Vector3(side*(1.1+j*.14),.48+j*.13,j*.42-.35),Vector3(.62,1.22,.48),Vector3(0,0,side*1.1))
		if id=="reef_eel":
			for j in 5: art.part(monster,"ball",col,Vector3(0,.67-j*.07,.7+.39*j),Vector3.ONE*(.92-.13*j))

func audio(id):
	if DisplayServer.get_name()=="headless": return
	var sound=AudioStreamPlayer.new()
	add_child(sound)
	sound.stream=load("res://"+id+".wav")
	sound.volume_db=-9
	sound.finished.connect(sound.queue_free)
	sound.play()

func say(line):
	if line=="": return
	banner=str(line)
	expires=t+4.8

func show_page(key):
	page=key
	finger=-1
	held=-1
	orbit=-1
	stick=Vector2.ZERO
	for box in fields:
		box.release_focus()
		box.hide()
		box.clear()
	if key=="link":
		fields[0].placeholder_text="游戏网关 https://…"
		fields[1].placeholder_text="游戏连接令牌"
		for box in fields: box.show()
	if key=="talk":
		session.nav=""
		fields[0].placeholder_text="输入想对"+g.guild.tag(person)+"说的话"
		fields[0].show()
	hud.queue_redraw()

func speak(text):
	if text=="" or person=="" or not g.in_reach(g.guild.actor(g.s,person).pos,3.2):
		say("走近一些再开口")
		return
	if ai.mode!="":
		var status=ai.pool.ask(ai,g,person,text)
		say("等对方回应…" if status in ["queued","sent"] else "暂时无法传话 · "+status)
		talk_log=banner
	else:
		if text=="一起去书房救人吧" and person in g.People.R.ISLAND and g.People.on_duty(g,person):
			var f=g.s.folk[person]
			if f.actor.hp>=45 and f.shore.partner=="" and f.shore.effort>0 and f.trust.get("player",0)>=0:
				if g.Actions.execute(g,"join",person).ok:
					talk_log=g.guild.tag(person)+" · 本地  好，一起去！"
					say(talk_log)
					return
			talk_log="本地 · 这趟有约，稍后再试"
		elif text=="买一份行粮" and person in g.People.R.ISLAND and g.council.Intents.chat(g,person):
			if not g.council.Intents.apply(g,person,"chat","ration","收好行粮。","本地"): talk_log="本地 · 现在不能交易"
		elif not g.council.local_chat(g,person,text): talk_log="本地 · 现在不方便谈"
		say(talk_log)
	fields[0].clear()

func proof():
	session.proof()

func do_action(key):
	var s=g.s
	if key.begins_with("go:"):
		session.order(key.substr(3))
		show_page("")
		return
	match key:
		"back": show_page("")
		"map","link","welcome","bag","more": show_page(key)
		"talk":
			person=session.person()
			if person=="":
				say("靠近旅人交谈 · 海图可追踪岛民")
				return
			talk_log=g.guild.state(g,person)
			show_page("talk")
		"send": speak(fields[0].text.strip_edges())
		"accept":
			var reply=g.Actions.execute(g,"accept_sail",person)
			talk_log=reply.message
			if reply.ok: session.order("cache")
		"invite": speak("一起去书房救人吧")
		"trade": speak("买一份行粮")
		"ask": speak("你准备去哪？")
		"pair":
			if link.begin(ai,fields[0].text.strip_edges(),fields[1].text.strip_edges(),link.available):
				fields[1].clear()
			say(link.info)
		"forget": link.drop_link(ai,true)
		"align": yaw=0.0;tilt=0.0
		"stop": session.nav=""
		"reload":
			ai.invalidate()
			g.guild.pending.clear()
			if session.open(slot):
				connect_game()
				say("已读回 · "+str(int(g.s.clock))+" 秒")
				proof()
			show_page("")
		"save":
			say("旅程已保存" if g.save() else "保存失败")
			proof()
			show_page("")
		"quality":
			var file=FileAccess.open("user://quality52",FileAccess.WRITE)
			if file:
				file.store_string("high" if low else "low")
				file.close()
				if g.save(): get_tree().reload_current_scene.call_deferred()
		"sword":
			if g.Actions.execute(g,"sword").ok: audio("sword")
		"magic":
			if g.Actions.execute(g,"fire").ok: audio("spell_bolt")
			else: say("走近魔物，或等精力恢复")
		"dash":
			g.dodge(direction())
			if s.roll>0: audio("dodge")
		_:
			if key=="use":
				key={"first":"first","second":"second","sail":"sail","pool":"salt","well":"rest","trade":"sell","cache":"read"}.get(session.site(),"")
				if key=="":
					show_page("bag")
					return
			say(session.use(key))
			show_page("")
			audio("seal")

func _notification(what):
	if g==null: return
	if what in [NOTIFICATION_WM_CLOSE_REQUEST,NOTIFICATION_WM_GO_BACK_REQUEST]:
		if what==NOTIFICATION_WM_GO_BACK_REQUEST and page!="":
			show_page("")
			return
		g.save()
		get_tree().quit()
	if what==NOTIFICATION_APPLICATION_PAUSED:
		frozen=true
		g.save()
		show_page("")
	if what==NOTIFICATION_APPLICATION_RESUMED:
		frozen=false
		sample=Time.get_ticks_usec()
		frames=0

func _input(e):
	if hud==null: return
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode==KEY_ESCAPE: show_page("");return
		if fields.any(func(v):return v.has_focus()):
			if page=="talk" and e.keycode==KEY_ENTER: do_action("send")
			return
		if e.keycode in [KEY_M,KEY_J,KEY_K,KEY_SPACE,KEY_E,KEY_F,KEY_C]:
			do_action({KEY_M:"map",KEY_J:"sword",KEY_K:"magic",KEY_SPACE:"dash",KEY_E:"use",KEY_F:"talk",KEY_C:"align"}[e.keycode])
	if e is InputEventScreenTouch or (e is InputEventMouseButton and e.button_index==1 and e.device!=-1):
		var i=e.index if e is InputEventScreenTouch else 50
		if not e.pressed:
			if finger==i: stick=Vector2.ZERO;finger=-1
			if held==i: held=-1
			if orbit==i: orbit=-1
			return
		for key in hud.buttons:
			if hud.buttons[key].has_point(e.position):
				if key=="sword": held=i
				do_action(key)
				return
		if page!="": return
		if e.position.x<hud.size.x*.42:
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
			tilt=clampf(tilt+(e.position.y-look.y)*.012,-1.5,3.6)
			look=e.position

func direction():
	var v=stick if finger>=0 else Input.get_vector("ui_left","ui_right","ui_up","ui_down")
	if Input.is_physical_key_pressed(KEY_W): v.y=-1
	if Input.is_physical_key_pressed(KEY_S): v.y=1
	if Input.is_physical_key_pressed(KEY_D): v.x=1
	if Input.is_physical_key_pressed(KEY_A): v.x=-1
	var d=Vector3(v.x,0,v.y).limit_length().rotated(Vector3.UP,yaw)
	return Vector2(-d.z,d.x)

func camera(dt):
	var p=bodies.player[0].position
	if session.nav!="" and orbit<0 and session.last.distance_to(g.s.p.pos)>.002:
		var v=p-Art.project(session.last)
		yaw=lerp_angle(yaw,atan2(-v.x,-v.z),minf(1,dt*3.1))
	var back=Vector3(sin(yaw),0,cos(yaw))
	var desired=6.1
	for i in 14:
		var dist=.65+i*.44
		var probe=p+back*dist
		for q in art.blockers:
			if absf(probe.x-q.x)<1.58 and absf(probe.z-q.z)<3.35: desired=minf(desired,maxf(3.25,dist-.64))
	boom=minf(desired,boom+dt*6)
	cam.position=p+back*boom+Vector3.UP*(2.1+(2.35+tilt)*boom/6.1)
	cam.look_at(p+Vector3.UP*1.44-back*1.35)
	# Hide entire roof or gate batches between the camera and the focal point.
	for section in art.sections:
		var box=Rect2(Vector2(section[0].x,section[0].z)-section[1],2*section[1])
		var show=true
		for i in 14:
			var test=p+back*(.25+i*boom/13.0)
			if box.has_point(Vector2(test.x,test.z)):
				show=false
				break
		for part in section[2]: part.visible=show
	for id in bodies:
		if id=="player": continue
		var n=bodies[id][0]
		if n.visible and n.position.distance_to(cam.position-Vector3.UP*1.75)<2.42: n.visible=false

func update_view(dt):
	var s=g.s
	for id in bodies:
		var model=bodies[id]
		var node=model[0]
		var a=s.p if id=="player" else g.guild.actor(s,id)
		node.visible=a.pos.x>123 and a.pos.distance_to(s.p.pos)<(19 if low else 32)
		if not node.visible: continue
		var at=Art.project(a.pos)
		var moving=at.distance_to(node.position)>.001
		node.position=at
		if a.look.length()>.1: node.rotation.y=lerp_angle(node.rotation.y,atan2(-a.look.y,a.look.x),minf(1,dt*12))
		var step=sin(t*13)*.65 if moving else 0.0
		var torso=model[1]
		torso.position.y=absf(step)*.13+sin(t*3)*.024
		torso.rotation.x=-1.21 if a.hp<=0 else -.62 if id=="player" and s.roll>0 else -.19 if a.hurt>0 else 0.0
		torso.rotation.y=a.swing*5
		for j in 4: model[2][j].rotation.x=step*(1 if j in [0,3] else -1)
		model[2][3].rotation.z=1.1 if a.cast>0 else a.swing*6
		if a.cast>0: model[2][3].rotation.x=1.24
	for i in residents.size():
		var at=g.sea.folk.resident_pos(s.sea.homes[i],i)
		var node=residents[i]
		node.visible=at.distance_to(s.p.pos)<18 and at.distance_to(s.p.pos)>1.55 and g.map.open(at)
		if node.visible:
			node.position=Art.project(at)+Vector3.UP*.04*sin(t*2+i)
			node.rotation.y=sin(t*.6+i)
	for id in monsters:
		var m=g.by_id(id)
		var node=monsters[id]
		node.visible=m.hp>0
		if not node.visible: continue
		node.position=Art.project(m.pos)+Vector3.UP*(.16+.18*sin(t*4))
		var v=m.pos.direction_to(s.p.pos)
		node.rotation.y=atan2(-v.y,v.x)
		node.rotation.z=.24 if m.hurt>0 else sin(t*6)*.05
	var count=0
	for orb in s.missiles+s.shots:
		if orb.pos.distance_to(s.p.pos)>17: continue
		if count>=sparks.size(): sparks.append(art.part(self,"ball",Art.GOLD,Vector3.ZERO,Vector3.ONE*.64))
		var obj=sparks[count]
		obj.visible=true
		obj.position=Art.project(orb.pos)+Vector3.UP
		obj.mesh=art.model("ball","e791ff" if orb.has("v") and not orb.has("range") else "ffb43d")
		count+=1
	for i in range(count,sparks.size()): sparks[i].visible=false
	var used=0
	for e in s.effects+[{"pos":g.sea.center,"ttl":g.sea.ring-s.clock,"span":.75,"kind":"tide"}]:
		if e.ttl<=0 or e.pos.distance_to(s.p.pos)>14: continue
		var radius=(1-e.ttl/e.span)*2.4+.5
		for j in 12:
			if used>=effects.size(): effects.append(art.part(self,"box",Art.GOLD,Vector3.ZERO,Vector3.ONE*.21))
			var part=effects[used]
			part.mesh=art.model("box","78ffff" if e.kind=="tide" else "ffeaa4")
			part.visible=true
			part.position=Art.project(e.pos)+Vector3(sin(j*PI/6+t)*radius,.44+sin(radius)*.65,cos(j*PI/6+t)*radius)
			used+=1
	for i in range(used,effects.size()): effects[i].visible=false
	for i in particles.size():
		var q=particles[i]
		q.position=bodies.player[0].position+Vector3(fposmod(t*.87+i*12.7,22)-11,6-fposmod(t*.66+i*3.4,6),sin(i*7+t*.3)*10)
		q.rotation.z=t+i
	camera(dt)

func _process(dt):
	if frozen or not g: return
	frames+=1
	var now=Time.get_ticks_usec()
	if now-sample>=3000000:
		print("FPS ",snapped(frames*1000000.0/(now-sample),.01)," draws=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," clock=",int(g.s.clock)," site=",session.area)
		sample=now
		frames=0
	t+=dt
	link.tick(ai,Time.get_ticks_msec())
	ai.pool.poll(ai,g)
	if page=="":
		if ai.mode!="": g.council.tick(g,ai)
		var old=g.s.p.hp
		var swings=g.s.p.swing
		session.walk(minf(dt,.09),direction(),held>=0)
		if g.s.p.hp<old: audio("hit")
		if g.s.p.swing>swings and held>=0: audio("sword")
		if t>=monitored:
			monitored=t+60.0
			session.proof()
	update_view(minf(.09,dt))
	hud.queue_redraw()
