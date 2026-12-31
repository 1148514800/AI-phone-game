extends Node2D
const Game=preload("res://expedition.gd")
const Land=preload("res://landscape.gd")
const Advisor=preload("res://ai.gd")
const UI=preload("res://hud.gd")
var g
var ai=Advisor.new()
var direct_panel=preload("res://direct_panel.gd").new()
var personal=preload("res://direct_client.gd").new()
var link=preload("res://link_session.gd").new()
var land=Land.new()
var hud=UI.new()
var opening=preload("res://first_path.gd").new()
var practice=false
var page=""
var message=""
var remaining=0.0
var ai_line=""
var share=true
var limit=35
var selected_site=""
var shown_site=""
var scroll=0
var joystick=-1
var base=Vector2.ZERO
var stick=Vector2.ZERO
var held=-1
const STEP=1.0/60.0
const DISPLAY_LABELS=["流畅 60 帧","均衡 30 帧","省电 30 帧"]
var display_mode=0
var remainder=0.0
const CATCHUP=0.25
var refresh=0.0
var voices=[]
var sound_at={}
var approached=""
var mix=0.0

func set_display(index,remember):
	display_mode=clampi(index,0,2)
	Engine.max_fps=60 if display_mode==0 else 30
	Engine.set_meta("mt_low",display_mode==2)
	if remember and snapshot_path=="user://journey":
		var settings=ConfigFile.new()
		settings.set_value("video","mode",display_mode)
		if settings.save("user://display.cfg")!=OK: toast("本次生效，未能保存画面设置","")
	hud.queue_redraw()

var fields=[]
var music=AudioStreamPlayer.new()
var breeze=AudioStreamPlayer.new()
var landscape_sound=""
var muted=false
var song=""
var hush=0.0
var sound_bank={}
var snapshot_path="user://journey"
var second=false
var paused=false
var facing=Vector2.ZERO
var pulse=Vector2.ZERO
var pulse_left=0.0
var dragged=false
var tome=preload("res://codex.gd").new()
var atlas=preload("res://atlas.gd").new()
var conversation=preload("res://parley.gd").new()
var board=preload("res://guild_ui.gd").new()

func rehearse():
	ai.invalidate()
	var lesson=load("res://main.tscn").instantiate()
	lesson.snapshot_path=""
	lesson.practice=true
	lesson.muted=muted
	process_mode=Node.PROCESS_MODE_DISABLED
	visible=false
	music.stream_paused=true
	breeze.stream_paused=true
	get_parent().add_child(lesson)
	lesson.opening.start(lesson)
	lesson.tree_exited.connect(func():
		visible=true
		process_mode=Node.PROCESS_MODE_INHERIT
		music.stream_paused=muted
		breeze.stream_paused=muted
		show_page("pause"))

func leave_rehearsal():
	if practice: queue_free()

func orient_emulator_canvas():
	# Direct GLES presents the canvas before the ordinary final Y-flip.
	# Transform rendering only, leaving touch and LineEdit coordinates intact.
	var flip=Transform2D(Vector2.RIGHT,Vector2.UP,Vector2(0,get_viewport_rect().size.y))
	RenderingServer.viewport_set_canvas_transform(get_viewport().get_viewport_rid(),get_canvas(),flip)

