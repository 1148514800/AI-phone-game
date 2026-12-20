extends SceneTree
# Two identical new journeys take the herb commission. In the trial, a player
# can accept an unsolicited face-to-face invite, walk alongside the traveller
# and defend them. No edits to AI choices, actor stats, inventory or encounters.
var trial
var control
var rows=[]
var requests={}
var received={}
var requests_frame={}
var accepted={}
var changed={}
var next_sample=0.0
var started
var limit=20
var done_at=0.0
var inquiries={"shi":"刚才你和谁结伴了？路上危险吗？","mi":"种园和山下的水，你觉得应该优先保住哪边？","wu":"你现在的目标是什么？遇到什么麻烦了？","xia":"你看过哪些水路证据，接下来准备去哪？","tao":"柜台还有干粮吗？最近最缺什么？"}
var asked=0
var next_chat=107.0
var frames=0

func _initialize():
	Engine.max_fps=60
	call_deferred("run")

func start_scene():
	var app=load("res://main.tscn").instantiate()
	app.snapshot_path="user://valley-"+Crypto.new().generate_random_bytes(12).hex_encode()
	root.add_child(app)
	return app

func emit_row(event,data):
	data.kind=event
	data.game_s=snapped(trial.g.s.clock,0.01)
	data.wall_ms=Time.get_ticks_msec()-started
	rows.append(data)
	print("TRACE ",JSON.stringify(data))

func profile(g,id):
	var f=g.s.folk[id]
	var a=g.guild.actor(g.s,id)
	return {"pos":[snapped(a.pos.x,0.1),snapped(a.pos.y,0.1)],"food":f.rations,"hp":a.hp,"coins":f.coin,
		"trip":f.trips,"xp":f.xp,"mission":f.mission,"task":f.jobs[0] if f.jobs else "rest","stance":f.stance,
		"bag":f.bag.duplicate(),"last":f.last,"tool":f.tool,"relations":f.trust.duplicate(),"actions":f.clouds}

func sample():
	var states={}
	for id in trial.g.guild.IDS:
		var a=profile(trial.g,id)
		var b=profile(control.g,id)
		states[id]={"trial":a,"local":b}
		if accepted.has(id) and (a.mission!=b.mission or a.bag!=b.bag or a.trip!=b.trip or a.stance!=b.stance or a.task!=b.task):
			changed[id]=true
	emit_row("sample",{"states":states,"people":states.size(),"alive":trial.g.s.monsters.filter(func(m):return m.hp>0).size(),"local_alive":control.g.s.monsters.filter(func(m):return m.hp>0).size()})

var leader=""
var joined_at=0.0
var joins=0
var completed=0
var next_move=0.0
var last_meeting=""
var previous_task=""

func participate():
	var g=trial.g
	var s=g.s
	if g.radio.active(g) and g.radio.card.get("invite",false) and leader=="":
		var id=g.radio.card.id
		var mark=id+str(g.radio.card.until)
		if mark!=last_meeting:
			last_meeting=mark
			emit_row("invitation",{"actor":id,"card":g.radio.card.duplicate(),"distance":s.p.pos.distance_to(g.guild.actor(s,id).pos),"objective":s.folk[id].mission})
			trial.action("road_reply")
			trial.action("accept_meet")
			if s.market.team==id:
				joins+=1
				leader=id
				joined_at=s.clock
				emit_row("join",{"actor":id,"jobs":s.folk[id].jobs.duplicate(),"before_food":s.food,"trip":s.folk[id].trips})
			elif trial.page!="": trial.action("close")
	if leader=="": return
	var f=s.folk[leader]
	if s.market.team!=leader:
		var delivered=f.mem.any(func(e):return e.key=="team" and e.time>=int(joined_at))
		if delivered: completed+=1
		emit_row("return",{"actor":leader,"delivered":delivered,"after_food":s.food,"trip":f.trips,"last":f.last})
		trial.joystick=-1
		trial.held=-1
		trial.stick=Vector2.ZERO
		leader=""
		previous_task=""
		return
	if g.s.clock<next_move or trial.page!="": return
	next_move=g.s.clock+0.08
	var a=g.guild.actor(s,leader)
	if previous_task!=str(f.jobs):
		previous_task=str(f.jobs)
		emit_row("route_step",{"actor":leader,"jobs":f.jobs.duplicate(),"player":[s.p.pos.x,s.p.pos.y],"nearby":g.in_reach(a.pos,3.2),"xp":f.xp,"bag":f.bag.duplicate()})
	trial.joystick=0
	trial.stick=Vector2.ZERO if g.in_reach(a.pos,1.5) else g.map.step_to(s.p.pos,a.pos)
	trial.held=1 if g.enemy(s.p.pos,2)!=null else -1
	if s.p.hp<46 and s.food and s.meal_cd<=0: trial.action("eat")
	if a.hp<=0 and g.in_reach(a.pos,2.4): g.interact("xia" if leader=="xia" else "folk_"+leader)
	if g.enemy(s.p.pos,5)!=null and s.spell_cd<=0 and s.energy>=50: trial.action("fire")

func finish(ok,reason):
	print("PASS " if ok else "INCOMPLETE ",reason)
	trial.ai.invalidate()
	control.queue_free()
	trial.queue_free()
	await process_frame
	quit(0 if ok else 1)

