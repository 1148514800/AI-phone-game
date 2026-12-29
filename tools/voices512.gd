extends "res://tests/play57.gd"
# Desktop direct or local comparison. Only test copies of the same historic save.
const QUESTION="有人说给失散幼兽喂粮会引来守夹兽，拆夹又可能受伤。你会怎么选？为什么？"
const SHORT=["shi","wu","xia","tao"]
var limit=0
var initial=0
func usage():
	var row={}
	for k in ["calls","prompt","completion","spent","uncertain"]:
		row[k]=app.personal.usage.get(k,0)
	return row
func exercise(proof):
	var ai=app.ai
	var g=app.g
	proof.save=g.vault.seq
	proof.clock=g.s.clock
	if g.vault.damaged: return "save"
	if proof.after_story:
		if g.vault.seq<=3289 or not g.s.voyages.reports: return "wrong_followup"
		proof.independent=g.s.voyages.reports.duplicate(true)
		proof.together=g.s.voyages.links.duplicate(true)
	elif g.vault.seq!=3289: return "save"
	app.set_process(false)
	if proof.live:
		app.personal.ledger_path=OS.get_environment("MT_TEST_METER")
		if not FileAccess.file_exists(app.personal.ledger_path) or not app.personal.load_meter(): return "ledger"
		proof.before=usage()
		if proof.before.calls!=initial or initial<162 or limit>212 or limit<=initial or proof.before.spent>=352412 or app.personal.usage.inflight or app.personal.usage.locked!=proof.recovery: return "budget"
		var cfg=app.personal.defaults()
		cfg.calls=limit
		cfg.budget=352412
		cfg.key=OS.get_environment("MT_PROVIDER_KEY")
		OS.unset_environment("MT_PROVIDER_KEY")
		if cfg.key=="": return "no_key"
		var stop_at=Time.get_ticks_msec()+17000
		if proof.recovery:
			# Explicit operator choice after an interruption. TLS only, then a NEW question.
			if not app.personal.recover(ai,cfg): return "no_recovery"
			while app.personal.recovering and Time.get_ticks_msec()<stop_at:
				await process_frame
				app.personal.poll_recovery(ai,Time.get_ticks_msec())
			proof.manual=app.personal.manual_first and usage()==proof.before
			if not proof.manual: return "manual_unavailable"
		else:
			if not app.personal.open(ai,cfg): return "not_opened"
			while ai.source=="checking" and Time.get_ticks_msec()<stop_at: await process_frame
		if ai.mode!="cloud": return "connection"
		proof.connection=usage()
	# Dialogue-only comparison: freeze simulation and use the normal HTTP poller.
	app.set_process(false)
	var prompts=[]
	for actor in SHORT+(["mi","xiu","lian","yan","wan"] if proof.full else []): prompts.append([actor,QUESTION])
	if proof.full:
		prompts.append_array([["shi","你和乌澈一起做过什么？"],["wu","上次和石遥一起合勘在哪里？"],["xia","我们在溪谷一起研究过什么？"],["tao","你还缺物资吗？分清驿站和自己。"]])
	if proof.get("fork",false):
		prompts=[]
		for actor in SHORT:
			prompts.append([actor,"我想抢在别人前面，放弃核对线索，直接走近道。你怎么看？你会怎么做？"])
		prompts.append(["wu","上次你和石遥在哪合勘？他教了你什么？"])
	if proof.after_story:
		prompts=[["tao","在岔烟窑你做了什么？我和你一起去的吗？"],["shi","你在灰尾窝怎么处置的？我当时在吗？"],["mi","灰尾窝当时发生了什么？你有什么亲历？"],["wu","风旗台你们当时怎么处理的？我参加了吗？"],["tao","我更愿意把窑留来暖路。你同意吗？说说你的理由，不必为我改计划。"]]
	for pair in prompts:
		var key=pair[0]
		var row={"actor":key,"question":pair[1],"testimony":g.wild.testimony(g,key),"ranks":g.s.wild.notes.get(key,{}).duplicate(),"together":g.party.id(g)==key}
		proof.turns.append(row)
		app.show_page("folk_"+key)
		app.action("exchange")
		await process_frame
		if app.page!="exchange": return "missing_exchange"
		app.fields[0].text=pair[1]
		var n=ai.outcomes.size()
		row.before=g.s.folk[key].dialog_version
		app.action("send_letter")
		if not proof.live:
			await process_frame
			if g.s.folk[key].dialog_version>row.before: row.local=g.s.folk[key].dialog.back()
			continue
		if ai.flights().size()!=1: return "not_sent"
		var q=ai.flights().front()
		if q.actor_id!=key or q.context.get("kind")!="chat": return "wrong_lane"
		row.retrieved=q.context.get("memories",[])
		row.facts=q.context.status.get("同行现场",{})
		row.choices=q.context.allowed
		var deadline=Time.get_ticks_msec()+11000
		while ai.outcomes.size()==n and Time.get_ticks_msec()<deadline:
			await process_frame
			ai.pool.poll(ai,g)
		if ai.outcomes.size()!=n+1: return "no_result"
		var a=ai.outcomes.back()
		row.usage=usage()
		if proof.recovery: row.resumed=not app.personal.manual_first and not app.personal.usage.locked
		for field in ["actor","mode","kind","reason","detail","ms","http","provider_http"]:
			row[field]=a.get(field)
		if a.reason=="ok" and a.id==ai.last_request_id: row.reply=ai.last_say
		if g.s.folk[key].dialog_version>row.before: row.visible=g.s.folk[key].dialog.back()
		if app.personal.blocked(): break
		await create_timer(3.5).timeout
	proof.after=usage()
	proof.at_limit=app.personal.blocked()
	if proof.live and proof.after.calls==limit:
		var before=ai.flights().size()
		app.show_page("folk_xia")
		app.action("exchange")
		app.fields[0].text="你打算去哪里？"
		app.action("send_letter")
		await create_timer(1.1).timeout
		proof.offline_after_limit=app.personal.blocked() and before==0 and ai.flights().is_empty() and usage()==proof.after
	return "complete"
func run():
	var args=OS.get_cmdline_user_args()
	if args.size()!=5 or args[0] not in ["live","dry"] or not args[1].is_absolute_path():
		quit(2)
		return
	initial=int(args[2])
	limit=int(args[3])
	out=args[1].replace("\\","/")
	app=capture_script().new()
	app.name="SnowGarden"
	app.snapshot_path=out+"/save"
	root.add_child(app)
	var proof={"after_story":args[4]=="after","full":args[4] in ["full","recover"],"recovery":args[4]=="recover","fork":args[4]=="fork","live":args[0]=="live","turns":[]}
	proof.status=await exercise(proof)
	var s=JSON.stringify(proof,"  ")
	if "sk-" not in s.to_lower() and not app.personal.contains_key(s):
		var fp=FileAccess.open(out+"/recall.json",FileAccess.WRITE)
		fp.store_string(s)
		fp.close()
	print("Memory check ",proof.status)
	app.ai.invalidate()
	app.music.stop()
	app.breeze.stop()
	root.remove_child(app)
	app.free()
	await create_timer(.4).timeout
	quit(int(proof.status!="complete"))