func _ready():
	if snapshot_path=="user://journey":
		var settings=ConfigFile.new()
		var level=0
		if settings.load("user://display.cfg")==OK:
			var stored=settings.get_value("video","mode",0)
			if stored is int: level=stored
		set_display(level,false)
	if OS.get_name()=="Android" and Engine.get_architecture_name()=="x86_64":
		RenderingServer.viewport_set_render_direct_to_screen(get_viewport().get_viewport_rid(),true)
		get_viewport().size_changed.connect(orient_emulator_canvas)
		orient_emulator_canvas()
	var last=snapshot_path+".slot"
	second=not practice and FileAccess.file_exists(last) and FileAccess.get_file_as_string(last)=="2"
	g=Game.new(snapshot_path+("-second" if second else ""))
	add_child(ai)
	ai.start_pool()
	add_child(land)
	add_child(hud)
	add_child(music)
	add_child(breeze)
	breeze.finished.connect(func():breeze.play())
	hud.setup(self)
	get_viewport().size_changed.connect(hud.queue_redraw)
	land.setup(g,hud.font)
	bind_world()
	for i in 2:
		var f=LineEdit.new()
		f.z_index=6
		f.add_theme_font_override("font",hud.font)
		f.add_theme_font_size_override("font_size",23)
		f.max_length=2048 if i==1 else 512
		f.virtual_keyboard_enabled=true
		f.secret=i==1
		f.context_menu_enabled=true
		f.clear_button_enabled=true
		f.visible=false
		f.text_submitted.connect(func(_txt):hide_keyboard())
		add_child(f)
		fields.append(f)
	if snapshot_path=="user://journey": personal.restore(ai,link)
	music.finished.connect(func():music.play())
	set_song()
	open_journey()

func bind_world():
	g.plan_request=func(id): return g.council.dispatch(g,ai,id)
	if not ai.plan_resolved.is_connected(on_resolved): ai.plan_resolved.connect(on_resolved)
	g.notice.connect(toast)
	g.panel.connect(show_page)
	g.sound.connect(play)
	g.decision.connect(on_event)
	if not ai.reply.is_connected(on_reply): ai.reply.connect(on_reply)

func on_resolved(id,kind,ok):
	g.council.resolved(g,id,kind,ok)

func on_event(prompt):
	# Immediate threats and nearby interactions are handled by scouting locally.
	if ai.supports_dialog: return
	if ai.ready_for_plan() and ai.pending.is_empty() and g.together(8):
		g.brain_busy=ai.request(g,prompt,true)

func on_reply(value):
	ai_line=value
	toast(value,"click")

func open_journey():
	opening=preload("res://first_path.gd").new()
	if g.vault.damaged: show_page("damaged")
	elif not g.s.get("begun",false): show_page("title")
	else: show_page("pause")
	if g.vault.recovered and not g.vault.damaged: toast("已恢复上一份有效记录","")

func switch_journey():
	if not g.vault.damaged and not g.save(): return
	ai.invalidate()
	ai_line=""
	remaining=0.0
	second=not second
	var marker=FileAccess.open(snapshot_path+".slot",FileAccess.WRITE)
	if marker==null:
		second=not second
		toast("无法保存旅程选择","")
		return
	marker.store_string("2" if second else "1")
	marker.close()
	g=Game.new(snapshot_path+("-second" if second else ""))
	land.g=g
	land.map=g.map
	land.update_camera()
	hud.g=g
	hud.route_time=-1.0
	share=true
	limit=35
	bind_world()
	set_song()
	open_journey()

func _exit_tree():
	for voice in voices: voice.stop()
	music.stop()
	breeze.stop()

func silence_effects():
	for voice in voices: voice.stop()

# Fade out before changing loops. A brief step across a border reverses
# the fade on the same player, keeping the current playback position.
func _loop(player,old,goal,level,dt):
	if old!="" and old!=goal:
		player.volume_db=move_toward(player.volume_db,-48,dt*105)
		if player.volume_db>-48: return old
	if old!=goal:
		player.stream=load("res://audio/"+goal+".ogg")
		player.volume_db=level if old=="" else -48
		player.play()
		player.stream_paused=muted
	else:
		var speed=65 if player.volume_db<level-9 else 36
		player.volume_db=move_toward(player.volume_db,level,dt*speed)
	return goal

