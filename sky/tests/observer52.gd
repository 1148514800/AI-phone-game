extends SceneTree
# No plan injection, commands, or changes to rate limits. Observe normal background dispatch.
func _initialize(): call_deferred("run")
func run():
	var app=preload("res://main.gd").new()
	app.slot="user://watch52-"+Crypto.new().generate_random_bytes(8).hex_encode()
	root.add_child(app)
	await process_frame
	var ai=app.ai
	var g=app.g
	if not app.link.begin(ai,"http://127.0.0.1:18151",OS.get_environment("MT_TEST_TOKEN"),false): quit(2);return
	while ai.source=="checking": await process_frame
	if ai.mode!="cloud" or not ai.model_name.contains("MLX"): quit(2);return
	print("MODEL ",ai.model_name)
	var accepted=[]
	g.council.applied.connect(func(id,kind,choice,source,line):
		if source=="云端": accepted.append([int(app.g.s.clock),id,kind,choice]))
	app.do_action("back")
	while g.s.clock<125.0 or ai.flights():
		await process_frame
		if g.s.clock>140.0: quit(2);return
	app.proof()
	print("ACCEPTED ",accepted)
	print("RECEIPTS ",ai.outcomes)
	var ok=g.save() and app.session.World.new(app.slot).s.folk==g.s.folk and g.society.wealth(g)==2622 and g.People.shell_total(g.s)==2416
	print("LEDGERS AND RESTORE ",ok)
	app.queue_free()
	await process_frame
	await process_frame
	quit(int(not ok or not accepted))
