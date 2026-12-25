extends "res://tests/social55_test.gd"
# Each pair restores the identical slot. Only the named intervention differs.
# Fast forward uses the normal world tick, without a network clock multiplier.
func paired(g,group,plus):
	var id="xiu"
	var s=g.s
	var f=s.folk[id]
	s.reach.seed=71
	if group=="delivery":
		var t=shortage(g)
		check(g.Social.respond(g,t.id,"accept"),"player accepts")
		check(g.Social.respond(g,t.id,"give" if plus else "withdraw"),"player decision")
	elif group=="lamps":
		var peer=g.council.Intents.peer(g,id)
		check(g.council.Intents.change(g,id,"tandem","想核对两处潮灯"),"offer")
		check(g.council.Intents.change(g,peer,"agree" if plus else "reserve","同行" if plus else "独行"),"response")
	elif group=="lesson":
		# Same travellers and skills in both worlds. Only one meets within earshot.
		var tutor=s.folk.yan
		tutor.shore.clues=["双潮刻度"]
		if "tide" not in tutor.study.skills: check(g.study.learn(g,"yan","tide"),"teacher")
		var old=tutor.actor.pos
		tutor.actor.pos=f.actor.pos if plus else A.C.at("cache")
		g.sea.folk.meet(g,"yan",id)
		tutor.actor.pos=old
		check(("双潮刻度" in f.mind.heard)==plus,"learner hears evidence only at meeting")
	print("initial55 ",group," ",plus," ",JSON.stringify([f.study.skills,f.mind.heard,f.trust,f.shore.partner,g.Social.context(g,id)]))

func think(g,ai,review):
	var who="xiu"
	var s=g.s
	var f=s.folk[who]
	var deadline=Time.get_ticks_msec()+17500
	while not ai.ready_for_plan() and Time.get_ticks_msec()<deadline: await create_timer(.1).timeout
	var old=f.at
	if review:
		f.at=s.clock
		g.council.vocation.reviewing=who
		g.council.vocation.expires=s.clock+10.0
	var requested=ai.request_plan(who,g,"","field")
	if requested:
		print("request55 ",ai.pending.request_id," ",JSON.stringify(ai.pending.context))
		while ai.flights():
			ai.pool.poll(ai,g)
			await process_frame
		print("reply55 ",JSON.stringify(ai.outcomes.back())," ",JSON.stringify([s.annals.people[who].purpose,f.mind.todo,f.arc.title,f.arc.reason]))
	else: print("skip55 ineligible ",review," ",s.clock," ",f.mind.mode)
	if review:
		f.at=old
		g.council.vocation.release(who)
	return int(requested)

func run():
	var real="cloud" in OS.get_cmdline_user_args()
	var groups=["lesson","delivery"] if real else ["delivery","lamps","lesson"]
	for group in groups:
		for plus in [false,true]:
			var g=fixture()
			var s=g.s
			var ai
			var calls=0
			paired(g,group,plus)
			if real:
				ai=preload("res://ai.gd").new()
				root.add_child(ai)
				ai.start_pool()
				ai.plan_resolved.connect(func(id,kind,ok):g.council.resolved(g,id,kind,ok))
				if not ai.configure("http://127.0.0.1:18155",OS.get_environment("MT_TEST_TOKEN")): quit(2);return
				while ai.source=="checking": await process_frame
				if not ai.supports_goals or ai.model_name!="deepseek-flash": quit(2);return
				calls+=await think(g,ai,true)
				calls+=await think(g,ai,false)
			var f=s.folk.xiu
			var retried=false
			for i in (3600 if real else 12000):
				g.tick(.1,Vector2.ZERO,false)
				if real and not retried and i>15 and g.council.Intents.field(g,"xiu") and f.mind.retry_at<=s.clock:
					retried=true
					calls+=await think(g,ai,false)
				if i in [599,1799,3599,5999,8999,11999]:
					var p=s.annals.people.xiu
					print("branch55 ",group," ",plus," ",i+1," ",JSON.stringify({"role":p.role,"goal":p.purpose,"points":p.points,"judgment":p.why,"origin":p.source,"tie":g.Social.tie(g,"xiu","player"),"trust":f.trust,"proof":f.arc.proof,"last":f.arc.log.slice(-2),"xp":f.xp,"skills":f.study.skills,"heard":f.mind.heard,"history":s.annals.count,"calls":calls}))
			check(g.People.shell_total(s)==2416 and g.society.wealth(g)==2622,"both currencies conserved")
			var saved=g.save()
			var reload=W.new(g.vault.folder)
			check(saved and reload.s.annals==s.annals and reload.s.folk==s.folk,"save and resume")
			if real:
				ai.invalidate()
				ai.queue_free()
				await process_frame
	print("TWINS55 failures=",errors," real=",real)
	quit(int(errors>0))