func set_song(delta=1.0/60):
	if DisplayServer.get_name()=="headless": return
	var dt=minf(delta,0.1)
	var pos=g.s.p.pos
	var sea=pos.x>=132
	var vault=pos.x>=80 and pos.y<48 and not sea
	var snow=pos.x<80 and pos.y<=30
	var area="surf" if sea else "bamboo" if pos.x>=80 or snow else "brook"
	var name_="village" if pos.y>105 else "trail"
	if not g.s.get("begun",false) or snow: name_="first_snow"
	var danger=g.s.p.hurt>0 or g.s.p.swing>0 or g.s.p.cast>0 or g.s.roll>0
	var alert=Time.get_ticks_msec()-sound_at.get("alert",-2000)<950
	mix=move_toward(mix,1.0 if danger or alert else 0.0,dt*(8 if danger or alert else 1.4))
	var reading=page in ["exchange","conversation","reports","journal"] or page.begins_with("folk_")
	hush=move_toward(hush,1.0 if reading else 0.0,dt*2.5)
	var bed=-19 if sea else -27 if vault else -24 if snow else -21
	if sea and g.sea.Folk.weather(g.s)==1: bed+=2
	var level=-18 if vault else -16 if name_=="trail" or snow else -12
	landscape_sound=_loop(breeze,landscape_sound,area,bed-mix*6-hush*2,dt)
	song=_loop(music,song,name_,level-mix*4-hush*3,dt)
	if page=="" and not opening.focus(g):
		var road=g.currents.road
		if approached!="" and not g.near(road.POST[approached],10): approached=""
		if approached=="":
			for k in road.POST:
				if k not in g.s.currents.stones and g.near(road.POST[k],5.6):
					approached=k
					play({"dew":"droplet","echo":"reprise","wake":"water"}[k])
					break

func play(id):
	if id=="" or muted or DisplayServer.get_name()=="headless": return
	if not sound_bank.has(id): sound_bank[id]=load("res://audio/"+id+".wav")
	# Multiple simultaneous contacts can fire the same transient in one mix.
	var now=Time.get_ticks_msec()
	if now-sound_at.get(id,-1000)<58: return
	var audio
	for v in voices:
		if not v.playing:
			audio=v
			break
	if audio==null:
		if voices.size()>=10: return
		audio=AudioStreamPlayer.new()
		add_child(audio)
		voices.append(audio)
	sound_at[id]=now
	audio.stream=sound_bank[id]
	audio.volume_db=-11 if id in ["click","hit","droplet"] else -8 if id in ["sword","dodge","collect"] else -6
	audio.play()

func toast(text,sfx):
	message=text
	hud.queue_redraw()
	remaining=3.1
	play(sfx)

func hide_keyboard():
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		DisplayServer.virtual_keyboard_hide()

func show_page(id):
	if g.vault.damaged: id="damaged"
	if id in ["network","direct"] or page in ["network","direct"]: direct_panel.page(self,id)
	if id=="current58": g.currents.opened=g.s.currents.n
	page=id
	remainder=0.0
	board.offer=0.0
	if id.begins_with("folk_"):
		board.current=id.trim_prefix("folk_")
		if g.guild.offered(g,board.current): board.offer=g.s.folk[board.current].invite_until
	pulse_left=0.0
	dragged=false
	if id!="": g.guild.watch=""
	land.update_camera()
	hud.hits.clear()
	joystick=-1
	held=-1
	stick=Vector2.ZERO
	scroll=0
	selected_site=""
	shown_site=""
	hide_keyboard()
	for i in fields.size():
		var f=fields[i]
		f.release_focus()
		f.text=""
		f.visible=(id=="network" and i==1) or (id in ["chat","exchange"] and i==0)
		if id=="network":
			f.text=""
			f.placeholder_text="网关域名 空格 游戏令牌"
		elif id=="exchange":
			f.placeholder_text="写给"+g.guild.tag(board.current)+"，可询问近况或商量行动"
		elif id=="chat":
			f.text=""
			f.placeholder_text="例如，帮我开绞盘"
	hud.queue_redraw()

