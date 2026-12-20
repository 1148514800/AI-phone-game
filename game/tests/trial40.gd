extends SceneTree
# Real game loop. Fix only the new world seed. Observe before questioning anyone.
var trial
var rows=[]
var requests={}
var received={}
var requests_frame={}
var accepted={}
var next_sample=0.0
var started
var frames=0
var seen={}
var reunited={}
var outcomes={}
var invalid=false
var live=false
var group="field"
var limit=9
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
	app.snapshot_path=OS.get_environment("MT_SNAPSHOT")
	app.ai.free()
	app.ai=VerifiedChannel.new()
	root.add_child(app)
	return app

func emit_row(event,data):
	data.kind=event
	data.group=group
	data.game_s=snapped(trial.g.s.clock,0.01)
	data.wall_ms=Time.get_ticks_msec()-started
	rows.append(data)
	print("TRACE ",JSON.stringify(data))

func profile(g,id):
	var f=g.s.folk[id]
	var a=g.guild.actor(g.s,id)
	return {"pos":[snapped(a.pos.x,0.1),snapped(a.pos.y,0.1)],"food":f.rations,"hp":a.hp,"coins":f.coin,
		"trip":f.trips,"xp":f.xp,"mission":f.mission,"task":f.jobs[0] if f.jobs else "rest","stance":f.stance,
		"bag":f.bag.duplicate(),"last":f.last,"tool":f.tool,"relations":f.trust.duplicate(),"actions":f.clouds,"career":g.s.careers[id].duplicate(),"order":g.society.assignment(g,id).duplicate(true),"charter":g.society.org(g,id).duplicate(true),"growth":f.study.duplicate(true)}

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
	emit_row("accepted",{"id":rid,"actor":actor,"mode":kind,"choice":ai.last_action,"say":ai.last_say,"shown_text":f.dialog.back().text,"career":trial.g.s.careers[actor].duplicate(),
		"receipt":ai.last_receipt.duplicate(),"wait_frames":frames-requests_frame.get(rid,frames),"jobs":f.jobs.duplicate()})

func observe(ai):
	var active=ai.flights() if ai.has_method("flights") else [ai.pending]
	for q in active:
		if q.is_empty() or requests.has(q.request_id): continue
		requests[q.request_id]=q.actor_id
		requests_frame[q.request_id]=frames
		emit_row("request",{"id":q.request_id,"actor":q.actor_id,"mode":q.context.get("kind","plan"),"allowed":q.context.allowed,"question":q.context.get("message",""),"facts":q.context.status.duplicate(true),"prior_turns":q.context.status.get("conversation",[]).size(),"commission":trial.g.s.market.commission,"team":trial.g.s.market.team,"trial":profile(trial.g,q.actor_id)})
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
		emit_row("sample",{"state":summary,"wealth":g.society.wealth(g),"orders":g.s.econ.orders.duplicate(true),"pos":[g.s.p.pos.x,g.s.p.pos.y],"region":g.s.reach.region})

func chat(who,words):
	trial.show_page("folk_"+who)
	trial.action("exchange")
	trial.fields[0].text=words
	trial.action("send_letter")
	trial.show_page("guild")
	emit_row("player_question",{"actor":who,"text":words})


func interview(who,question):
	var ai=trial.ai
	if requests.size()>=limit or ai.mode=="": return
	var n=requests.size()
	chat(who,question)
	observe(ai)
	var stop=Time.get_ticks_msec()+13500
	while (ai.flights().size()>0 or ai.pool.queue.size()>0) and Time.get_ticks_msec()<stop:
		await process_frame
		frames+=1
		observe(ai)
	if requests.size()!=n+1: invalid=true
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

	var g=trial.g
	trial.action("begin")
	g=trial.g
	g.s.reach.seed=int(OS.get_environment("MT_SEED"))
	emit_row("start",{"seed":g.s.reach.seed,"engine":Engine.get_version_info().string,"provider":ai.model_name,"mode":ai.mode,"player":[g.s.p.pos.x,g.s.p.pos.y]})
	var stop=Time.get_ticks_msec()+125000
	while Time.get_ticks_msec()<stop:
		await process_frame
		frames+=1
		observe(ai)
		measure()
		if g.s.clock>=duration or requests.size()>=7 or ai.mode=="":
			ai.next_auto=Time.get_ticks_msec()+300000
			ai.pool.second.next_auto=ai.next_auto
			if ai.flights().is_empty(): break
	emit_row("local_clock",{"requests":requests.size(),"team":g.s.saga.team,"log":g.s.saga.log})
	trial.show_page("guild")
	# Complete the already chosen route without another automatic request.
	while g.s.clock<210:
		g.tick(.04,Vector2.ZERO,false)
		if int(g.s.clock*25)%5==0: measure()
	measure()
	var q=g.s.saga
	emit_row("settlement",{"log":q.log,"chronicle":q.chronicle,"links":q.links,"player":[g.s.p.pos.x,g.s.p.pos.y]})
	emit_row("society",{"clock":g.s.clock,"companies":g.s.society.duplicate(true),"economy":g.s.econ.duplicate(true),"careers":g.s.careers.duplicate(true),"wealth":g.society.wealth(g)})
	group="recall"
	var experienced=g.guild.IDS.duplicate()
	experienced.sort_custom(func(a,b):return g.s.society.trips[a]>g.s.society.trips[b])
	for actor in experienced.slice(0,2):
		await interview(actor,"你已交了几单货？累计实收多少灯铢运费？请只说运单和运费。")
	ai.configure("","")
	var saved=g.save()
	var restored=g.vault.restore()
	var actors={}
	for id in g.guild.IDS:
		actors[id]=profile(g,id)
		saved=saved and restored.folk[id]==g.s.folk[id]
	saved=saved and restored.saga==q and restored.econ==g.s.econ and restored.society==g.s.society and restored.careers==g.s.careers
	emit_row("end",{"requests":requests.size(),"received":received.size(),"decisions":accepted,"saved":saved,"actors":actors})
	var ok=not invalid and saved and not g.s.joined and requests.size()<=limit and requests.size()==outcomes.size() and requests.size()>0
	print("PASS trace integrity" if ok else "INCOMPLETE trace")
	trial.queue_free()
	await process_frame
	quit(0 if ok else 1)
