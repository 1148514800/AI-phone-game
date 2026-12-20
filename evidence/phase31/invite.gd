extends "res://tests/trial31.gd"
# A single player enquiry, not an autonomous departure. The character can
# decline, talk, go alone, or invite. No edits to the offered options.
func run():
	started=Time.get_ticks_msec()
	trial=start_scene()
	var ai=trial.ai
	var g=trial.g
	group="one_question"
	live="live" in OS.get_cmdline_user_args()
	limit=1
	trial.show_page("network")
	trial.fields[1].text=OS.get_environment("MT_TEST_URL")+" "+OS.get_environment("MT_TEST_TOKEN")
	trial.action("connect")
	while ai.source=="checking" and Time.get_ticks_msec()-started<6200: await process_frame
	if ai.mode!="cloud" or not ai.supports_dialog:
		quit(2)
		return
	ai.plan_resolved.connect(resolved)
	trial.action("begin")
	ai.next_auto=Time.get_ticks_msec()+300000
	ai.pool.second.next_auto=ai.next_auto
	emit_row("start",{"seed":g.s.reach.seed,"mode":ai.mode,"enemies":g.s.monsters.size()})
	await interview("shi","我想和你一起找本法书。愿意的话来邀我同行吧，去哪里由你选。")
	ai.configure("","")
	trial.show_page("")
	var f=g.s.folk.shi
	var target=f.mission
	var joined=false
	var joint=false
	var saw=false
	for i in 25*235:
		var a=g.guild.actor(g.s,"shi")
		var dir=Vector2.ZERO
		if not saw and g.guild.offered(g,"shi") and g.radio.card.get("invite",false) and g.radio.card.id=="shi":
			saw=true
			emit_row("invitation",{"actor":"shi","mission":target,"card":g.radio.card.duplicate()})
			trial.action("road_reply")
			trial.action("accept_meet")
			joined=g.s.market.team=="shi"
			emit_row("join",{"actor":"shi","joined":joined,"plan":f.jobs.duplicate()})
		if joined and g.s.market.team=="shi":
			if not g.in_reach(a.pos,1.3): dir=g.map.step_to(g.s.p.pos,a.pos)
			if g.s.p.hp<55 and g.s.food>0: g.eat()
			if a.hp<=0 and g.in_reach(a.pos,2.4): g.interact("folk_shi")
			if g.enemy(g.s.p.pos,5)!=null and g.s.energy>=40: g.spell("fire")
		g.tick(.04,dir,true)
		if i%5==0: measure()
		if not joint and g.s.study.reads:
			joint=true
			emit_row("study",{"actor":"shi","player":[g.s.p.pos.x,g.s.p.pos.y],"teacher":[a.pos.x,a.pos.y],"player_spells":g.s.skills,"player_notes":g.s.study.notes,"actor_spells":f.study.skills,"actor_notes":f.study.notes,"read":g.s.study.reads})
		if joined and g.s.market.team=="" or (not joined and g.s.clock>26 and not f.jobs.has("meet")): break
	var saved=g.save()
	var restored=g.vault.restore()
	saved=saved and restored.study==g.s.study and restored.folk.shi==f and restored.skills==g.s.skills
	emit_row("end",{"saved":saved,"mission":target,"joined":joined,"joint":joint,"team":g.s.market.team,"returned":f.mem.any(func(x):return x.key=="team"),"trips":f.trips})
	var ok=requests.size()==1 and outcomes.size()==1 and saved and not invalid
	print("PASS trace integrity" if ok else "INCOMPLETE trace")
	trial.queue_free()
	await process_frame
	quit(int(not ok))
