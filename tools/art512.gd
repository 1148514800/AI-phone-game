extends SceneTree
# Desktop rendering test for both 5.11 and 5.12. Stage fixed poses in the
# production scene in an isolated offline profile. Never use a real journey.
var folder
var app
var g
var s
var updated
var failures=0

func _initialize():
	call_deferred("run")

func check(ok,label):
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures+=1

func capture(tag):
	app.land.update_camera()
	app.hud.queue_redraw()
	for i in 3: await RenderingServer.frame_post_draw
	var image=root.get_texture().get_image()
	var result=image.save_png(folder+"/"+tag+".png")
	check(result==OK and image.get_size()==Vector2i(1280,720),"capture "+tag+" "+str(s.p.pos))
	if tag in ["cast","crowd"] and updated:
		var boxes=app.board.name_boxes
		var separate=true
		var clear=true
		for id in boxes:
			for other in boxes:
				if other!=id and boxes[id].intersects(boxes[other]): separate=false
			for other in g.guild.IDS:
				var foot=app.land.to_global(app.land.foot(g.guild.actor(s,other),true,other))
				if boxes[id].intersects(Rect2(foot-Vector2(30,55),Vector2(60,73))): clear=false
			if boxes[id].intersects(Rect2(app.hud.center-Vector2(30,55),Vector2(60,73))): clear=false
		print("Name boxes ",boxes)
		check(separate and clear and boxes.size()==9,"labels "+tag+" count="+str(boxes.size())+" no overlap or covered faces")

func atlas():
	var atlas=app.land.east.atlas
	var texture=atlas.texture.get_image()
	var rect=atlas.actors.hero
	print("Atlas ",texture.get_size()," hero ",rect)
	if not updated: return
	var unique=[]
	for x in 4:
		for y in 12:
			var pose=texture.get_region(Rect2i(Vector2i(rect.position)+Vector2i(x,y)*24,Vector2i(24,24)))
			var bytes=pose.get_data()
			if pose.get_used_rect().get_area()>=160 and not unique.has(bytes): unique.append(bytes)
	check(unique.size()==48,"48 distinct player poses in the actual atlas ("+str(unique.size())+")")
	var icons=[]
	for key in ["blade","arc_sword","knuckle","guard","shell","lens","trail","rill_mask","moth_chime","thunder_mask"]:
		var glyph=texture.get_region(Rect2i(atlas.sprites[key]))
		if glyph.get_used_rect().has_area() and not icons.has(glyph.get_data()): icons.append(glyph.get_data())
	check(icons.size()==10,"all gear icons and guardian faces packed")
	var portrait=app.hud.HERO.get_image()
	check(portrait.get_size()==Vector2i(40,40) and portrait.get_used_rect().has_area(),"new player portrait loaded")

func mix_test():
	if not updated: return
	var modes=[
		[Vector2(39,120),"brook","village"],
		[Vector2(39,18),"bamboo","first_snow"],
		[Vector2(99,80),"bamboo","trail"],
		[Vector2(109,23),"bamboo","trail"],
		[Vector2(153,117),"surf","village"]]
	s.begun=true
	s.p.hurt=0.0
	s.p.cast=0.0
	s.p.swing=0.0
	s.roll=0.0
	app.sound_at.clear()
	for row in modes:
		s.p.pos=row[0]
		for i in 120: app.set_song(1.0/60)
		print("Mix ",s.p.pos," ",app.landscape_sound,"/",app.song," ",app.breeze.volume_db,"/",app.music.volume_db," dB")
		check(app.landscape_sound==row[1] and app.song==row[2] and app.music.playing and app.breeze.playing,"loop selection "+str(s.p.pos))
	var score=app.music.stream
	var bed=app.breeze.stream
	var db=Vector2(app.breeze.volume_db,app.music.volume_db)
	s.p.hurt=0.67
	for i in 20: app.set_song(1.0/30)
	check(db-Vector2(app.breeze.volume_db,app.music.volume_db)==Vector2(6,4),"combat ducking at 30 Hz")
	s.p.hurt=0.0
	app.page="journal"
	for i in 90: app.set_song(1.0/60)
	check(db-Vector2(app.breeze.volume_db,app.music.volume_db)==Vector2(2,3),"reading ducking at 60 Hz")
	check(score==app.music.stream and bed==app.breeze.stream,"same streams after reading")
	app.page=""
	s.p.pos=Vector2(131,117)
	for i in 3: app.set_song(1.0/30)
	s.p.pos=Vector2(132,117)
	for i in 30: app.set_song(1.0/30)
	check(bed==app.breeze.stream and app.breeze.volume_db==db.x,"border reversal restores original bed")
	app.muted=true
	s.p.pos=Vector2(40,17)
	for i in 60: app.set_song(1.0/30)
	check(app.music.stream_paused and app.breeze.stream_paused,"muted region change keeps both streams paused")

