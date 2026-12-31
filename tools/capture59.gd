extends "res://tests/play57.gd"
# Desktop acceptance run. Isolated mature snapshot only. Drive visible controls using the
# play56 touch pilot. Record the rendered viewport on a monotonic wall clock.
# -- mature ABSOLUTE_NEW_OUTPUT 7260 offline|live
const PICTURES_PER_SECOND=6
const ASK_AT=[115,710,1350,2020,2700,3320,4020,4660,5280,5890,6490,7080]
const RECIPIENTS=["xia","shi","mi","tao","wu","xia","shi","mi","tao","wu","xia","mi"]
const QUESTIONS=["还记得我们在溪谷一起研究过什么吗？只说亲历，不记得就直说。","采药那条路好走吗？","现在最想做什么？","你还缺物资吗？驿站和自己分开说。","白帆渡和鸣铃林各看见了什么？","还记得我们一起做过什么吗？没一起做过就直说。","现在和谁一起走？","刚才做了什么？","你还缺物资吗？","你最近有什么发现？","还记得我第一次问你的事吗？","有什么经历改变了你的打算？"]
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

var profile
var draw_count=0
var record_images=true
var rate591=30
var fixed591=false
var dense591=false
var mobs591=0
var idle591=false
var cursor591=0
var forced591=false
var maintain60=false
var posts60=0
var prev_posts60=0
func submitted60():
	posts60+=1
var gpu591=false
var hidden591=false
var research591=""
var checked591=-1
var last591=Vector2.ZERO
var length591=0.0
var input591=[[1,"close"],[3,153,567,64,0],[2,153,567,0,-64],[2,153,567,-64,0],[1,"fire"],[2,153,567,0,64],[1,"dash"],[1,"map"],[1,"close"]]

# Controlled load only. Reposition existing actors in this disposable copy
# before starting the clock. No stat, AI, quest or rate overrides.
func arena591():
	var g=app.g
	var s=g.s
	var i=0
	for id in s.folk:
		var pos=s.p.pos+Vector2.from_angle(TAU*i/9)*3.5
		g.guild.actor(s,id).pos=g.map.safe(pos)
		i+=1
	for m in s.monsters:
		if m.hp<=0 or m.elite or m.has("wild"): continue
		m.pos=g.map.safe(s.p.pos+Vector2.from_angle(TAU*mobs591/10)*4.0)
		m.home=m.pos
		mobs591+=1
		if mobs591==10: break
	record("fixture",{"relocated_mobs":mobs591,"relocated_people":i})

func next591():
	if dense591 and app.page=="":
		var mob=app.g.enemy(app.g.s.p.pos,8)
		if mob!=null: return fight(app.g,mob)
	if not fixed591:
		if profile and app.g.s.currents.has("lab"):
			var c=app.g.s.currents
			var b=buttons()
			if research591!="" and app.page=="trails56" and "lab59_dew" in b: return tap("lab59_dew",1)
			if research591!="" and app.page=="research59":
				if app.g.currents.lab.active!=research591: return tap("lab59_"+research591,1.2)
				research591=""
				if "bind59" in b: return tap("bind59",1.5)
				return tap("close",1)
			if not c.open and c.book and c.n!=checked591 and app.page=="" and "trails56" in b:
				checked591=c.n
				if c.book.back().get("player",false):
					research591=c.book.back().k
					return tap("trails56",.8)
		return drive()
	if idle591 and cursor591: return [1]
	var row=input591[cursor591]
	cursor591=1 if cursor591==input591.size()-1 else cursor591+1
	return row

