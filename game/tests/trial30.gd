extends SceneTree
# Record unforced decisions on a public eastern commission and a walk back home.
var trial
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
var questions=[["shi","从折枝驿走到灯河镇，有哪段路要留意？"],["mi","你有什么计划？"],["wu","最近有什么发现？"],["tao","你店里还有吃的吗？"],["xia","你觉得风轮和山泉有关吗？"]]
var frames=0
var asked=0
var seen={}
var stage=0
var reunited={}
var outcomes={}
var invalid=false
var live=false
var late_question=false

func _initialize():
	Engine.max_fps=60
	call_deferred("run")

# Only this process trusts the short-lived test CA. Hostname checks stay on.
class VerifiedChannel extends "res://ai.gd":
	func make_http(timeout):
		var h=super.make_http(timeout)
		var cert=X509Certificate.new()
		if cert.load(OS.get_environment("MT_TEST_CERT"))!=OK: push_error("No test certificate")
		h.set_tls_options(TLSOptions.client(cert))
		return h

func start_scene():
	var app=load("res://main.tscn").instantiate()
	app.snapshot_path="user://valley-"+Crypto.new().generate_random_bytes(12).hex_encode()
	app.ai.free()
	app.ai=VerifiedChannel.new()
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

func resolved(actor,kind,ok):
	if not ok: return
	var ai=trial.ai
	var rid=ai.last_request_id
	if rid in received or ai.last_actor!=actor or (live and (ai.source!="cloud" or ai.last_receipt.get("request_id")!=rid)) or (not live and ai.source!="mock"):
		invalid=true
		return
	var f=trial.g.s.folk[actor]
	received[rid]=actor
	accepted[actor]=accepted.get(actor,0)+1
	emit_row("accepted",{"id":rid,"actor":actor,"mode":kind,"choice":ai.last_action,"say":ai.last_say,"shown_text":f.dialog.back().text,
		"receipt":ai.last_receipt.duplicate(),"wait_frames":frames-requests_frame.get(rid,frames),"jobs":f.jobs.duplicate()})

func observe(ai):
	var active=ai.flights() if ai.has_method("flights") else [ai.pending]
	for q in active:
		if q.is_empty() or requests.has(q.request_id): continue
		requests[q.request_id]=q.actor_id
		requests_frame[q.request_id]=frames
		emit_row("request",{"id":q.request_id,"actor":q.actor_id,"mode":q.context.get("kind","plan"),"allowed":q.context.allowed,"prior_turns":q.context.status.get("conversation",[]).size(),"commission":trial.g.s.market.commission,"team":trial.g.s.market.team,"trial":profile(trial.g,q.actor_id)})
	for item in ai.outcomes:
		if outcomes.has(item.id): continue
		outcomes[item.id]=true
		var row=item.duplicate()
		row.channel=row.kind
		emit_row("outcome",row)

func measure():
	var g=trial.g
	for id in g.guild.IDS:
		var f=g.s.folk[id]
		var at=g.guild.actor(g.s,id).pos
		for item in f.mem:
			if seen.has(item.serial): continue
			seen[item.serial]=true
			emit_row("memory",{"actor":id,"event":item.key,"text":item.result,"mission":f.mission,"source":item.source,"at":[item.place.x,item.place.y],"state":profile(g,id)})
		if seen.size()>0 and f.rounds.has("east_trip") and g.in_reach(at,3.2) and not id in reunited:
			reunited[id]=true
			emit_row("reunion",{"actor":id,"known":f.known.duplicate(),"state":profile(g,id),"experience":g.guild.roam.account(f)})
	if g.s.clock>=next_sample:
		next_sample=g.s.clock+4
		var summary={}
		for id in g.guild.IDS: summary[id]=profile(g,id)
		emit_row("sample",{"state":summary,"pos":[g.s.p.pos.x,g.s.p.pos.y],"region":g.s.reach.region})

