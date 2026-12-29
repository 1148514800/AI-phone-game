extends "voices512.gd"
# Wall time for all in-flight work. No manually selected actor, choices, weather,
# stock, team or event in either arm. The traveller declines invitations.
var resolved_ids={}
var prior={}
func capture(g,proof):
	var s=g.s
	var e=s.currents.open
	var now={"n":s.currents.n,"stage":e.get("stage",-1),"case":e.get("k",""),"crew":e.get("crew",[]).duplicate(),"state":e.get("phase",""),"method":e.get("tactic",""),"why":e.get("rethink",""),"saga":s.saga.dialog.get("seq",-1),"step":s.saga.dialog.get("step",""),"team":s.saga.team.get("ids",[]).duplicate()}
	now.routes=s.voyages.methods.duplicate()
	now.personal=s.voyages.reports.duplicate(true)
	if now!=prior:
		prior=now.duplicate(true)
		now.t=snapped(s.clock,.1)
		if not e and s.currents.book: now.settled=s.currents.book.back().duplicate(true)
		if s.saga.dialog: now.words=s.saga.dialog.get("line","")
		if e: now.intent=[e.way,e.source,e.said]
		proof.events.append(now)
		print("stage ",now.t," ",now.n," ",now.state," ",now.crew," ",now.step)
func summary(g):
	var cast={}
	for id in g.guild.IDS:
		var f=g.s.folk[id]
		cast[id]={"xp":f.xp,"trips":f.trips,"food":f.rations,"trust":f.trust.duplicate(),"goal":f.arc.title,"stage":f.arc.state,"expertise":g.currents.road.proof(g.s,id),"decisions":f.clouds,"receipts":f.mem.slice(-3).duplicate(true)}
	return cast
func exercise(proof):
	var ai=app.ai
	var g=app.g
	proof.save=g.vault.seq
	proof.clock=g.s.clock
	if g.vault.seq!=3289 or g.vault.damaged: return "save"
	app.set_process(false)
	if proof.live:
		app.personal.ledger_path=OS.get_environment("MT_TEST_METER")
		if not FileAccess.file_exists(app.personal.ledger_path) or not app.personal.load_meter(): return "ledger"
		proof.before=usage()
		if proof.before.calls!=initial or initial<162 or limit>212 or limit<=initial or proof.before.spent>=352412 or app.personal.usage.locked or app.personal.usage.inflight: return "budget"
		var cfg=app.personal.defaults()
		cfg.calls=limit
		cfg.budget=352412
		cfg.key=OS.get_environment("MT_PROVIDER_KEY")
		OS.unset_environment("MT_PROVIDER_KEY")
		if cfg.key=="" or not app.personal.open(ai,cfg): return "not_opened"
		var stop_at=Time.get_ticks_msec()+17000
		while ai.source=="checking" and Time.get_ticks_msec()<stop_at: await process_frame
		if ai.mode!="cloud": return "connection"
		proof.connection=usage()

	app.set_process(false)
	proof.events=[]
	proof.start=summary(g)
	var when=Time.get_ticks_msec()
	var target=g.s.clock+(1270 if proof.full else 220)
	var dt=.05
	var memo={}
	while g.s.clock<target or ai.flights():
		if proof.live or int(g.s.clock*20)%100==0: await process_frame
		ai.pool.poll(ai,g)
		for r in ai.outcomes:
			if r.id in resolved_ids: continue
			resolved_ids[r.id]=true
			var turn=memo.get(r.id,{})
			turn.outcome=r.duplicate(true)
			turn.time=g.s.clock
			turn.meter=usage()
			if r.reason=="ok" and ai.last_request_id==r.id:
				turn.reply=ai.last_say
				turn.action=ai.last_action
				turn.receipt=ai.last_receipt.duplicate(true)
				turn.shown=g.s.folk[r.actor].dialog.slice(-1).duplicate(true)
			proof.turns.append(turn)
			print("resolved ",r.actor," ",r.reason," ",r.get("choice","")," ",turn.meter.calls)
		if g.s.clock>=target: break
		g.council.tick(g,ai)
		for q in ai.flights():
			if q.request_id not in memo:
				var st=q.context.status
				memo[q.request_id]={"actor":q.actor_id,"sent":g.s.clock,"n":g.s.currents.n,"kind":q.context.kind,"allowed":q.context.allowed,"situation":st.get("异象调查",st.get("negotiation",st.get("inquiry",st.get("stage",{})))).duplicate(true)}
		g.brain_busy=ai.party_busy()
		g.tick(dt,Vector2.ZERO,false)
		for id in g.guild.IDS:
			if g.guild.offered(g,id):
				var person=g.s.folk[id]
				proof.events.append({"t":g.s.clock,"refused":id,"plan":person.jobs.duplicate(),"method":g.s.voyages.methods.get(id,"")})
				if not g.guild.pass_offer(g,id,person.invite_until): return "pass_failed"
		capture(g,proof)
		var e=g.s.currents.open
		if e.get("phase","")=="offer":
			app.show_page("current58")
			g.currents.opened=g.s.currents.n
			app.action("cur58_no")
			if g.s.currents.open.get("phase")=="offer": return "decline_failed"
		if proof.live:
			var ms=when+roundi((g.s.clock-proof.clock)*1000)-Time.get_ticks_msec()
			if ms>0: OS.delay_msec(mini(50,ms))
	proof.end=summary(g)
	proof.after=usage()
	proof.wall_ms=Time.get_ticks_msec()-when
	proof.final_clock=g.s.clock
	proof.history=g.s.currents.book.slice(-12).duplicate(true)
	if not g.save(): return "write_failed"
	var cold=g.vault.restore()
	proof.reloaded=cold.currents==g.s.currents and cold.voyages==g.s.voyages and cold.folk==g.s.folk
	return "complete"
