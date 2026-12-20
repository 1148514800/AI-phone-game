extends "res://tests/valley23.gd"
# Bounded first-departure test. Add the temporary test CA to this client
# process alone. All hostname, credential and gameplay checks remain active.
class LocalTLS extends "res://ai.gd":
	var trust=X509Certificate.new()
	func make_http(timeout):
		var h=super.make_http(timeout)
		h.set_tls_options(TLSOptions.client(trust))
		return h

func run():
	started=Time.get_ticks_msec()
	trial=load("res://main.tscn").instantiate()
	trial.snapshot_path="user://tls23-"+Crypto.new().generate_random_bytes(12).hex_encode()
	trial.ai.free()
	var ai=LocalTLS.new()
	trial.ai=ai
	root.add_child(trial)
	var live="live" in OS.get_cmdline_user_args()
	if ai.trust.load(OS.get_environment("MT_TEST_CERT"))!=OK: return await stop(2,"Test CA missing")
	var endpoint=OS.get_environment("MT_TEST_URL")
	var token=OS.get_environment("MT_TEST_TOKEN")
	if live:
		trial.show_page("network")
		trial.fields[1].text=endpoint+" "+token
		trial.action("connect")
		if trial.fields[1].text!="": return await stop(2,"Rejected setup")
	else: ai.configure(endpoint,token)
	while ai.source=="checking" and Time.get_ticks_msec()-started<6000: await process_frame
	if ai.mode!=("cloud" if live else "mock") or not ai.supports_dialog: return await stop(2,"Handshake failed")
	trial.action("begin")
	trial.action("guild")
	trial.action("quests")
	trial.action("quest_herb")
	var g=trial.g
	if g.s.market.commission!="herb" or g.s.joined or g.s.monsters.size()!=22: return await stop(2,"Fresh journey required")
	emit_row("start",{"mode":ai.mode,"model":ai.model_name,"enemies":g.s.monsters.size(),"tls":true})
	while ai.pending.is_empty() and g.s.clock<6: await process_frame
	if ai.pending.is_empty(): return await stop(2,"No decision requested")
	var q=ai.pending.duplicate(true)
	var who=q.actor_id
	emit_row("request",{"id":q.request_id,"actor":who,"allowed":q.context.allowed,"commission":g.s.market.commission})
	while ai.outcomes.is_empty() and g.s.clock<20: await process_frame
	if ai.outcomes.is_empty(): return await stop(2,"Unresolved")
	var event=ai.outcomes.back().duplicate()
	emit_row("outcome",event)
	var ok=event.reason=="ok"
	if ok and (ai.last_request_id!=q.request_id or (live and ai.last_receipt.get("request_id")!=q.request_id)):
		return await stop(2,"No matching receipt")
	var choice=ai.last_action
	var f=g.s.folk[who]
	if ok:
		emit_row("decision",{"id":q.request_id,"actor":who,"source":ai.source,"choice":choice,"say":ai.last_say,"display":f.dialog.back().text,"receipt":ai.last_receipt.duplicate(),"jobs":f.jobs.duplicate()})
	# Only the first unsolicited decision is billed per new game. The local
	# engine executes it. No injected moves, foes, tasks, stats or items.
	ai.configure("","")
	if not ok: return await stop(1,event.reason)
	if choice=="decline": return await stop(1,"declined")
	var begin=g.guild.actor(g.s,who).pos
	var distance=0.0
	Engine.time_scale=3
	while g.s.clock<155 and f.trips==0 and not f.lost:
		participate()
		await process_frame
		distance=maxf(distance,g.guild.actor(g.s,who).pos.distance_to(begin))
	participate()
	Engine.time_scale=1
	var saved=g.save()
	var state=g.vault.restore()
	var copy=state.folk[who]
	saved=saved and copy.trips==f.trips and copy.xp==f.xp and copy.bag==f.bag and copy.known==f.known and copy.clouds==f.clouds and copy.trust==f.trust
	var success=saved and f.trips>0 and distance>4 and f.mem.any(func(m):return m.key=="report")
	emit_row("end",{"actor":who,"trips":f.trips,"xp":f.xp,"max_distance":distance,"saved":saved,"history":f.mem.map(func(e):return [e.time,e.key,e.result]),"joins":joins,"shared_reports":completed,"finished":success})
	await stop(0 if success else 1,"Shared return" if success and completed else "Solo return" if success else "Journey interrupted")

func stop(code_,why):
	print("TRIAL ",code_," ",why)
	trial.queue_free()
	await process_frame
	quit(code_)