func visit():
	var g=trial.g
	var s=g.s
	var destinations=[g.reach.SITES.post[0],g.reach.SITES.hall[0],g.reach.SITES.pier[0],g.DESK]
	if stage>=4: return
	if stage==2 and s.clock<56.0: return
	var dest=destinations[stage]
	if not g.in_reach(dest,0.75):
		trial.joystick=0
		trial.stick=g.map.step_to(s.p.pos,dest)
		return
	trial.joystick=-1
	trial.stick=Vector2.ZERO
	if stage<3:
		g.interact(["far_post","far_hall","far_pier"][stage])
		trial.action(["ride_pier","take_pump","ride_post"][stage])
		if trial.page!="": trial.show_page("")
	emit_row("arrival",{"step":stage,"pos":[s.p.pos.x,s.p.pos.y],"order":s.reach.task})
	stage+=1

func chat(who,words):
	trial.show_page("folk_"+who)
	trial.action("exchange")
	trial.fields[0].text=words
	trial.action("send_letter")
	if trial.page!="": trial.show_page("")
	emit_row("player_question",{"actor":who,"text":words})

func run():
	started=Time.get_ticks_msec()
	trial=start_scene()

	var ai=trial.ai
	live="live" in OS.get_cmdline_user_args()
	limit=int(OS.get_environment("MT_TRIAL_LIMIT"))
	var duration=OS.get_environment("MT_SECONDS").to_float()
	var url=OS.get_environment("MT_TEST_URL")
	var token=OS.get_environment("MT_TEST_TOKEN")
	if live:
		trial.show_page("network")
		trial.fields[1].text=url+" "+token
		trial.action("connect")
	else: ai.configure(url,token)
	while ai.source=="checking" and Time.get_ticks_msec()-started<6200: await process_frame
	if not ai.supports_dialog or ai.mode!=("cloud" if live else "mock"):
		push_error("Handshake failed")
		quit(2)
		return
	ai.plan_resolved.connect(resolved)
	trial.action("begin_east")
	var g=trial.g
	emit_row("start",{"seed":g.s.reach.seed,"engine":Engine.get_version_info().string,"participants":g.guild.IDS,"enemies":g.s.monsters.size(),"provider":ai.model_name,"mode":ai.mode,"window":duration})
	var closing=false
	var shown={}
	while Time.get_ticks_msec()-started<(duration+30)*1000:
		await process_frame
		frames+=1
		observe(ai)
		measure()
		if g.radio.active(g) and g.radio.card!=shown:
			shown=g.radio.card.duplicate()
			emit_row("field_message",shown.duplicate())
		if g.s.clock>=duration or requests.size()>=limit-1 or ai.mode=="": closing=true
		if closing:
			ai.next_auto=Time.get_ticks_msec()+300000
			ai.pool.second.next_auto=ai.next_auto
			if requests.size()==outcomes.size() and ai.pool.queue.is_empty(): break
			continue
		visit()
		if asked<questions.size() and g.s.clock>=[18,29,48,68,88][asked]:
			chat(questions[asked][0],questions[asked][1])
			asked+=1
			observe(ai)
		elif asked==5 and not late_question and not reunited.is_empty():
			chat(reunited.keys()[0],"这趟远行拿什么和岚铎换了东西？")
			late_question=true
			observe(ai)
	ai.configure("","")
	emit_row("offline",{"count":requests.size()})
	# No more cloud requests. Use the existing tick for any journeys still on the road.
	if duration>30:
		for i in 25*235:
			g.tick(0.04,Vector2.ZERO,false)
			if i%5==0: measure()
			if g.s.clock>270 and reunited.size()>=2: break
	measure()
	var saved=g.save()
	var restored=g.vault.restore()
	var actors={}
	for id in g.guild.IDS:
		var f=restored.folk[id]
		saved=saved and f==g.s.folk[id] and restored.reach==g.s.reach
		actors[id]=profile(g,id)
	emit_row("end",{"requests":requests.size(),"decisions":accepted,"saved":saved,"actors":actors,"reunited":reunited.keys(),"commission":g.s.reach.task})
	var ok=not invalid and saved and not g.s.joined and requests.size()<=limit and requests.size()==outcomes.size() and requests.size()>0 and g.s.reach.task=="pump"
	print("PASS trace integrity" if ok else "INCOMPLETE trace")
	trial.queue_free()
	await process_frame
	quit(0 if ok else 1)
