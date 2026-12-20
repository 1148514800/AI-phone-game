extends SceneTree
# Two new journeys, same terrain, unedited cast, equal frame durations.
# Only starts both worlds, then optional player questions after a full autonomous round. No actions or
# destinations are injected, and no encounter is removed or pacified.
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
var second={"shi":"你说的那位同伴，最擅长什么？","mi":"那要是两边都想保住呢？","wu":"那我能帮你什么忙？","xia":"那条线索为什么重要？","tao":"那在出发前，我要怎么准备？"}
var asked=0
var next_chat=54.0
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
	if g.s.monsters.size()!=control.g.s.monsters.size() or g.s.folk.size()!=5 or g.s.joined or g.s.monsters.size()<22:
		return await finish(false,"Fresh worlds required")
	emit_row("start",{"engine":Engine.get_version_info().string,"participants":g.guild.IDS,"enemies":g.s.monsters.size(),"provider":ai.model_name,"mode":ai.mode})
	var latest=""
	var last_frame=0
	var shown={}
	while Time.get_ticks_msec()-started<limit*12000+55000:
		await process_frame
		frames+=1
		if g.radio.active(g) and g.radio.card.source in ["云端","模拟"] and g.radio.card!=shown:
			shown=g.radio.card.duplicate()
			emit_row("field_message",shown.duplicate())
		if g.s.clock>=next_sample:
			next_sample=g.s.clock+5.0
			sample()
		if done_at>0:
			if g.s.clock>=done_at: break
			continue
		if limit>=14 and g.s.clock>=next_chat and asked<10 and ai.pending.is_empty() and requests.size()<limit and ai.mode!="" and (ai.last_request_id=="" or ai.last_request_id==latest):
			var who=g.guild.IDS[asked%5]
			var question=inquiries[who] if asked<5 else second[who]
			trial.show_page("folk_"+who)
			trial.action("exchange")
			trial.fields[0].text=question
			trial.action("send_letter")
			asked+=1
			emit_row("player_question",{"actor":who,"text":question,"turn":1 if asked<=5 else 2})
			next_chat=g.s.clock+4.1
		if not ai.pending.is_empty() and not requests.has(ai.pending.request_id):
			var q=ai.pending
			last_frame=frames
			requests[q.request_id]=q.actor_id
			requests_frame[q.request_id]=frames
			emit_row("request",{"id":q.request_id,"actor":q.actor_id,"mode":q.context.get("kind","plan"),"allowed":q.context.allowed,"prior_turns":q.context.status.get("conversation",[]).size(),"trial":profile(g,q.actor_id),"local":profile(control.g,q.actor_id)})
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
	emit_row("end",{"requests":requests.size(),"received":received.size(),"decisions":accepted,"divergence":changed.keys(),"saved":saved,"history":actors,"local_clock":control.g.s.clock})
	var ok=saved and requests.size()<=limit and accepted.size()==5 and changed.size()>=2 and received.size()>=6 and (limit<20 or asked==10)
	await finish(ok,"Matched, persisted decisions "+str(accepted)+" differing states "+str(changed.keys()))
