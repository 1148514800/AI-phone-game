extends Node2D
const Game=preload("res://expedition.gd")
const Land=preload("res://landscape.gd")
const Advisor=preload("res://ai.gd")
const UI=preload("res://hud.gd")
var g
var ai=Advisor.new()
var land=Land.new()
var hud=UI.new()
var page=""
var message=""
var remaining=0.0
var ai_line=""
var share=true
var limit=35
var nav_index=0
var scroll=0
var joystick=-1
var base=Vector2.ZERO
var stick=Vector2.ZERO
var held=-1
var fields=[]
var music=AudioStreamPlayer.new()
var muted=false
var song=""
var sound_bank={}
var snapshot_path="user://journey"
var paused=false
var facing=Vector2.ZERO

func orient_emulator_canvas():
	# Direct GLES presents the canvas before the ordinary final Y-flip.
	# Transform rendering only, leaving touch and LineEdit coordinates intact.
	var flip=Transform2D(Vector2.RIGHT,Vector2.UP,Vector2(0,get_viewport_rect().size.y))
	RenderingServer.viewport_set_canvas_transform(get_viewport().get_viewport_rid(),get_canvas(),flip)

func _ready():
	if OS.get_name()=="Android" and Engine.get_architecture_name()=="x86_64":
		RenderingServer.viewport_set_render_direct_to_screen(get_viewport().get_viewport_rid(),true)
		get_viewport().size_changed.connect(orient_emulator_canvas)
		orient_emulator_canvas()
	g=Game.new(snapshot_path)
	add_child(ai)
	add_child(land)
	add_child(hud)
	add_child(music)
	hud.setup(self)
	land.setup(g,hud.font)
	g.notice.connect(toast)
	g.panel.connect(show_page)
	g.sound.connect(play)
	g.decision.connect(func(prompt):
		if ai.url!="" and ai.pending.is_empty() and g.together(6): ai.request(g,prompt))
	ai.reply.connect(func(text):
		ai_line=text
		toast(text,"click"))
	for i in 2:
		var f=LineEdit.new()
		f.z_index=6
		f.add_theme_font_override("font",hud.font)
		f.add_theme_font_size_override("font_size",23)
		f.max_length=180
		f.virtual_keyboard_enabled=true
		f.secret=i==1
		f.visible=false
		f.text_submitted.connect(func(_txt):hide_keyboard())
		add_child(f)
		fields.append(f)
	music.finished.connect(func():music.play())
	set_song()
	if g.vault.damaged: show_page("damaged")
	elif g.vault.recovered: toast("最近一次存档损坏，已恢复有效记录","")
	elif not g.s.get("begun",false): show_page("title")
	else: show_page("pause")

func set_song():
	var name_="village" if g.s.p.pos.y>105 else "trail"
	if name_==song: return
	song=name_
	music.stream=load("res://audio/"+song+".ogg")
	music.volume_db=-16 if song=="trail" else -12
	music.play()

func play(id):
	if id=="" or muted: return
	if not sound_bank.has(id): sound_bank[id]=load("res://audio/"+id+".wav")
	var audio=AudioStreamPlayer.new()
	audio.stream=sound_bank[id]
	audio.volume_db=-5.0
	add_child(audio)
	audio.finished.connect(audio.queue_free)
	audio.play()

func toast(text,sfx):
	message=text
	remaining=4.4
	play(sfx)

func hide_keyboard():
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		DisplayServer.virtual_keyboard_hide()

func show_page(id):
	if g.vault.damaged: id="damaged"
	page=id
	hud.hits.clear()
	joystick=-1
	held=-1
	stick=Vector2.ZERO
	scroll=0
	nav_index=0
	hide_keyboard()
	for i in fields.size():
		var f=fields[i]
		f.release_focus()
		f.visible=id=="network" or (id=="chat" and i==0)
		if id=="network":
			f.text=ai.url if i==0 else ai.token
			f.placeholder_text="网关根地址   https://..." if i==0 else "测试账户令牌（仅本次运行）"
		elif id=="chat":
			f.text=""
			f.placeholder_text="例如，帮我开绞盘"
	hud.queue_redraw()

func _notification(what):
	if g==null or not is_node_ready(): return
	if what==NOTIFICATION_APPLICATION_PAUSED or what==NOTIFICATION_APPLICATION_FOCUS_OUT or what==NOTIFICATION_WM_CLOSE_REQUEST:
		paused=true
		ai.invalidate()
		if page!="title": show_page("pause")
		g.save()
		music.stream_paused=true
	elif what==NOTIFICATION_APPLICATION_RESUMED or what==NOTIFICATION_APPLICATION_FOCUS_IN:
		paused=false
		music.stream_paused=muted
	elif what==NOTIFICATION_WM_GO_BACK_REQUEST:
		back()

