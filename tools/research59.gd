extends SceneTree
# Accelerated historical save. Only pause the test clock during inference.
func _initialize(): call_deferred("run")
func run():
	Engine.max_fps=60
	var out=OS.get_cmdline_user_args()[0]
	var dir=out+"/slot"
	DirAccess.make_dir_recursive_absolute(dir)
	var src=ProjectSettings.globalize_path("res://../evidence/phase575/session/snapshot/000000002804.sav")
	if DirAccess.copy_absolute(src,dir+"/000000002804.sav")!=OK: quit(2); return
	var g=preload("res://expedition.gd").new(dir)
	var ai=preload("res://ai.gd").new()
	root.add_child(ai)
	ai.start_pool()
	var client=preload("res://direct_client.gd").new()
	client.ledger_path=OS.get_environment("MT_TEST_METER")
	var cfg=client.defaults()
	cfg.calls=122
	cfg.budget=174218
	cfg.key=OS.get_environment("MT_PROVIDER_KEY")
	OS.unset_environment("MT_PROVIDER_KEY")
	if not client.load_meter() or client.usage.calls<112 or client.usage.spent<144218 or not client.open(ai,cfg): quit(2); return
	while client.testing: await process_frame
	print("CONNECTION ",ai.mode," ",client.usage)
	if ai.mode!="cloud": quit(3); return
	var seen=[]
	var n=0
	for i in 36000:
		g.tick(.1,Vector2.ZERO,false)
		if g.vault.failed: print("FAIL save"); break
		var c=g.s.currents
		if c.book and c.book.back().n>n:
			n=c.book.back().n
			print("CASE ",JSON.stringify([c.book.back(),c.lab]))
			if client.usage.calls>=122: break
		var e=c.open
		if not e or client.blocked() or e.phase not in ["scout","reply","review"]: continue
		var stamp=g.currents.stamp(g)
		if stamp in seen: continue
		seen.append(stamp)
		var id=g.currents.waiting(e)
		var ctx=g.plan_context(id,"field")
		if not ctx or not ctx.status.has("异象调查"): continue
		if not ai.request_plan(id,g,"","field"): continue
		print("REQUEST ",JSON.stringify([c.n,id,ctx.status["异象调查"],ctx.options]))
		while ai.flights():
			await process_frame
			ai.pool.poll(ai,g)
		print("RESULT ",JSON.stringify([ai.outcomes.back(),e.way,e.phase,client.usage]))
		if client.pause_reason!="": break
		await create_timer(.6).timeout
	print("DONE ",client.usage)
	ai.invalidate()
	ai.free()
	quit()
