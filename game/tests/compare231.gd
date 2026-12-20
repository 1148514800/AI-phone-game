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


var live=false
var accounted={}
var casts=0
var invalid=false
var dialogue=[34.0,35.2,54.0,68.0,84.0,102.0]
var order=["shi","mi","wu","xia","tao","shi"]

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
		"receipt":ai.last_receipt.duplicate(),"wait_frames":frames-requests_frame.get(rid,frames),"jobs":f.jobs.duplicate(),"local_jobs":control.g.s.folk[actor].jobs.duplicate()})
	sample()

func observe(ai):
	var active=ai.flights() if ai.has_method("flights") else [ai.pending]
	for q in active:
		if q.is_empty() or requests.has(q.request_id): continue
		requests[q.request_id]=q.actor_id
		requests_frame[q.request_id]=frames
		emit_row("request",{"id":q.request_id,"actor":q.actor_id,"mode":q.context.get("kind","plan"),"allowed":q.context.allowed,"prior_turns":q.context.status.get("conversation",[]).size(),"commission":trial.g.s.market.commission,"team":trial.g.s.market.team,"trial":profile(trial.g,q.actor_id),"local":profile(control.g,q.actor_id)})
	for item in ai.outcomes:
		if accounted.has(item.id): continue
		accounted[item.id]=true
		var row=item.duplicate()
		row.channel=row.kind
		emit_row("outcome",row)

func run():
	started=Time.get_ticks_msec()
	trial=start_scene()
	control=start_scene()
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
	for app in [trial,control]:
		app.action("begin")
		app.action("guild")
		app.action("quests")
		app.action("quest_herb")
		if app.g.s.market.commission!="herb" or app.page!="" or app.g.s.monsters.size()!=22: invalid=true
	var g=trial.g
	emit_row("start",{"engine":Engine.get_version_info().string,"participants":g.guild.IDS,"enemies":g.s.monsters.size(),"provider":ai.model_name,"mode":ai.mode,"window":duration})
	var shown={}
	var closed=false
	while Time.get_ticks_msec()-started<(duration+120)*1000:
		await process_frame
		frames+=1
		observe(ai)
		if g.radio.active(g) and g.radio.card!=shown:
			shown=g.radio.card.duplicate()
			emit_row("field_message",shown.duplicate())
		participate()
		if g.s.clock>=next_sample:
			next_sample=g.s.clock+3.0
			sample()
		if not closed and (g.s.clock>=duration or requests.size()>=limit or ai.mode==""):
			# Stop authorising new requests, allow current ones to finish.
			ai.next_auto=Time.get_ticks_msec()+180000
			if requests.size()==accounted.size() or ai.mode=="":
				ai.configure("","")
				closed=true
				done_at=g.s.clock+8
			continue
		if closed:
			if g.s.clock>=done_at and (leader=="" or g.s.clock>done_at+98): break
			continue
		if asked<order.size() and g.s.clock>=dialogue[asked]:
			var who=order[asked]
			var question=inquiries[who] if asked<5 else "为什么？"
			trial.show_page("folk_"+who)
			trial.action("exchange")
			trial.fields[0].text=question
			trial.action("send_letter")
			asked+=1
			emit_row("player_question",{"actor":who,"text":question,"turn":1 if asked<=5 else 2})
			if trial.page!="": trial.show_page("")
			observe(ai)
	sample()
	var saved=g.save() and control.g.save()
	var restored=g.vault.restore()
	var actors={}
	for id in g.guild.IDS:
		var f=restored.folk[id]
		saved=saved and f.trips==g.s.folk[id].trips and f.clouds==g.s.folk[id].clouds and f.bag==g.s.folk[id].bag and f.trust==g.s.folk[id].trust and f.known==g.s.folk[id].known
		actors[id]={"world":profile(g,id),"local":profile(control.g,id),"history":f.mem.map(func(e):return [e.time,e.key,e.result])}
	emit_row("end",{"requests":requests.size(),"received":received.size(),"decisions":accepted,"divergence":changed.keys(),"saved":saved,"history":actors,"local_clock":control.g.s.clock,"joined_count":joins,"escorts_finished":completed})
	var ok=not invalid and saved and requests.size()<=limit and requests.size()==accounted.size() and requests.size()>0
	print("PASS trace integrity" if ok else "INCOMPLETE trace")
	trial.queue_free()
	control.queue_free()
	await process_frame
	quit(0 if ok else 1)