func back():
	if page=="": show_page("pause")
	elif page=="title": g.save(); get_tree().quit()
	else: show_page("")

func direction():
	var d=Vector2(int(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT))-int(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)),int(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN))-int(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)))
	return stick if joystick>=0 else d.normalized()

func _process(delta):
	if paused: return
	remaining=maxf(0,remaining-delta)
	if page=="":
		ai.poll(g)
		facing=direction()
		var left=minf(delta,0.1)
		while left>0 and page=="":
			var dt=minf(left,1.0/45)
			g.tick(dt,facing,held>=0 or Input.is_key_pressed(KEY_J))
			left-=dt
		land.update_camera()
		set_song()
	hud.queue_redraw()

func _input(e):
	if paused: return
	if e is InputEventMouse and e.device==InputEvent.DEVICE_ID_EMULATION: return
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode==KEY_ESCAPE: back()
		elif page=="":
			var shortcuts={KEY_SPACE:"dash",KEY_E:"use",KEY_Q:"water",KEY_R:"ice",KEY_M:"map",KEY_TAB:"team",KEY_H:"eat",KEY_B:"journal",KEY_J:"attack"}
			if e.keycode in shortcuts: action(shortcuts[e.keycode])
		elif page=="title" and e.keycode==KEY_ENTER: action("begin")
	if e is InputEventScreenTouch or (e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT):
		var idx=e.index if e is InputEventScreenTouch else 99
		if not e.pressed:
			if idx==joystick: joystick=-1; stick=Vector2.ZERO
			if idx==held: held=-1
			return
		for hit in hud.hits:
			if hit[0].has_point(e.position):
				if hit[1]=="attack": held=idx
				action(hit[1])
				return
		var size=get_viewport_rect().size
		if page=="" and e.position.x<size.x*0.53 and e.position.y>size.y*0.36 and joystick<0:
			joystick=idx
			base=e.position
	if e is InputEventScreenDrag or e is InputEventMouseMotion:
		var idx=e.index if e is InputEventScreenDrag else 99
		if idx==joystick:
			stick=((e.position-base)/62.0).limit_length()
			if stick.length()<0.11: stick=Vector2.ZERO

func action(id):
	var s=g.s
	match id:
		"begin":
			s.begun=true
			show_page("")
			g.save()
			toast("盛夏的山顶在落雪。去问问橙衣的夏芒。","click")
		"close": show_page("")
		"save":
			if g.save(): toast("行程已保存","success")
		"quit": 
			if g.save(): get_tree().quit()
		"attack": g.slash(s.p,true)
		"dash": g.dodge(direction())
		"water","ice": g.cast(id=="ice")
		"eat": g.eat()
		"use":
			var objs=g.nearby()
			if objs.size(): g.interact(objs[nav_index%objs.size()][0])
		"cycle": nav_index+=1
		"pledge": share=not share
		"limit": limit=20 if limit==35 else 35
		"join":
			if g.meet(true if s.paid else share,limit): show_page("")
		"solo":
			s.solo=true
			show_page("")
		"team":
			if s.joined: show_page("team")
			elif g.near(s.x.pos,2.4): show_page("invite")
			else: toast("夏芒在折枝驿等你，走近她商量行程","")
		"leave":
			ai.invalidate()
			g.leave()
			show_page("")
		"follow","hold","assist","retreat":
			ai.invalidate()
			g.order(id)
			show_page("")
		"withdraw":
			ai.invalidate()
			show_page("")
			g.retreat(false)
		"handle":
			ai.invalidate()
			show_page("")
			g.turn_handle("p")
			if s.mode=="assist": s.mode="follow"
		"take": g.sample()
		"joint","station":
			if g.finish(id=="joint"): show_page("end")
		"learn_water","learn_ice":
			if s.paid and s.upgrade=="" and g.at_desk():
				var before=s.duplicate(true)
				s.upgrade=id.trim_prefix("learn_")
				if g.commit(before,"study","研习了"+("引水远引" if id=="learn_water" else "霜结延时"),g.together()): show_page("")
		"rest":
			s.p.hp=100
			if g.together(): s.x.hp=82
			s.water=3
			s.food=maxi(s.food,3)
			g.save()
			show_page("")
			toast("休整完毕 · 体力、水囊与干粮已补充","heal")
		"send":
			var text=fields[0].text
			show_page("")
			ai.request(g,text)
			if not ai.pending.is_empty(): toast("夏芒正在考虑，行动照常","")
		"connect":
			if ai.configure(fields[0].text,fields[1].text):
				show_page("pause")
				toast("已应用本次连接设置","click")
			else: toast("仅接受 HTTPS 网关或本机回环地址","")
		"cancel":
			ai.invalidate()
			toast("已取消协商","")
		"mute":
			muted=not muted
			music.stream_paused=muted
		"older": scroll+=5
		"newer": scroll=maxi(0,scroll-5)
		_: show_page(id)
