extends "res://tests/agent53.gd"
# Synthetic proposal injection. This is a rules/protocol test, not a provider run.
func start_case():
	var g=W.new("user://research575-"+Crypto.new().generate_random_bytes(9).hex_encode())
	var s=g.s
	s.clock=125.0
	s.folk.shi.at=0.0
	s.folk.shi.rations=2
	if s.has("first"): s.first.active=false
	return g

func invited():
	var g=start_case()
	var f=g.s.folk.shi
	f.rations=0
	check(g.accept_plan("shi","invite_seek_rill","想去查鱼骨刻痕，一起吗？","模拟","field"),"independent investigation invitation")
	check(f.jobs==["meet","supplies","cook","seek_rill","trace_rill","sleep"],"meeting before provisions, supplies and research")
	for i in 80:
		g.tick(.1,Vector2.ZERO,false)
		if g.guild.offered(g,"shi"): break
	check(g.guild.offered(g,"shi") and g.guild.join(g,"shi",f.invite_until),"accept only at physical meeting")
	if g.s.market.team!="shi": return
	var ate=false
	var started=false
	var s=g.s
	for i in 2250:
		var actor=g.guild.actor(s,"shi")
		var direction=Vector2.ZERO
		if s.p.pos.distance_to(actor.pos)>1.2:
			direction=g.map.step_to(s.p.pos,actor.pos)
		g.tick(.1,direction,true)
		ate=ate or f.rations>=2
		started=started or f.jobs.has("trace_rill")
		if not f.jobs or f.lost: break
	print("invitation travel ",f.jobs," ",f.rations," ",f.rounds," ",s.p.pos," ",g.guild.actor(s,"shi").pos)
	check(ate and started and f.trips==1 and f.rounds.has("joint_rill") and g.wild.inquiry.rank(g,"shi","rill")==2,"follow investigator, observe second mark, escort back")
	check(g.save() and W.new(g.vault.folder).s.folk.shi.trips==1,"one return after reload")

func guide():
	var g=start_case()
	var s=g.s
	s.clock=181.0
	s.p.pos=s.x.pos
	check(g.meet(true,35),"joined fixture")
	s.x.pos=Vector2(46,120)
	s.p.pos=s.x.pos
	g.wild.inquiry.online=true
	g.wild.tick(g)
	check(not g.wild.offer and g.plan_context("xia","field").get("options",{}).has("stay_course"),"current party may continue instead")
	check(g.accept_plan("xia","invite_seek_rill","去鱼骨刻痕看看吗？","模拟","field"),"invitation from current companion")
	check(g.wild.offer.get("id","")=="xia" and not s.wild.pin and s.folk.xia.jobs.is_empty(),"no forced route")
	check(not g.accept_plan("xia","invite_seek_rill","再提议。","模拟","field"),"no duplicate")
	g=start_case()
	s=g.s
	s.clock=181.0
	s.p.pos=s.x.pos
	g.meet(true,35)
	s.x.pos=Vector2(46,120)
	s.p.pos=s.x.pos
	check(g.accept_plan("xia","stay_course","眼下先赶路。","模拟","field") and not g.wild.offer and g.wild.inquiry.priority(g,"xia")==0,"respect decision to stay the course")

func stale():
	var g=start_case()
	var f=g.s.folk.shi
	var ctx=g.plan_context("shi","field")
	ctx.merge({"kind":"field","trigger":"journey","protocol":2,"allowed":ctx.options.keys()+["decline"]})
	var ai=preload("res://ai.gd").new()
	ai.mode="mock"
	ai.deadline=Time.get_ticks_msec()+5000
	ai.pending={"actor_id":"shi","context":ctx,"world_id":g.s.world,"save_epoch":ai.epoch,"request_id":"synthetic","plan_id":"fixture","version":f.revision,"ttl":6}
	var reply=ai.pending.duplicate(true)
	reply.erase("context")
	reply.merge({"source":"mock","say":"想去查鱼骨刻痕。","action":"seek_rill"})
	check(ai.invalid_reason(g,reply)=="","eligible reply through mock envelope")
	reply.say="我已发现鱼骨刻痕。"
	check(ai.invalid_reason(g,reply)=="fact_conflict","reject unobserved success")
	reply.say="想去查哑铃树。"
	check(ai.invalid_reason(g,reply)=="fact_conflict","reject inconsistent destination")
	reply.say="想去查鱼骨刻痕。"
	f.rations=0
	check(ai.invalid_reason(g,reply)=="facts_changed","request becomes stale when supplies change")
	f.rations=2
	g.guild.actor(g.s,"shi").pos=g.wild.pos.rill[0]
	g.wild.tick(g)
	check(ai.invalid_reason(g,reply)!="" and not f.jobs,"new discovery invalidates outgoing speculation")
	ai.free()

