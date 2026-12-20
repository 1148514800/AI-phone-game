extends SceneTree
# Transport-only test of the cloud timeout policy with loopback HTTP 204.
# No model, receipt or proposed action. Discard the empty response.
func _initialize():
	Engine.max_fps=60
	call_deferred("run")

func run():
	var ai=preload("res://ai.gd").new()
	root.add_child(ai)
	var g=preload("res://expedition.gd").new("user://latency-"+Crypto.new().generate_random_bytes(10).hex_encode())
	ai.url="http://127.0.0.1:"+OS.get_cmdline_user_args()[0]
	ai.mode="cloud"
	ai.supports_plans=true
	ai.supports_dialog=true
	var ok=true
	for expected in [204,0]:
		var t=Time.get_ticks_msec()
		var before=g.s.clock
		var frames=0
		if not ai.request_plan("shi",g,"打算走哪边？","chat"):
			ok=false
			break
		var ttl=ai.pending.ttl
		while not ai.pending.is_empty() and Time.get_ticks_msec()-t<12500:
			await process_frame
			frames+=1
			g.tick(1.0/60,Vector2.ZERO,false)
			ai.poll(g)
		var ms=Time.get_ticks_msec()-t
		print("HTTP ",ai.code," elapsed_ms=",ms," ttl=",ttl," active_frames=",frames," accepted=",not ai.last_request_id.is_empty())
		ok=ok and ttl==10 and ai.code==expected and g.s.clock>before+2 and ai.last_request_id.is_empty() and ai.pending.is_empty() and ai.last_receipt.is_empty()
		if expected==0: ok=ok and ms>=9100 and ms<11000 and ai.source=="fallback" and ai.mode=="cloud"
	ai.queue_free()
	await process_frame
	print("PASS delayed transport and timeout" if ok else "FAIL delayed transport")
	quit(0 if ok else 1)
