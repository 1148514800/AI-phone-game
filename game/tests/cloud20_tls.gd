extends SceneTree
# The ephemeral trust anchor exists only inside this test process.
# Keep hostname verification on. Never permit insecure mode in the client.
class LoopbackAI extends "res://ai.gd":
	var test_certificate=X509Certificate.new()

	func make_http(timeout):
		var h=super.make_http(timeout)
		h.set_tls_options(TLSOptions.client(test_certificate))
		return h

func _initialize():
	call_deferred("run")

func run():
	var ai=LoopbackAI.new()
	root.add_child(ai)
	var args=OS.get_cmdline_user_args()
	if args.size()!=2 or ai.test_certificate.load(args[1])!=OK:
		quit(1)
		return
	if not ai.configure("https://127.0.0.1:"+args[0],"mountain-local"):
		quit(1)
		return
	var until=Time.get_ticks_msec()+6000
	while ai.source=="checking" and Time.get_ticks_msec()<until:
		await process_frame
	var g=preload("res://expedition.gd").new("user://test-tls-"+Crypto.new().generate_random_bytes(8).hex_encode())
	g.s.clock=g.s.folk.shi.at
	if ai.source!="mock" or not ai.supports_plans or not ai.request_plan("shi",g):
		print("FAIL verified TLS handshake ",ai.status_text())
		quit(1)
		return
	until=Time.get_ticks_msec()+6000
	while ai.candidate==null and Time.get_ticks_msec()<until:
		await process_frame
	ai.poll(g)
	var ok=ai.source=="mock" and ai.last_actor=="shi" and ai.last_receipt.is_empty() and g.s.folk.shi.origin=="模拟" and not g.s.folk.shi.jobs.is_empty()
	print("PASS " if ok else "FAIL ","Godot HTTPS handshake and plan ",ai.status_text())
	ai.invalidate()
	quit(int(not ok))