var diag
var capture_us=0
func measure_frames():
	var stamp=Time.get_ticks_usec()
	if previous_us:
		frame_ms.append((stamp-previous_us)*0.001)
		if profile:
			# A tick under macOS occlusion is not a rendered frame. In the
			# separate QA arm only, submit the missing draw without a swap.
			if maintain60 and posts60==prev_posts60:
				RenderingServer.force_draw(false,0.0)
				forced591=true
			var drawn=Engine.get_frames_drawn()
			var player=app.g.s.p.pos
			if last591!=Vector2.ZERO and player.distance_to(last591)<2: length591+=player.distance_to(last591)
			last591=player
			var costs=[]
			if gpu591:
				costs=[RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid()),RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())]
			profile.store_line(",".join([stamp-start,stamp-previous_us,int(root.has_focus()),int(DisplayServer.window_can_draw()),drawn-draw_count,int(forced591),capture_us,int(Performance.get_monitor(Performance.TIME_PROCESS)*1000000),int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),OS.get_static_memory_usage(),int(app.g.s.clock*1000),app.page]+app.trace59+app.g.vault.timings+costs+([posts60-prev_posts60] if maintain60 else [])))
			prev_posts60=posts60
			draw_count=drawn
			forced591=false
			if rendered%300==0: profile.flush()
		if stamp-previous_us>50000:
			diag.store_line(JSON.stringify([wall_ms,stamp-previous_us,app.page,app.trace59,app.g.vault.timings,capture_us,Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)]))
	app.trace59.fill(0)
	app.g.vault.timings.fill(0)
	capture_us=0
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
	print("capture58 ",line)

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
	if s.currents.open and wall_ms>=last_observation:
		last_observation=wall_ms+7000
		observe(g,s.currents.open)
	var plans=ai.pool.plan_times
	if plans and plans.back()!=dispatch_ms:
		dispatch_ms=plans.back()
		record("automatic",{"usage":meter()})
	for q in ai.flights():
		if noted.has(q.request_id): continue
		noted[q.request_id]=true
		var c=q.context
		var st=c.get("status",{})
		if st.has("异象调查"):
			record("plan",{"id":q.request_id,"who":q.actor_id,"context":st,"options":c.get("allowed",[]),"goal":c.goal})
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
	if not maintain60 and (not DisplayServer.window_can_draw() or Engine.get_frames_drawn()==last_render):
		forced591=true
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

var pass58=0
var notified=-1
var pursue=-1
var event_start=0
var last_observation=0
var reports=0
var marked=false
const ROUTES=[
	"meet desk:rest !rill +rill well garden_roof garden_shop garden_bed garden_nut",
	"far_post far_inn:far_rest !chime +chime far_tutor far_bell:far_ring far_rift far_hall:far_pay",
	"sea_port:sea_board sea_well:sea_eat !foam +foam sea_loom:sea_begin sea_pool:sea_salt sea_first:sea_cast sea_second:sea_cast sea_loom:sea_award",
	"sea_trade:sea_sell far_hall:take_pump far_mill:flow_wood far_pond far_gate far_caravan far_hall:far_pay far_smith:make_blade",
	"well meet frost plume vent garden_roof:garden_read garden_gate:garden_split garden_nut:garden_fix garden_bed:garden_collect garden_shop:garden_craft",
	"camp spring desk:rest desk:bounty hunt desk:bounty wind echo_lamp:song_lamp echo_mirror:song_mirror meet",
	"far_post far_caravan far_hall:take_bell far_reed echo_tree:song_tree far_glade far_campfire:far_rest far_mouth far_west:far_tune far_east:far_tune far_bell:far_ring far_vault far_hall:far_pay",
	"sea_port:sea_board sea_pool:sea_salt sea_trade:sea_sell sea_well:sea_eat sea_cache:sea_read sea_sail:sea_school sea_pool:sea_mail sea_port:sea_board",
	"far_hall far_tutor far_smith:buy_guard far_inn:far_rest far_hive far_pond far_rift far_campfire:far_rest far_steps echo_choir:song_choir far_vault",
	"desk:joint desk:forge well storm pipe valve:handle cache berry camp sign2 leak spring frost view garden_gate"
]

func advance():
	if not route:
		var trip=ROUTES[pass58%ROUTES.size()]
		var s=app.g.s
		if pass58>=ROUTES.size():
			for k in ["rill","chime","foam"]:
				if not s.study.get("margins",{}).has(k) and s.wild.trails[k].step==5:
					trip="!"+k+" +"+k+" "+trip
					break
		route=Array(trip.split(" ",false))
		pass58+=1
	super.advance()

func observe(g,e):
	var c=g.s.currents
	var details=[]
	for id in e.crew:
		var f=g.s.folk[id]
		var a=g.guild.actor(g.s,id)
		details.append([id,e.steps[id].leg,a.pos,snapped(a.hp,.1),f.rations,f.trust.duplicate(),f.trips])
	var row={"t":snapped(g.s.clock,.01),"n":c.n,"participants":details,"me":g.s.p.pos,"cause":e.cause,"phase":e.phase,"kind":e.k,"choice":e.way,"read":e.read,"scan":e.scan,"signed":e.signed,"source":e.source,"target":g.currents.site(e,e.read)[0]}
	if not c.open and c.book: row.result=c.book[-1]
	record("current",row)

