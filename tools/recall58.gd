extends "res://tests/play57.gd"
# Same 575 save and meter, explicit authorization for this tier only.
const Prompts=[["xia","还记得我们在溪谷一起研究过什么吗？只说亲历，不记得就直说。"],["wu","你在溪谷调查时亲眼见过哪两处痕迹？不确定就直说。"],["wu","白帆渡和鸣铃林各看见了什么？"],["wu","后者呢？"],["tao","你还缺物资吗？"]]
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
	if g.vault.seq==0 or g.vault.damaged: return "save"
	if proof.live:
		app.personal.ledger_path=OS.get_environment("MT_TEST_METER")
		if not FileAccess.file_exists(app.personal.ledger_path) or not app.personal.load_meter(): return "ledger"
		proof.before=usage()
		if proof.before.calls!=60 or proof.before.spent!=87147 or proof.before.uncertain!=0: return "budget"
		var cfg=app.personal.defaults()
		cfg.calls=66
		cfg.budget=207147
		cfg.key=OS.get_environment("MT_PROVIDER_KEY")
		OS.unset_environment("MT_PROVIDER_KEY")
		if cfg.key=="" or not app.personal.open(ai,cfg): return "not_opened"
		var stop_at=Time.get_ticks_msec()+17000
		while ai.source=="checking" and Time.get_ticks_msec()<stop_at: await process_frame
		if ai.mode!="cloud" or not app.personal.letters_only() or ai.pool.autonomous(ai): return "connection"
		proof.connection=usage()
	for pair in Prompts:
		var key=pair[0]
		var row={"actor":key,"question":pair[1],"testimony":g.wild.testimony(g,key),"ranks":g.s.wild.notes.get(key,{}).duplicate(),"together":g.party.id(g)==key}
		proof.turns.append(row)
		app.show_page("folk_"+key)
		app.action("exchange")
		await process_frame
		if app.page!="exchange": return "missing_exchange"
		app.fields[0].text=pair[1]
		var n=ai.outcomes.size()
		app.action("send_letter")
		if not proof.live:
			await process_frame
			continue
		if ai.flights().size()!=1: return "not_sent"
		var q=ai.flights().front()
		if q.actor_id!=key or q.context.get("kind")!="chat": return "wrong_lane"
		row.retrieved=q.context.get("memories",[])
		row.facts=q.context.status
		var deadline=Time.get_ticks_msec()+11000
		while ai.outcomes.size()==n and Time.get_ticks_msec()<deadline: await process_frame
		if ai.outcomes.size()!=n+1: return "no_result"
		var a=ai.outcomes.back()
		row.usage=usage()
		for field in ["actor","mode","kind","reason","detail","ms","http","provider_http"]:
			row[field]=a.get(field)
		if a.reason=="ok" and a.id==ai.last_request_id: row.reply=ai.last_say
		if app.personal.blocked(): break
		await create_timer(3.5).timeout
	proof.after=usage()
	proof.at_limit=app.personal.blocked()
	if proof.live and proof.after.calls==66:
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
	if args.size()!=2 or args[0] not in ["live","dry"] or not args[1].is_absolute_path():
		quit(2)
		return
	out=args[1].replace("\\","/")
	app=capture_script().new()
	app.name="SnowGarden"
	app.snapshot_path=out+"/save"
	root.add_child(app)
	var proof={"live":args[0]=="live","turns":[]}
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
