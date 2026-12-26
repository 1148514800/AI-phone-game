extends "res://tests/play55.gd"
# UI, touch, real viewport and fixed simulation regression. No provider.
var failures=0
var checks=0
func expect(ok,label):
	checks+=1
	if not ok:
		print("FAIL ",label)
		failures+=1
func button(key):
	for h in app.hud.hits:
		if h[1]==key: return h[0].get_center()
	expect(false,"missing "+key)
	return Vector2.ZERO
func press(key):
	var p=button(key)
	touch(2,p,true)
	touch(2,p,false)
	await RenderingServer.frame_post_draw
func drag(index,p):
	var e=InputEventScreenDrag.new()
	e.index=index
	e.position=p
	root.push_input(e,true)
func spawn(suffix):
	seed(5473)
	app=capture_script().new()
	app.snapshot_path=out+"/"+suffix
	DirAccess.make_dir_recursive_absolute(app.snapshot_path)
	DirAccess.copy_absolute(OS.get_cmdline_user_args()[1],app.snapshot_path+"/000000000001.sav")
	root.add_child(app)
	app.set_process(false)
	app.show_page("")
	await RenderingServer.frame_post_draw
func run():
	out=OS.get_cmdline_user_args()[0]
	assert(not DirAccess.dir_exists_absolute(out))
	var baseline
	for rate in [60,30,120,10,5,4]:
		await spawn(str(rate))
		var s=app.g.s
		var before=s.clock
		for i in rate*10:
			if i==rate*2: app.action("fire")
			if i==rate*4: app.action("dash")
			app.held=2 if i>=rate*4 else -1
			app._process(1.0/rate)
		var state=[s.clock,s.p.pos,s.p.hp,s.p.cd,s.energy,s.annals.serial,app.g.vault.seq,s.monsters,s.folk,s.econ]
		if rate==60: baseline=state.duplicate(true)
		print("rate ",rate," state ",state.slice(0,7))
		expect(absf(s.clock-before-10)<.0001,"ten seconds")
		expect(state==baseline,"simulation equivalence at "+str(rate))
		app.free()
		await process_frame
	await spawn("touch")
	var g=app.g
	var v=Vector2(145,570)
	touch(0,v,true)
	drag(0,v+Vector2(230,0))
	touch(1,button("attack"),true)
	expect(app.held==1 and app.joystick==0 and app.stick.x>.9,"two fingers")
	drag(0,v+Vector2(92,0))
	expect(app.stick.x<-.6,"reverse long drag")
	var cancel=InputEventScreenTouch.new()
	cancel.index=0
	cancel.canceled=true
	root.push_input(cancel,true)
	expect(app.joystick==-1 and app.held==1 and app.pulse_left==0,"cancel no ghost walk")
	app._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	var seq=g.vault.seq
	app._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	expect(app.paused and app.held<0 and seq==g.vault.seq,"background releases once")
	app._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	app._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	expect(not app.paused and app.page=="pause","resume pauses")
	await RenderingServer.frame_post_draw
	for i in [1,2,0]:
		await press("display")
		expect(Engine.max_fps==(60 if i==0 else 30) and Engine.get_meta("mt_low",false)==(i==2),"video mode")
	for i in 34:
		for k in ["click","hit","sword","collect","water","heal","alert","success","dodge","ice","moon","spell_fire"]: app.play(k)
	expect(app.voices.size()<=10 and not app.voices.is_empty(),"bounded audio")
	app.action("mute")
	g.s.p.pos=Vector2(99,90)
	app.set_song()
	expect(app.music.stream_paused and app.breeze.stream_paused,"mute persists across zone")
	app.action("mute")
	for dims in [Vector2i(960,540),Vector2i(1200,540),Vector2i(800,600)]:
		root.size=dims
		for i in 4: await RenderingServer.frame_post_draw
		for page in ["","map","pause","direct","guild","folk_xia","exchange"]:
			app.show_page(page)
			for i in 2: await RenderingServer.frame_post_draw
			for h in app.hud.hits:
				expect(Rect2(Vector2.ZERO,app.hud.size).has_point(h[0].get_center()),"offscreen "+str(dims)+" "+h[1])
			if page=="direct": expect(app.direct_panel.edits.size()==7 and app.direct_panel.edits[1].secret,"masked")
			root.get_texture().get_image().save_jpg(out+"/%d_%s.jpg"%[dims.x,page],.94)
	for i in 120:
		app.show_page("direct")
		app.show_page("pause")
		await process_frame
		if i==5 or i==119: print("cycles=",i+1," nodes=",get_node_count()," heap=",OS.get_static_memory_usage())
	expect(app.direct_panel.edits.is_empty() and get_node_count()<40,"field release")
	app.free()
	await create_timer(.4).timeout
	print("INPUT574 checks=",checks," failed=",failures)
	quit(int(failures>0))