func hunt_current(g,b):
	var s=g.s
	var e=s.currents.open
	if not e or s.currents.n!=pursue or wall_ms-event_start>113000:
		pursue=-1
		since=frames
		if app.page!="" and "close" in b: return tap("close",.6)
		return [.2]
	if app.page=="trails56":
		if "current58" in b: return tap("current58",1.55)
		pursue=-1
		return tap("close",.4)
	if app.page=="current58":
		if "cur58_yes" in b:
			var opt="cur58_no" if reports%2==0 else "cur58_yes"
			reports+=1
			if opt=="cur58_no": pursue=-1
			return tap(opt,1.5)
		if "cur58_scan" in b: return tap("cur58_scan",1.0)
		var ways=["join","pair","spell","gear",str(e.clue)]
		if s.currents.n%4==2: ways=["join","pair","gear",str(e.clue),"spell"]
		if s.currents.n%4==3: ways=["join","pair",str(e.clue),"gear","spell"]
		for op in ways:
			if op=="spell" and (s.energy<26 or s.spell_cd>0): continue
			if op==str(e.clue) and e.k=="dew" and s.water==0: continue
			if "cur58_"+op in b:
				record("attempt",{"operation":op,"case":s.currents.n})
				return tap("cur58_"+op,1.4)
		if "cur58_track" in b: return tap("cur58_track",1)
		return tap("close",.6)
	if app.page!="": return panel_input(g,s)
	if not marked and "trails56" in b:
		marked=true
		return tap("trails56",1)
	if s.p.hp<68 and s.food>0 and s.meal_cd<=0 and "eat" in b: return tap("eat")
	var m=g.enemy(s.p.pos,6.7)
	if m!=null: return fight(g,m)
	if app.shown_site=="current58": return tap("use",1.2)
	if "cycle" in b and g.nearby().any(func(v):return v[0]=="current58"): return tap("cycle",.5)
	var moved=s.p.pos.distance_to(last_pos)
	if moved<5: moves+=moved
	stuck=stuck+1 if moved<.035 else 0
	last_pos=s.p.pos
	walking+=1
	return walk(g,g.currents.target(g)[1],true)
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
	if goal=="": advance()
	if chatting: return letter()
	var s58=g.s
	var e58=s58.currents.open
	if e58 and e58.phase=="offer" and app.page=="":
		if pursue<0: notified=-1
		else: marked=false
	if app.page=="" and e58 and notified!=s58.currents.n:
		notified=s58.currents.n
		if e58.phase=="offer" or notified%5 not in [1,4] or (not e58.k in s58.currents.lore and notified>5):
			pursue=notified
			marked=false
			event_start=wall_ms
		record("opportunity",{"case":notified,"pursue":pursue,"goal":goal})
	if pursue>=0 and not (app.page=="current58" and wall_ms-page_since>8200): return hunt_current(g,b)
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
	cfg.calls=142
	cfg.budget=214218
	cfg.key=OS.get_environment("MT_PROVIDER_KEY")
	OS.unset_environment("MT_PROVIDER_KEY")
	if cfg.key.is_empty(): return false
	var ledger=OS.get_environment("MT_TEST_METER")
	app.personal.ledger_path=ledger if ledger.is_absolute_path() else out+"/meter"
	if not ledger.is_absolute_path() or not app.personal.load_meter() or app.personal.usage.calls<112 or app.personal.usage.spent<144218 or app.personal.usage.calls>=142: return false
	if not app.personal.open(app.ai,cfg): return false
	var deadline=Time.get_ticks_msec()+45000
	while app.ai.source=="checking" and Time.get_ticks_msec()<deadline: await process_frame
	return app.ai.mode=="cloud"

