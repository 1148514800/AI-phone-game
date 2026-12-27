extends "res://tests/play57.gd"
# Desktop acceptance run. Fresh journeys only. Drive visible controls using the
# play56 touch pilot. Record the rendered viewport on a monotonic wall clock.
# -- fresh ABSOLUTE_NEW_OUTPUT 7260 offline|live
const PICTURES_PER_SECOND=6
const ASK_AT=[115,710,1350,2020,2700,3320,4020,4660,5280,5890,6490,7080]
const RECIPIENTS=["xia","shi","mi","tao","wu","xia","shi","mi","tao","wu","xia","mi"]
const QUESTIONS=["你查到回水停下来的原因了吗？","采药那条路好走吗？","现在最想做什么？","驿站还缺哪些补给？","你准备去哪儿找种子？","还记得我们一起做过什么吗？没一起做过就直说。","现在和谁一起走？","刚才做了什么？","你还缺物资吗？","你最近有什么发现？","还记得我第一次问你的事吗？","有什么经历改变了你的打算？"]
const USAGE_FIELDS=["calls","spent","prompt","completion","uncertain"]
var noted={}
var changes={}
var events
var timeline
var seconds=0
var wall_ms=0
var samples=0
var next_report=0
var rendered=0
var last_render=-1
var chat_count=0
var chatting=false
var chat_started=0
var chat_after=0
var previous_page=""
var page_since=0
var max_page_ms=0
var outcomes=[]
var max_gap=0
var last_sample=0
var actions=0
var applied=0
var failed=""
var frame_ms=[]
var previous_us=0
var next_minute=60000

func measure_frames():
	var stamp=Time.get_ticks_usec()
	if previous_us: frame_ms.append((stamp-previous_us)*0.001)
	previous_us=stamp
	if wall_ms<next_minute or frame_ms.is_empty(): return
	next_minute+=60000
	frame_ms.sort()
	var count=frame_ms.size()
	var total=frame_ms.reduce(func(a,b): return a+b)
	record("minute",{"p50":frame_ms[count/2],"p95":frame_ms[int(count*.95)],"p99":frame_ms[int(count*.99)],
		"max":frame_ms[-1],"ticks":count,"fps":count*1000/total,"over50":frame_ms.filter(func(v):return v>50).size(),
		"heap":OS.get_static_memory_usage(),"nodes":get_node_count(),"saves":app.g.vault.seq,"requests":meter()})
	frame_ms.clear()

func record(kind,values={}):
	var row={"event":kind,"ms":wall_ms}
	row.merge(values)
	var line=JSON.stringify(row)
	if "sk-" in line.to_lower() or app.personal.contains_key(line):
		failed="redaction"
		return
	events.store_line(line)
	events.flush()
	print("capture575 ",line)

func meter():
	var totals={}
	for field in USAGE_FIELDS:
		totals[field]=app.personal.usage.get(field,0) if real else 0
	return totals

func stats():
	var g=app.g
	var s=g.s
	return {"wall_ms":wall_ms,"game_sec":snapped(s.clock,.01),"frames":samples,"render_ticks":rendered,
		"max_gap_ms":max_gap,"page":app.page,"max_page_ms":max_page_ms,"goal":goal,
		"position":[snapped(s.p.pos.x,.01),snapped(s.p.pos.y,.01)],"team":g.party.id(g),"margins":s.study.get("margins",{}),"worn":s.wild.worn,
		"relics":s.wild.trails.values().map(func(t):return t.step),"mem_count":s.folk.values().map(func(f):return f.mem.size()),
		"area":g.map.area(s.p.pos),"hp":s.p.hp,"walks":walking,"fights":fighting,"distance":snapped(moves,.01),
		"actions":actions,"chats":chat_count,"done":s.done.keys(),"saves":g.vault.seq,
		"annals":s.annals.serial,"mode":app.ai.mode,"usage":meter(),"pending":app.ai.flights().size(),
		"accepted":applied,"resolved":outcomes.size(),"memory":OS.get_static_memory_usage(),"nodes":get_node_count()}