func run():
	folder=OS.get_cmdline_user_args()[0]
	if not folder.is_absolute_path() or not DirAccess.dir_exists_absolute(folder) or DirAccess.dir_exists_absolute(folder+"/saves"):
		quit(2)
		return
	seed(512)
	app=load("res://main.gd").new()
	app.snapshot_path=folder+"/saves"
	root.add_child(app)
	app.set_process(false)
	app.show_page("")
	g=app.g
	s=g.s
	updated=ResourceLoader.exists("res://traveler512.gd")
	s.clock=24.55
	s.begun=true
	s.reach.seed=511
	s.joined=false
	s.monsters.clear()
	s.p.pos=Vector2(99,91.6)
	s.p.look=Vector2.DOWN
	atlas()
	for i in g.guild.IDS.size():
		var a=g.guild.actor(s,g.guild.IDS[i])
		a.pos=Vector2(92.5+1.625*i,90)
		a.look=Vector2.DOWN
		a.walk=false
	await capture("cast")
	for i in g.guild.IDS.size():
		var a=g.guild.actor(s,g.guild.IDS[i])
		a.pos=Vector2(94.3+i%5*1.92,90.15+i/5*2.25)
		a.look=Vector2.RIGHT if i%2 else Vector2.LEFT
	await capture("crowd")
	for who in g.guild.IDS: g.guild.actor(s,who).pos=Vector2(80,112)
	s.p.pos=Vector2(37,120)
	s.p.look=Vector2.RIGHT
	s.p.walk=true
	await capture("walk")
	s.p.walk=false
	for k in ["arc","shell","lens"]: g.study.equip(g,"player",k)
	await capture("moon")
	for k in ["blade","guard","trail"]: g.study.equip(g,"player",k)
	await capture("brass")
	var target=g.make_enemy("training",Vector2(38.9,120),false,400)
	s.monsters.append(target)
	for k in ["arc","shell","lens"]: g.study.equip(g,"player",k)
	for i in 3:
		s.p.cd=0
		g.slash(s.p,true)
		s.clock+=0.5
	s.p.swing=0.14
	await capture("cut")
	s.p.swing=0.0
	s.effects.clear()
	s.missiles.clear()
	g.fx.clear()
	g.dodge(Vector2.RIGHT)
	s.roll=0.14
	await capture("dash")
	s.roll=0.0
	g.combat.harm(g,s.p,13,true,"shot")
	await capture("parry")
	g.combat.harm(g,s.p,19)
	s.p.hurt=0.70
	s.effects.clear()
	g.fx.clear()
	await capture("hurt")
	s.p.hurt=0
	target.pos=Vector2(46,120)
	s.energy=100
	check(not g.spell("fire") and s.energy==100,"out of range costs nothing")
	print("Range response ",app.message)
	await capture("far")
	s.p.pos=Vector2(33,117)
	target.pos=Vector2(33,113)
	check(not g.spell("fire") and s.energy==100,"house prevents lock")
	print("Wall response ",app.message)
	await capture("wall")
	app.remaining=0.0
	s.p.pos=Vector2(37,120)
	target.pos=Vector2(45,120)
	check(g.spell("fire") and s.energy==79,"8 step boundary cast with lens")
	for i in 13: g.combat.tick(g,1.0/60)
	s.p.cast=0.10
	await capture("fire")
	s.p.cast=0
	s.effects.clear()
	s.missiles.clear()
	s.p.pos=Vector2(99,91.6)
	for key in ["rill","chime","foam"]:
		var m=g.make_enemy("wild_"+key,s.p.pos+Vector2(3.5,0),key=="chime",405)
		m.merge({"wild":key,"mark":s.p.pos if key=="foam" else m.pos,"pulse":0.73,"shell57":1,"phase57":1})
		s.monsters[0]=m
		await capture(key)
	var boss=g.make_enemy("watcher",s.p.pos+Vector2(3.5,0),false,600,true)
	s.monsters[0]=boss
	boss.hp=boss.max_hp/2
	boss.echo=0.65
	Engine.set_meta("mt_low",true)
	await capture("eye")
	boss.echo=0
	boss.stomp=0.43
	await capture("stomp")
	Engine.set_meta("mt_low",false)
	s.monsters.clear()
	for i in 2:
		var species=["moth","warden"][i]
		var m=g.make_enemy("test_"+species,s.p.pos+Vector2(4,-2+i*4),i==0)
		m.merge({"breed":species,"fan":i==0,"warn":0.44,"tell":0.78,"aim":m.pos.direction_to(s.p.pos)},true)
		s.monsters.append(m)
	await capture("fan")
	s.monsters.clear()
	var jaw=g.make_enemy("ironjaw512",s.p.pos+Vector2(-4,1),true)
	jaw.merge({"fan":true,"warn":0.31,"tell":0.78,"aim":jaw.pos.direction_to(s.p.pos)},true)
	s.monsters.append(jaw)
	await capture("ironjaw")
	mix_test()
	app.silence_effects()
	app.music.stop()
	app.breeze.stop()
	app.free()
	g=null
	s=null
	app=null
	var end=Time.get_ticks_msec()+680
	while Time.get_ticks_msec()<end:
		OS.delay_msec(10)
		await process_frame
	print("art512 failures=",failures)
	quit(1 if failures else 0)