func _notification(what):
	if process_mode==Node.PROCESS_MODE_DISABLED: return
	if g==null or not is_node_ready(): return
	if what==NOTIFICATION_APPLICATION_PAUSED or what==NOTIFICATION_APPLICATION_FOCUS_OUT or what==NOTIFICATION_WM_CLOSE_REQUEST:
		if paused: return
		paused=true
		frame_tick=0
		silence_effects()
		held=-1
		joystick=-1
		pulse_left=0.0
		stick=Vector2.ZERO
		ai.invalidate("background")
		if page not in ["title","overture"]: show_page("pause")
		g.save()
		music.stream_paused=true
		breeze.stream_paused=true
	elif what==NOTIFICATION_APPLICATION_RESUMED or what==NOTIFICATION_APPLICATION_FOCUS_IN:
		if paused and not practice: link.on_resume(ai)
		paused=false
		music.stream_paused=muted
		breeze.stream_paused=muted
	elif what==NOTIFICATION_WM_GO_BACK_REQUEST:
		if paused: return
		if page in ["network","direct","chat","exchange"] and (fields+direct_panel.edits).any(func(f):return f.has_focus()):
			for f in fields+direct_panel.edits: f.release_focus()
			hide_keyboard()
			return
		back()

func back():
	if g.guild.watch!="":
		show_page("guild")
		return
	if page=="": show_page("pause")
	elif page=="overture":
		if practice: leave_rehearsal()
		else: show_page("title")
	elif page=="title": g.save(); get_tree().quit()
	else: show_page("")

func direction():
	var d=Vector2(int(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT))-int(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)),int(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN))-int(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)))
	return stick if joystick>=0 else d.normalized()

var trace59=[0,0,0]
# Per-session counters, deliberately outside both saves and network logs.
var frame_tick=0
var slow60=0
var long60=0
var worst60=0
var recent_error=""
func _process(delta):
	if paused: return
	var tick=Time.get_ticks_usec()
	if frame_tick and page=="":
		var gap=tick-frame_tick
		slow60+=int(gap>50000)
		long60+=int(gap>100000)
		worst60=maxi(worst60,gap)
	frame_tick=tick if page=="" else 0
	if ai.failure!="":
		recent_error="连接或应答异常"
		if "域名" in ai.failure: recent_error="域名解析失败"
		elif "超时" in ai.failure: recent_error="网络超时"
		elif "TLS" in ai.failure: recent_error="TLS 验证失败"
		elif "额度" in ai.failure: recent_error="额度不足"
		elif "限流" in ai.failure: recent_error="服务限流"
	if g.vault.failed: recent_error="写盘异常"
	if personal.fault: recent_error="用量账异常"
	if g.vault.damaged: recent_error="存档异常"
	atlas.warm(g)
	var mark59=Time.get_ticks_usec()
	if not practice: link.tick(ai,Time.get_ticks_msec())
	opening.tick(self,delta)
	remaining=maxf(0,remaining-delta)
	if page in ["","exchange","guild","reports"] or page.begins_with("folk_"): ai.pool.poll(ai,g)
	trace59[0]+=Time.get_ticks_usec()-mark59
	mark59=Time.get_ticks_usec()
	if page=="":
		facing=direction()
		# Identical simulation steps at 30/60 Hz. Bound catch-up after a stall.
		remainder+=minf(delta,CATCHUP)
		var attack=held>=0 or Input.is_key_pressed(KEY_J)
		while remainder+0.0000001>=STEP and page=="":
			remainder=maxf(0,remainder-STEP)
			if joystick>=0 and stick.length()>0.1: dragged=true
			var move=facing
			if joystick<0 and pulse_left>0:
				move=pulse
				pulse_left=maxf(0,pulse_left-STEP)
			g.council.tick(g,ai)
			g.brain_busy=ai.party_busy()
			var watching=g.guild.watch!=""
			trace59[2]+=1
			g.tick(STEP,Vector2.ZERO if watching else move,not watching and attack)
		trace59[1]+=Time.get_ticks_usec()-mark59
		land.update_camera()
	set_song(delta)
	refresh-=delta
	if page in ["","overture","title","exchange","network","direct","chat"] or refresh<=0:
		refresh=0.2
		hud.queue_redraw()

