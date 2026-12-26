extends SceneTree
# Run in a desktop pack made from an unmodified APK assets/ tree. The supplied
# save is copied to a throwaway folder. The world is quiet during each call,
# in contrast to the independent real-time recording in capture572.gd.
const Expedition=preload("res://expedition.gd")
var failed=false
var channel=""
var dir=""
func _initialize(): call_deferred("run")
func emit_row(data):
	print("PAIR572 ",JSON.stringify(data))
func run():
	var args=OS.get_cmdline_user_args()
	channel=args[0]
	dir=args[1]
	var path=dir+"/"+channel
	DirAccess.make_dir_recursive_absolute(path)
	var dest=FileAccess.open(path+"/000000000001.sav",FileAccess.WRITE)
	dest.store_buffer(FileAccess.get_file_as_bytes(args[2]))
	dest.close()
	var g=Expedition.new(path)
	var ai=preload("res://ai.gd").new()
	root.add_child(ai)
	ai.start_pool()
	var p=preload("res://direct_client.gd").new()
	if channel=="direct":
		p.ledger_path=dir+"/ledger"
		var c=p.defaults()
		c.key=OS.get_environment("MT_PROVIDER_KEY")
		OS.unset_environment("MT_PROVIDER_KEY")
		c.calls=6
		c.base+="/v1"
		p.open(ai,c)
	else:
		var ca=X509Certificate.new()
		ca.load(args[3])
		ai.configure(ai.USB_ENDPOINT,OS.get_environment("MT_TEST_TOKEN"),ca)
		OS.unset_environment("MT_TEST_TOKEN")
	var start=Time.get_ticks_msec()
	while ai.source=="checking" and Time.get_ticks_msec()-start<16000: await process_frame
	emit_row({"channel":channel,"mode":ai.mode,"model":ai.model_name,"roster":ai.roster.size(),"state":ai.status_text(),"usage":p.usage})
	if ai.mode!="cloud" or not ai.supports_goals or ai.model_name!="deepseek-flash":
		quit(2)
		return
	if args[4]=="auto":
		await autonomous(g,ai,p)
	var questions=[] if args[4]=="auto" else [["xia","你在查什么？"],["xia","你记得我刚刚问了什么吗？"],["shi","你接下来准备去哪儿？"],["xiu",""],["lian",""]]
	for row in questions:
		var id=row[0]
		var kind="chat" if row[1] else "plan"
		var before=g.s.folk[id].duplicate(true)
		if not ai.request_plan(id,g,row[1],kind):
			emit_row({"channel":channel,"skipped":id})
			continue
		var inputs=ai.pending.context
		var fingerprint=JSON.stringify(inputs).sha256_text()
		var reply_memory=inputs.get("status",{}).get("conversation",[]).size()
		var rid=ai.pending.request_id
		while not ai.pending.is_empty():
			await process_frame
			ai.pool.poll(ai,g)
		var outcome=ai.outcomes.back().duplicate()
		outcome.context_sha256=fingerprint
		outcome.prior_turns=reply_memory
		outcome.memory=g.s.folk[id].mem.size()
		outcome.mutated=g.s.folk[id]!=before
		if ai.last_request_id==rid:
			outcome.action=ai.last_action
			outcome.say=ai.last_say
			outcome.receipt=ai.last_receipt
		emit_row(outcome)
		if ai.blocked(): break
	for i in 360:
		g.tick(.1,Vector2.ZERO,false)
	var ok=g.save()
	var again=Expedition.new(path)
	var identical=again.s.folk==g.s.folk and again.s.annals==g.s.annals
	emit_row({"channel":channel,"save":ok,"restored_people_and_annals":identical,"usage":p.usage,"accepted":ai.outcomes.filter(func(v):return v.reason=="ok").size()})
	ai.free()
	quit(int(not ok or not identical))

func autonomous(g,ai,p):
	# Let the normal council pick each actor; never specify their action.
	for trial in 2:
		var started=Time.get_ticks_msec()
		while ai.flights().is_empty() and Time.get_ticks_msec()-started<18000:
			if g.council.dispatch(g,ai): break
			g.tick(.1,Vector2.ZERO,false)
			await create_timer(.1).timeout
		if ai.flights().is_empty(): break
		var q=ai.flights()[0]
		var id=q.actor_id
		var before=g.s.folk[id].duplicate(true)
		var initial=g.guild.actor(g.s,id).pos
		while ai.flights():
			await process_frame
			ai.pool.poll(ai,g)
		var d=ai.outcomes.back().duplicate()
		d.context_sha256=JSON.stringify(q.context).sha256_text()
		d.mutated=before!=g.s.folk[id]
		if ai.last_request_id==q.request_id:
			d.receipt=ai.last_receipt
			d.action=ai.last_action
			d.say=ai.last_say
		d.steps=g.s.folk[id].mind.todo.duplicate()
		for j in 240: g.tick(.1,Vector2.ZERO,false)
		d.distance=snapped(initial.distance_to(g.guild.actor(g.s,id).pos),.01)
		d.remaining=g.s.folk[id].mind.todo.duplicate()
		d.usage=p.usage
		emit_row(d)
		if ai.blocked(): break