func run():
	var args=OS.get_cmdline_user_args()
	if args.size()!=4 or args[0]!="mature" or not args[1].is_absolute_path() or int(args[2])<1 or args[3] not in ["offline","live"]:
		print("Expected -- mature ABSOLUTE_NEW_OUTPUT SECONDS offline|live")
		quit(2)
		return
	out=args[1].replace("\\","/").trim_suffix("/")
	seconds=int(args[2])
	real=args[3]=="live"
	if DisplayServer.get_name()=="headless" or FileAccess.file_exists(out+"/events.jsonl") or DirAccess.dir_exists_absolute(out+"/frames") or not FileAccess.file_exists(out+"/save/000000002804.sav") or DirAccess.make_dir_recursive_absolute(out+"/frames")!=OK:
		print("Need a desktop renderer and a new writable output directory")
		quit(2)
		return
	Engine.max_fps=30
	root.size=Vector2i(960,540)
	diag=FileAccess.open(out+"/slow.jsonl",FileAccess.WRITE)
	events=FileAccess.open(out+"/events.jsonl",FileAccess.WRITE)
	timeline=FileAccess.open(out+"/frames.csv",FileAccess.WRITE)
	if events==null or timeline==null:
		quit(2)
		return
	timeline.store_line("frame,ms")
	var stock=OS.get_environment("MT_STOCK591")=="1"
	maintain60=not stock and OS.get_environment("MT_RENDER60")=="1"
	if maintain60: RenderingServer.frame_post_draw.connect(submitted60)
	if stock: root.always_on_top=true
	app=preload("res://main.gd").new() if stock else capture_script().new()
	app.name="SnowGarden"
	app.snapshot_path=out+"/save"
	root.add_child(app)
	if app.g.vault.seq!=2804 or app.g.vault.damaged:
		print("Historical snapshot load failed")
		quit(2)
		return
	app.g.currents.test_trace=observe
	if OS.get_environment("MT_PROFILE591")=="1":
		rate591=int(OS.get_environment("MT_RATE591"))
		assert(rate591 in [30,60])
		app.set_display(int(rate591==30),false)
		dense591=OS.get_environment("MT_ROUTE591")=="dense"
		fixed591=OS.get_environment("MT_ROUTE591") in ["fixed","idle"]
		idle591=OS.get_environment("MT_ROUTE591")=="idle"
		record_images=OS.get_environment("MT_RECORD591")=="1"
		profile=FileAccess.open(out+"/profile.csv",FileAccess.WRITE)
		gpu591=OS.get_environment("MT_GPU591")=="1"
		hidden591=OS.get_environment("MT_HIDE591")=="1"
		if gpu591: RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
		profile.store_line("elapsed_us,frame_us,focused,drawable,rendered,forced,readback_us,process_us,draw_calls,heap,game_ms,page,network_us,sim_us,steps,save_us,encode_us,validate_us,compare_us,io_us"+(",render_cpu_ms,render_gpu_ms" if gpu591 else "")+(",submitted" if maintain60 else ""))
		root.grab_focus()
	if real and not await connect_live():
		record("connection_failed")
		app.free()
		quit(2)
		return
	for warmup in 4: await process_frame
	if stock:
		for i in 180:
			if root.has_focus(): break
			await process_frame
	if dense591: arena591()
	record("start",{"live":real,"target_s":seconds,"fps":PICTURES_PER_SECOND if record_images else 0})
	start=Time.get_ticks_usec()
	while failed=="":
		wall_ms=int((Time.get_ticks_usec()-start)/1000)
		frames=int(wall_ms*30/1000)
		measure_frames()
		if hidden591 and wall_ms>=5000:
			hidden591=false
			root.mode=Window.MODE_MINIMIZED
		if wall_ms>=seconds*1000: break
		if frames>=until: released()
		monitor()
		if record_images and wall_ms*PICTURES_PER_SECOND>=samples*1000:
			var t59=Time.get_ticks_usec()
			capture()
			capture_us=Time.get_ticks_usec()-t59
		if frames>=until:
			var row=next591()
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
	var verified=saved and restored.s.currents==g.s.currents and restored.s.folk==g.s.folk and restored.s.annals==g.s.annals and restored.s.done==g.s.done
	var summary=stats()
	summary.merge({"saved":saved,"verified":verified,"error":failed,"target_s":seconds,"live":real,"outcomes":outcomes})
	if profile:
		profile.close()
		summary.merge({"dense_fixture":dense591,"stock_focus":stock,"movement":length591,"lab":g.s.currents.get("lab",{}),"book":g.s.currents.book})
		summary.merge({"fps_cap":rate591,"recording":record_images,"fixed_inputs":fixed591})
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