func _input(e):
	if paused: return
	if e is InputEventMouse and e.device==InputEvent.DEVICE_ID_EMULATION: return
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode==KEY_ESCAPE: back()
		elif page=="":
			var shortcuts={KEY_N:"rumors",KEY_V:"echo_cast",KEY_G:"guild",KEY_C:"study_magic",KEY_T:"study_next",KEY_I:"spike",KEY_U:"quake",KEY_SPACE:"dash",KEY_E:"use",KEY_Q:"water",KEY_R:"ice",KEY_M:"map",KEY_TAB:"team",KEY_H:"eat",KEY_B:"journal",KEY_J:"attack",KEY_F:"fire",KEY_K:"bolt",KEY_L:"gale"}
			if e.keycode in shortcuts: action(shortcuts[e.keycode])
		elif page in ["title","overture"] and e.keycode==KEY_ENTER: action("intro" if page=="title" else "turn")
	if e is InputEventScreenTouch or (e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT):
		var idx=e.index if e is InputEventScreenTouch else 99
		if not e.pressed or (e is InputEventScreenTouch and e.canceled):
			if idx==joystick:
				# A slow device can deliver an entire drag between simulation frames.
				if not dragged and stick.length()>0.15 and not (e is InputEventScreenTouch and e.canceled):
					pulse=stick
					pulse_left=0.085
				joystick=-1
				stick=Vector2.ZERO
			if idx==held: held=-1
			return
		for hit in hud.hits:
			if hit[0].has_point(e.position):
				if hit[1]=="attack":
					if held>=0 and held!=idx: return
					held=idx
				action(hit[1])
				return
		var size=get_viewport_rect().size
		if page=="" and g.guild.watch=="" and e.position.x<size.x*0.53 and e.position.y>size.y*0.36 and joystick<0:
			joystick=idx
			dragged=false
			pulse_left=0.0
			base=e.position
	if e is InputEventScreenDrag or e is InputEventMouseMotion:
		var idx=e.index if e is InputEventScreenDrag else 99
		if idx==joystick and joystick>=0:
			var offset=e.position-base
			# Follow long swipes so reversing never requires crossing the whole screen.
			if offset.length()>94.0:
				offset=offset.limit_length(94.0)
				base=e.position-offset
			stick=(offset/62.0).limit_length()
			if stick.length()<0.11: stick=Vector2.ZERO