func failed_trip():
	var g=start_case()
	var f=g.s.folk.shi
	check(g.accept_plan("shi","seek_rill","想核对刻痕。","模拟","field"),"route available")
	g.guild.fail(g,"shi","道路中断")
	for i in 450:
		g.tick(.1,Vector2.ZERO,false)
		if f.jobs.is_empty(): break
	g.s.clock+=21.0
	f.at=g.s.clock
	var opts=g.wild.inquiry.context(g,"shi").get("options",{})
	check(f.trips==0 and "seek_rill" not in opts and "seek_chime" in opts,"no profit from a failed trip, choose another lead")

func diversions():
	for spec in [["mi","chime"],["xiu","foam"]]:
		var g=start_case()
		var id=spec[0]
		var k=spec[1]
		var f=g.s.folk[id]
		f.rations=2
		f.at=g.s.clock
		var ctx=g.plan_context(id,"field")
		print("region ",id," ",ctx.get("options",{}).keys()," ",f.get("shore",{}).get("aim",""))
		check(g.accept_plan(id,"seek_"+k,"去核对印记。","模拟","field"),"alternate investigation "+k)
		if not f.jobs: continue
		for i in 2700:
			g.tick(.10,Vector2.ZERO,false)
			if f.lost or not f.jobs: break
		print("region ",id," ",f.jobs," ",f.trips," ",f.last," ",g.s.wild.notes.get(id,{}))
		check(g.wild.inquiry.rank(g,id,k)==2 and not f.jobs and f.trips==1 and g.save(),"complete and persist "+k)

func refusal():
	var g=start_case()
	var s=g.s
	var f=s.folk.shi
	check(g.accept_plan("shi","invite_seek_rill","一起去查鱼骨刻痕吗？","模拟","field"),"invitation for refusal test")
	for i in 80:
		g.tick(.1,Vector2.ZERO,false)
		if g.guild.offered(g,"shi"): break
	check(g.guild.pass_offer(g,"shi",f.invite_until) and g.s.market.team=="" and f.jobs.front()=="seek_rill","decline leaves investigator free to continue")
	check(W.new(g.vault.folder).s.folk.shi.rounds.get("passed575_rill",-1)==0,"remember declined lead across reload")
	var bad=s.duplicate(true)
	bad.folk.shi.jobs=["report","sleep"]
	check(not g.vault.write(bad),"cannot turn investigation into paid contract")

func run():
	refusal()
	diversions()
	stale()
	guide()
	failed_trip()
	invited()
	var g=start_case()
	var id="shi"
	var b=g.guild
	var f=g.s.folk[id]
	print("priority=",g.council.priority(g,id)," options=",g.plan_context(id,"field").options.keys())
	check(g.council.priority(g,id)==5.5,"can investigate without hero")
	g.wild.inquiry.sent(g,id)
	check(g.wild.inquiry.priority(g,id)==0,"no duplicate after send")
	check(g.accept_plan(id,"seek_rill","我想查清逆流的鱼群。","模拟","field"),"adopt offered route")
	print(f.jobs)
	if f.jobs:
		var bad=g.s.duplicate(true)
		bad.folk.shi.jobs[1]="trace_chime"
		check(not g.vault.write(bad),"reject cross-site job")
		var past=""
		var reload_count=0
		for i in 1850:
			g.tick(.1,Vector2.ZERO,false)
			if str(f.jobs)==past: continue
			past=str(f.jobs)
			print("road ",g.s.clock," ",b.actor(g.s,id).pos," ",past," ",f.last)
			if f.lost or not f.jobs: break
			if f.jobs[0]=="trace_rill":
				check(g.save(),"checkpoint first mark")
				g=W.new(g.vault.folder)
				b=g.guild
				f=g.s.folk[id]
				reload_count+=1
		check(g.wild.inquiry.rank(g,id,"rill")==2 and reload_count==1 and f.trips==1,"two physical contacts and rest")
		check(g.s.wild.trails.rill.step==0,"player's puzzle still available")
	print("INQUIRY575 failures=",errors)
	quit(int(errors>0))
