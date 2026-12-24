extends "res://tests/eval54.gd"
# A deterministic external debit is the only fault. No route or reward is scripted.
func run():
	var args=OS.get_cmdline_user_args()
	seed_bytes=FileAccess.get_file_as_bytes(args[0])
	var g=fixture(7)
	var f=g.s.folk.wan
	var s=g.s
	var ai=preload("res://ai.gd").new()
	root.add_child(ai)
	ai.start_pool()
	ai.plan_resolved.connect(func(id,kind,ok):g.council.resolved(g,id,kind,ok))
	if not ai.configure("http://127.0.0.1:18154",OS.get_environment("MT_TEST_TOKEN")): quit(2);return
	while ai.source=="checking": await process_frame
	if not ai.supports_goals or ai.model_name!="deepseek-flash": quit(2);return
	var debit=0
	var initial=g.People.shell_total(s)
	for attempt in 3:
		var deadline=Time.get_ticks_msec()+17000
		while not ai.ready_for_plan() and Time.get_ticks_msec()<deadline: await create_timer(.1).timeout
		if not ai.request_plan("wan",g,"","field"): print("no request");break
		print("context ",JSON.stringify(ai.pending.context))
		while ai.flights():
			ai.pool.poll(ai,g)
			await process_frame
		var result=ai.outcomes.back()
		var receipt=ai.last_receipt if ai.last_receipt.get("request_id")==result.id else {}
		print("result ",result," ",receipt," ",f.mind.todo," ",f.arc.reason)
		if result.reason=="model_format" and f.mind.cloud_errors==1 and f.arc.state in ["","review"]: continue
		if f.mind.mode!="shore": break
		for i in 1050:
			if not debit and f.mind.todo.front()=="feed" and f.shells>0:
				debit=f.shells
				f.shells-=debit
				s.sea.shell_bank+=debit
				g.guild.remember(g,"wan","lost","码头追缴旧欠，手中%d贝已全数划走"%debit)
				print("fault t=",s.clock," debit=",debit," conserved=",initial==g.People.shell_total(s))
			g.tick(.1,Vector2.ZERO,false)
			if f.mind.mode=="": break
		print("after t=",s.clock," history=",f.mind.past," stage=",JSON.stringify(f.arc))
		if f.arc.state!="review": break
		while s.clock<f.mind.blocked: g.tick(.1,Vector2.ZERO,false)
	var restored=g.save() and W.new(g.vault.folder).s.folk==s.folk
	var balanced=initial==g.People.shell_total(s) and g.society.wealth(g)==2622
	var ok=balanced and restored and f.mind.failed>0 and debit>0 and f.arc.state=="won" and f.arc.metric=="relief" and f.arc.tries>1
	print("restored=",restored," balanced=",balanced," original goal after shock=",ok)
	ai.queue_free()
	await process_frame
	quit(int(not ok))