func action(id):
	hud.queue_redraw()
	if id=="display" and page=="pause":
		set_display((display_mode+1)%3,true)
		return
	if practice and id in ["switch","quit","network","direct","rehearse","book"]:
		leave_rehearsal()
		return
	if opening.handle(self,id): return
	var s=g.s
	if id=="invite" and not g.guild.can_pact(g):
		show_page("folk_xia")
		return
	if id=="chat":
		board.current="xia"
		show_page("exchange")
		return
	if id=="road_reply":
		if g.radio.active(g):
			board.current=g.radio.card.id
			var invite=g.radio.card.get("invite",false)
			g.radio.dismiss_message()
			show_page("folk_"+board.current if invite else "exchange")
		return
	if g.guild.watch!="" and not id in ["guild","watch_end","close"]: return
	if g.currents.action(self,id): return
	if g.voyages.action(self,id): return
	if g.wild.action(self,id): return
	if g.sea.action(self,id): return
	if g.echo.action(self,id): return
	if tome.action(self,id): return
	if g.reach.book.action(self,id): return
	if id.begins_with("garden_"): return g.chapter.action(self,id)
	if direct_panel.action(self,id): return
	if id=="connect" and page=="network" and personal.contains_key(fields[1].text):
		fields[1].clear()
		link.info="不要在游戏网关填写直连密钥"
		return
	if link.action(self,id):
		if id in ["connect","retry_link"] and link.attempt:
			personal.config={}
			if not personal.set_route("gateway"):
				link.writing=false
				link.info="仅本次可用，无法保存连接模式"
		elif id=="local" or id=="forget_link":
			personal.config={}
			personal.set_route("offline")
		return
	if atlas.action(self,id): return
	if conversation.action(self,id): return
	if board.action(self,id): return
	match id:
		"begin_east":
			s.begun=true
			g.reach.set_east(g,"post")
			show_page("")
			g.save()
			toast("你是会用火的旅人。向右走，到路牌搭车。","click")
		"begin":
			s.begun=true
			show_page("")
			g.save()
			toast("你是新来的旅人。帮折枝驿找回山泉。","click")
		"close":
			if page=="pause": s.save_hint=false
			show_page("")
		"save":
			if g.save(): toast("行程已保存","success")
		"quit":
			if g.save(): get_tree().quit()
		"switch": switch_journey()
		"fire","bolt","gale","spike","quake": g.spell(id)
		"ration_sale":
			if page in ["desk","desk_only"] and g.supply.rations(g): show_page("")
		"forge":
			if g.forge(): show_page("")
		"bounty":
			if g.bounty(): show_page("")
		"attack": g.slash(s.p,true)
		"dash": g.dodge(direction())
		"water","ice": g.cast(id=="ice")
		"eat": g.eat()
		"use":
			# Revalidate the exact target the player saw, even when a traveller passes by.
			if shown_site!="": g.interact(shown_site)
		"cycle":
			var ids=g.nearby().map(func(row):return row[0])
			if ids.size()>1: selected_site=ids[(ids.find(shown_site)+1)%ids.size()]
		"pledge": share=not share
		"limit": limit=20 if limit==35 else 35
		"join":
			if not g.guild.can_pact(g):
				show_page("folk_xia")
				toast("夏芒目前无法组队，请查看行程。","")
				return
			if g.meet(true if s.paid else share,limit):
				show_page("")
				remaining=0.0
				g.scout.speak(g,"北门有兽！用火球，我掩护你。" if not s.paid and g.by_id("gate")!=null and g.by_id("gate").hp>0 else "我想再找找泉水的线索。" if not s.paid else "去接悬赏吧，看看谁先找到它。")
		"solo":
			s.solo=true
			show_page("")
		"team":
			if s.joined: show_page("team")
			elif s.market.team!="" or not s.folk.xia.jobs.is_empty(): show_page("folk_"+(s.market.team if s.market.team!="" else "xia"))
			elif g.guild.can_pact(g): show_page("invite")
			else: show_page("folk_xia")
		"leave":
			ai.cancel_actor("xia")
			g.leave()
			show_page("")
		"follow","hold","assist","retreat","cover","scout","gather":
			ai.cancel_actor("xia")
			g.order(id)
			show_page("")
		"withdraw":
			ai.invalidate()
			show_page("")
			g.retreat(false)
		"handle":
			ai.cancel_actor("xia")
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
			if not g.at_desk(): return
			var before=s.duplicate(true)
			g.close_trip()
			g.replenish()
			if g.commit(before,"","休整完毕 · 生命、水囊与干粮已补充"): show_page("")
		"send":
			var text=fields[0].text
			if text.strip_edges()=="" or text.to_lower().contains("sk-") or personal.contains_key(text) or (ai.token!="" and text.contains(ai.token)): return
			show_page("")
			if ai.request(g,text): toast("夏芒正在考虑，行动照常","")
		"cancel":
			ai.cancel_actor("xia")
			s.ai_cool=s.clock+6.0
			toast("已取消协商","")
		"mute":
			muted=not muted
			if muted: silence_effects()
			music.stream_paused=muted
			breeze.stream_paused=muted
		"older": scroll+=5
		"newer": scroll=maxi(0,scroll-5)
		_: show_page(id)
