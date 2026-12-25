extends SceneTree
# Explicit local handshake, no inference. Use a private pairing file. Do not print it.
func _initialize(): call_deferred("run")
func run():
	var args=OS.get_cmdline_user_args()
	var link=preload("res://link_session.gd").new()
	var ai=preload("res://ai.gd").new()
	root.add_child(ai)
	ai.start_pool()
	var code=link.parts(FileAccess.get_file_as_string(args[0]))
	if code.size()!=3 or code[0]!=link.USB:
		quit(2)
		return
	var ca=link.usb_anchor(code[2])
	var ok=ca!=null and not link.begin(ai,"https://example.invalid",code[1],true,ca)
	if ok: ok=link.begin(ai,code[0],code[1],true,ca)
	while ai.source=="checking": await process_frame
	link.tick(ai,Time.get_ticks_msec())
	ai.pool.prepare(ai)
	print("USB56 ",ai.source," ",ai.mode," ",ai.model_name," ",link.info)
	ok=ok and ai.mode in ["cloud","mock"] and not link.writing and not link.saved and ai.pool.second.session_ca==ca
	link.drop_link(ai,false)
	ok=ok and ai.session_ca==null and ai.pool.second.session_ca==null and link.anchor==null
	print("USB56 success=",ok)
	quit(int(not ok))
