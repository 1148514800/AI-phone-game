extends SceneTree
# Real, authenticated replay on an isolated copy after a joint discovery.
const W=preload("res://expedition.gd")
func _initialize(): call_deferred("run")
func run():
	var path="user://recall53-"+Crypto.new().generate_random_bytes(9).hex_encode()
	DirAccess.make_dir_recursive_absolute(path)
	var file=FileAccess.open(path+"/000000000001.sav",FileAccess.WRITE)
	file.store_buffer(FileAccess.get_file_as_bytes(OS.get_cmdline_user_args()[0]))
	file.close()
	var g=W.new(path)
	var ai=preload("res://ai.gd").new()
	root.add_child(ai)
	ai.start_pool()
	if not ai.configure("http://127.0.0.1:18151",OS.get_environment("MT_TEST_TOKEN")): quit(2);return
	while ai.source=="checking": await process_frame
	if not ai.supports_agents or not ai.model_name.begins_with("MLX-"): quit(2);return
	var question="你准备去哪儿？"
	var c=g.plan_context("xiu","chat",question)
	print(ai.model_name," t=",g.s.clock," party=",g.party.id(g)," question=",question)
	print("facts ",c.status.get("与旅人最近的经历")," archive=",c.status.get("旅人已查书房")," delivered=",c.status.get("船员信已寄")," current=",c.status.get("同行目的地"))
	if not c.status.get("船员信已寄") or not ai.request_plan("xiu",g,question,"chat"): quit(3);return
	while ai.flights():
		ai.pool.poll(ai,g)
		await process_frame
	print("action=",ai.last_action," answer=",ai.last_say," failure=",ai.failure)
	var ok=ai.last_action=="talk" and g.save() and W.new(path).s.folk==g.s.folk and g.party.id(g)=="xiu"
	print("reply and reload=",ok)
	ai.queue_free()
	await process_frame
	quit(int(not ok))