func run():
	started=Time.get_ticks_msec()
	trial=start_scene()
	control=start_scene()
	var ai=trial.ai
	var live="live" in OS.get_cmdline_user_args()
	limit=int(OS.get_environment("MT_TRIAL_LIMIT"))
	if not ai.configure(OS.get_environment("MT_TEST_URL"),OS.get_environment("MT_TEST_TOKEN")): return await finish(false,"No test endpoint")
	while ai.source=="checking" and Time.get_ticks_msec()-started<6300: await process_frame
	if not ai.supports_dialog or ai.mode!=("cloud" if live else "mock"): return await finish(false,"Missing compatible gateway")
	trial.action("begin")
	control.action("begin")
	var g=trial.g
	for app in [trial,control]:
		app.action("guild")
		app.action("quests")
		app.action("quest_herb")
		if app.g.s.market.commission!="herb" or app.page!="": return await finish(false,"Commission not taken")
	if g.s.monsters.size()!=control.g.s.monsters.size() or g.s.folk.size()!=5 or g.s.joined or g.s.monsters.size()<22:
		return await finish(false,"Fresh worlds required")
	emit_row("start",{"engine":Engine.get_version_info().string,"participants":g.guild.IDS,"enemies":g.s.monsters.size(),"provider":ai.model_name,"mode":ai.mode})
	var latest=""
	var last_frame=0
	var shown={}
	var accounted={}
	while Time.get_ticks_msec()-started<limit*16000+65000:
		await process_frame
		frames+=1
		if g.radio.active(g) and g.radio.card.source in ["云端","模拟"] and g.radio.card!=shown:
			shown=g.radio.card.duplicate()
			emit_row("field_message",shown.duplicate())
		if g.s.clock>=next_sample:
			next_sample=g.s.clock+5.0
			sample()
		for result in ai.outcomes:
			if accounted.has(result.id): continue
			accounted[result.id]=true
			var item=result.duplicate()
			item.channel=item.kind
			emit_row("outcome",item)
		participate()
		if done_at>0:
			if g.s.clock>=done_at and (leader=="" or g.s.clock>done_at+100): break
			continue
		if limit>=14 and g.s.clock>=next_chat and asked<5 and ai.pending.is_empty() and requests.size()<limit and ai.mode!="" and (ai.last_request_id=="" or ai.last_request_id==latest):
			var who=g.guild.IDS[asked%5]
			var question=inquiries[who]
			trial.show_page("folk_"+who)
			trial.action("exchange")
			trial.fields[0].text=question
			trial.action("send_letter")
			asked+=1
			emit_row("player_question",{"actor":who,"text":question,"turn":1 if asked<=5 else 2})
			next_chat=g.s.clock+6.1
		if not ai.pending.is_empty() and not requests.has(ai.pending.request_id):
			var q=ai.pending
			last_frame=frames
			requests[q.request_id]=q.actor_id
			requests_frame[q.request_id]=frames
			emit_row("request",{"id":q.request_id,"actor":q.actor_id,"mode":q.context.get("kind","plan"),"allowed":q.context.allowed,"commission":g.s.market.commission,"player_team":g.s.market.team,"prior_turns":q.context.status.get("conversation",[]).size(),"trial":profile(g,q.actor_id),"local":profile(control.g,q.actor_id)})
		if ai.last_request_id!="" and ai.last_request_id!=latest:
			latest=ai.last_request_id
			var id=ai.last_actor
			var f=g.s.folk[id]
			if requests.get(latest)!=id or (live and (ai.source!="cloud" or ai.last_receipt.get("request_id")!=latest)) or (not live and ai.source!="mock"):
				return await finish(false,"Unmatched receipt")
			received[latest]=id
			accepted[id]=accepted.get(id,0)+1
			emit_row("accepted",{"id":latest,"actor":id,"mode":ai.last_kind,"choice":ai.last_action,"say":ai.last_say,"wait_frames":frames-requests_frame.get(latest,last_frame),"shown_text":f.dialog.back().text,"receipt":ai.last_receipt.duplicate(),"card":g.radio.card.duplicate(),"jobs":f.jobs.duplicate(),"local_jobs":control.g.s.folk[id].jobs.duplicate()})
			sample()
		if (requests.size()>=limit and ai.pending.is_empty()) or ai.mode=="":
			ai.configure("","")
			done_at=g.s.clock+18
	sample()
	var saved=g.save() and control.g.save()
	var restored=g.vault.restore()
	var actors={}
	for id in g.guild.IDS:
		var f=restored.folk[id]
		saved=saved and f.trips==g.s.folk[id].trips and f.clouds==g.s.folk[id].clouds and f.bag==g.s.folk[id].bag
		actors[id]={"world":profile(g,id),"local":profile(control.g,id),"history":f.mem.map(func(e):return [e.time,e.key,e.result])}
	emit_row("end",{"requests":requests.size(),"received":received.size(),"decisions":accepted,"divergence":changed.keys(),"saved":saved,"history":actors,"local_clock":control.g.s.clock,"joined_count":joins,"escorts_finished":completed})
	var ok=saved and requests.size()<=limit and accepted.size()==5 and changed.size()>=2 and received.size()>=6 and (limit<20 or asked==5)
	await finish(ok,"Matched, persisted decisions "+str(accepted)+" differing states "+str(changed.keys()))