func monitor():
	var ai=app.ai
	var g=app.g
	var s=g.s
	if wall_ms>=next_report:
		for id in s.folk:
			var f=s.folk[id]
			var trail=[s.wild.notes.get(id,{}),f.mission if f.mission.begins_with("seek_") else ""]
			if changes.get(id,[{},""])!=trail:
				changes[id]=trail.duplicate(true)
				var pos=g.guild.actor(s,id).pos
				record("evidence",{"who":id,"notes":trail[0],"mission":trail[1],"jobs":f.jobs,"meals":f.rations,"xp":f.xp,"pos":[snapped(pos.x,.1),snapped(pos.y,.1)]})
	var plans=ai.pool.plan_times
	if plans and plans.back()!=dispatch_ms:
		dispatch_ms=plans.back()
		record("automatic",{"usage":meter()})
	for q in ai.flights():
		if noted.has(q.request_id): continue
		noted[q.request_id]=true
		var c=q.context
		var st=c.get("status",{})
		if c.get("kind")=="chat" or st.has("inquiry"):
			record("facts",{"id":q.request_id,"who":q.actor_id,"goal":c.goal,"facts":c.memories,"inquiry":st.get("inquiry",{}),"ties":st.get("social55",{}),"options":c.get("allowed",[]),"question":c.get("message","")})
	for outcome in ai.outcomes:
		if seen.has(outcome.id): continue
		seen[outcome.id]=true
		var result={"id":outcome.id,"actor":outcome.actor,"kind":outcome.kind,"http":outcome.http,
			"reason":outcome.reason,"latency_ms":outcome.ms,"mode":outcome.mode,"wall_ms":wall_ms}
		for field in ["detail","layer","transport","provider_http","survey","choice"]:
			if outcome.has(field): result[field]=outcome[field]
		if outcome.reason=="ok" and ai.last_request_id==outcome.id: result["say"]=ai.last_say
		outcomes.append(result)
		if outcome.reason=="ok": applied+=1
		record("result",{"outcome":result,"usage":meter()})
	if app.page!=previous_page:
		previous_page=app.page
		page_since=wall_ms
		record("page",{"page":app.page,"goal":goal})
	if app.page!="": max_page_ms=maxi(max_page_ms,wall_ms-page_since)
	if wall_ms>=next_report:
		record("progress",stats())
		next_report=wall_ms+10000

func capture():
	# A covered desktop window may suppress swaps. Sample only real renders,
	# never padding a missed deadline with a second copy of the last image.
	if not DisplayServer.window_can_draw() or Engine.get_frames_drawn()==last_render:
		RenderingServer.force_draw(false,0.0)
	last_render=Engine.get_frames_drawn()
	var frame=root.get_texture().get_image()
	if frame==null or frame.is_empty():
		failed="no rendered image"
		return
	if frame.get_size()!=Vector2i(960,540): frame.resize(960,540,Image.INTERPOLATE_BILINEAR)
	if frame.save_jpg(out+"/frames/%06d.jpg"%samples,.88)!=OK:
		failed="cannot write frame"
		return
	timeline.store_line("%d,%d"%[samples,wall_ms])
	if samples%30==0: timeline.flush()
	max_gap=maxi(max_gap,wall_ms-last_sample)
	last_sample=wall_ms
	samples+=1

func advance():
	if not route and goal!="":
		visits+=1
		var trip="desk:rest well meet "
		var s=app.g.s
		for k in ["rill","chime","foam"]:
			if k=="chime": trip+="far_post far_hall:take_bell far_inn:far_rest far_mill far_hive far_pond far_rift far_bell:far_ring far_hall:far_pay "
			if k=="foam": trip+="sea_ship:sea_board sea_pool:sea_salt sea_well:sea_eat sea_loom:sea_begin sea_first:sea_cast sea_second:sea_cast "
			if s.wild.trails[k].step<5: trip+="!"+k+" "+("relic_"+k+" ").repeat(5)
			if not s.study.get("margins",{}).has(k):
				if s.wild.trails[k].step==5: trip+="!"+k+" "
				trip+="+"+k+" "
		trip+="sea_trade:sea_sell sea_port:sea_board far_inn:far_rest well garden_gate garden_bed garden_roof garden_shop garden_nut frost view desk:bounty hunt desk:bounty"
		route=Array(trip.split(" ",false))
	super.advance()
	# Schedule letters separately to avoid extra chat requests on repeat laps.
	while goal=="talk": super.advance()

func letter():
	var actor=RECIPIENTS[chat_count]
	if wall_ms-chat_started<14000:
		if app.page=="folk_"+actor: return tap("exchange",1.35)
		match app.page:
			"guild": return tap("folk_"+actor,1.45)
			"exchange":
				var field=app.fields[0]
				# Desktop LineEdit does not focus on synthetic touch events.
				# Focus only this visible conversation field, never the connection form.
				if field.is_visible_in_tree() and not field.secret: field.grab_focus()
				if field.has_focus() and field.text.is_empty():
					for ch in QUESTIONS[chat_count]:
						var event=InputEventKey.new()
						event.pressed=true
						event.unicode=ch.unicode_at(0)
						root.push_input(event,true)
					if not field.text.is_empty(): return [1.5]
				var key="send_letter" if field.text==QUESTIONS[chat_count] else "ask" if "ask" in buttons() else "follow_up"
				if key in buttons():
					chatting=false
					chat_count+=1
					record("letter",{"actor":actor,"button":key})
					return tap(key,2.4)
	chatting=false
	chat_after=wall_ms+25000
	return tap("close",.5)

func drive():
	var g=app.g
	var b=buttons()
	if chatting: return letter()
	if app.page=="" and chat_count<ASK_AT.size() and wall_ms>=maxi(chat_after,ASK_AT[chat_count]*1000):
		if "guild" in b and g.enemy(g.s.p.pos,8)==null and app.ai.flights().is_empty() and app.ai.rate_left()<=0:
			chatting=true
			chat_started=wall_ms
			return tap("guild",1.2)
	if app.page!="" and app.page!="overture" and wall_ms-page_since>13000 and "close" in b:
		record("leave_menu",{"page":app.page,"goal":goal})
		if goal!="lesson": advance()
		return tap("close",.5)
	if app.opening.active(g) and wall_ms>240000:
		if "free_walk" in b: return tap("free_walk",1)
		if app.page=="" and "pause" in b: return tap("pause",.6)
	if goal!="" and goal!="lesson" and app.page=="" and frames-since>30*65: advance()
	if app.page=="trails56" and "offer56_yes" in b and g.wild.offer and goal=="!"+g.wild.offer.k:
		advance()
		return tap("offer56_yes",1.4)
	if goal.begins_with("+"):
		var k=goal.substr(1)
		var site=preload("res://margins575.gd").BOOK[k]
		var s=g.s
		if s.wild.worn!=k or s.study.get("margins",{}).has(k):
			advance()
			return [.3]
		if app.page=="rune_"+site:
			for button in b:
				if button.begins_with("margin_pair_"): return tap(button,1)
			for button in ["read_"+site,"margin_alone"]:
				if button in b: return tap(button,1.2)
		elif app.page=="":
			var enemy=g.enemy(s.p.pos,6)
			if enemy!=null: return fight(g,enemy)
			if app.shown_site=="rune_"+site: return tap("use",.65)
			if "cycle" in b and g.nearby().any(func(row):return row[0]=="rune_"+site): return tap("cycle",.45)
			return walk(g,g.study.SITES[site][0],true)
	return super.drive()

func connect_live():
	var cfg=app.personal.defaults()
	cfg.key=OS.get_environment("MT_PROVIDER_KEY")
	OS.unset_environment("MT_PROVIDER_KEY")
	if cfg.key.is_empty(): return false
	var ledger=OS.get_environment("MT_TEST_METER")
	app.personal.ledger_path=ledger if ledger.is_absolute_path() else out+"/meter"
	app.personal.open(app.ai,cfg)
	var deadline=Time.get_ticks_msec()+45000
	while app.ai.source=="checking" and Time.get_ticks_msec()<deadline: await process_frame
	return app.ai.mode=="cloud"

func run():
	var args=OS.get_cmdline_user_args()
	if args.size()!=4 or args[0]!="fresh" or not args[1].is_absolute_path() or int(args[2])<1 or args[3] not in ["offline","live"]:
		print("Expected -- fresh ABSOLUTE_NEW_OUTPUT SECONDS offline|live")
		quit(2)
		return
	out=args[1].replace("\\","/").trim_suffix("/")
	seconds=int(args[2])
	real=args[3]=="live"
	if DisplayServer.get_name()=="headless" or FileAccess.file_exists(out+"/events.jsonl") or DirAccess.dir_exists_absolute(out+"/frames") or DirAccess.dir_exists_absolute(out+"/save") or DirAccess.make_dir_recursive_absolute(out+"/frames")!=OK:
		print("Need a desktop renderer and a new writable output directory")
		quit(2)
		return
	Engine.max_fps=30
	root.size=Vector2i(960,540)
	events=FileAccess.open(out+"/events.jsonl",FileAccess.WRITE)
	timeline=FileAccess.open(out+"/frames.csv",FileAccess.WRITE)
	if events==null or timeline==null:
		quit(2)
		return
	timeline.store_line("frame,ms")
	app=capture_script().new()
	app.name="SnowGarden"
	app.snapshot_path=out+"/save"
	root.add_child(app)
	if real and not await connect_live():
		record("connection_failed")
		app.free()
		quit(2)
		return
	for warmup in 4: await process_frame
	record("start",{"live":real,"target_s":seconds,"fps":PICTURES_PER_SECOND})
	start=Time.get_ticks_usec()
	while failed=="":
		wall_ms=int((Time.get_ticks_usec()-start)/1000)
		frames=int(wall_ms*30/1000)
		measure_frames()
		if wall_ms>=seconds*1000: break
		if frames>=until: released()
		monitor()
		if wall_ms*PICTURES_PER_SECOND>=samples*1000: capture()
		if frames>=until:
			var row=drive()
			if row.size()>1: actions+=1
			apply(row)
		rendered+=1
		await process_frame
	released()
	app.ai.invalidate()
	monitor()
	var g=app.g
	var saved=g.save()
	var restored=preload("res://expedition.gd").new(app.snapshot_path)
	var verified=saved and restored.s.folk==g.s.folk and restored.s.annals==g.s.annals and restored.s.done==g.s.done
	var summary=stats()
	summary.merge({"saved":saved,"verified":verified,"error":failed,"target_s":seconds,"live":real,"outcomes":outcomes})
	record("end",summary)
	var report=FileAccess.open(out+"/summary.json",FileAccess.WRITE)
	if report!=null:
		report.store_string(JSON.stringify(summary,"  "))
		report.close()
	events.close()
	timeline.close()
	app.music.stop()
	app.breeze.stop()
	root.remove_child(app)
	app.free()
	await create_timer(.35).timeout
	quit(int(not verified or failed!="" or report==null))
