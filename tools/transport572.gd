extends SceneTree
# Invoked by transport572.py in a disposable project with a loopback-only origin.
const Advisor = preload("res://ai.gd")
const Client = preload("res://direct_client.gd")

class LocalAdvisor extends "res://ai.gd":
	func make_http(seconds):
		var request = super.make_http(seconds)
		var ca = X509Certificate.new()
		if ca.load_from_string(FileAccess.get_file_as_string("res://test-ca.pem")) == OK:
			request.set_tls_options(TLSOptions.client(ca, "localhost"))
		return request

class World extends RefCounted:
	var s = {"world": "test", "joined": true, "x": {"hp": 5}, "plan": 1, "events": []}
	var orders = []
	func allowed():
		return ["hold"]
	func order(action):
		orders.append(action)
		return true

var origin = ""
var ai
var client
var world
var errors = 0

func _initialize():
	call_deferred("run")

func check(passed, label):
	print("T572 ", "PASS " if passed else "FAIL ", label)
	if not passed:
		errors += 1

func wait_for(condition, ms=12000):
	var deadline = Time.get_ticks_msec() + ms
	while not condition.call() and Time.get_ticks_msec() < deadline:
		await process_frame
	return condition.call()

func prepare(scenario, calls=25, budget=250000):
	if is_instance_valid(ai):
		ai.invalidate()
		ai.queue_free()
	ai = Advisor.new() if scenario == "untrusted" else LocalAdvisor.new()
	root.add_child(ai)
	ai.start_pool()
	world = World.new()
	client = Client.new()
	client.ledger_path = ProjectSettings.globalize_path("res://" + scenario + ".ledger")
	var cfg = Client.defaults()
	cfg.base = origin + "/" + scenario
	if scenario == "success":
		cfg.base += "/chat/completions"
	cfg.key = "synthetic-transport-572-only"
	cfg.model = "synthetic-chat"
	cfg.calls = calls
	cfg.budget = budget
	var started = client.open(ai, cfg)
	if started:
		await wait_for(func(): return not client.testing)
	return started and not client.testing and ai.mode == "cloud" and ai.direct == client

func send(lane, actor="xia", message="fixture"):
	return lane.dispatch(world, actor, "1", 0, {
		"trigger": "chat", "message": message, "allowed": ["hold"], "protocol": 2})

func receive():
	if not await wait_for(func(): return ai.candidate != null):
		return "missing"
	return ai.poll(world)

func run():
	var args = OS.get_cmdline_user_args()
	if args.size() != 1 or not args[0].is_valid_int() or not FileAccess.file_exists("res://test-ca.pem"):
		quit(2)
		return
	origin = "https://127.0.0.1:" + str(int(args[0]))
	print("T572 Godot ", Engine.get_version_info().string, " / ", OS.get_name())

	var connected = await prepare("untrusted")
	check(not connected and ai.failure == ai.CAUSES.upstream_network and ai.direct == null
		and client.usage.uncertain == 1, "production TLS rejects untrusted localhost before HTTP")
	connected = await prepare("budget", 25, 1)
	check(not connected and client.usage.calls == 0 and client.usage.spent == 0,
		"insufficient budget blocks even the connection test before POST")
	connected = await prepare("bad_probe")
	check(not connected and ai.failure == ai.CAUSES.model_format and client.config.is_empty()
		and client.usage.spent == 18, "incorrect connection-test answer stays offline with usage settled")

	connected = await prepare("success")
	check(connected and ai.url == "" and ai.token == "" and ai.session_ca == null
		and client.usage.calls == 1 and client.usage.spent == 18,
		"trusted full /chat/completions endpoint settles once with empty gateway state")
	if not connected:
		quit(1)
		return
	var sent = send(ai)
	var disk = Client.new()
	disk.ledger_path = client.ledger_path
	check(sent and disk.load_meter() and disk.usage.inflight == 1 and disk.usage.uncertain == 1
		and disk.usage.calls == 2 and disk.usage.spent > 36, "reservation is durable before response")
	await receive()
	check(world.orders == ["hold"] and ai.last_receipt.get("cached") == 3
		and ai.last_receipt.get("reasoning") == 1 and ai.last_receipt.get("charge_nusd") == 18000
		and client.usage.spent == 36 and client.usage.prompt == 20 and client.usage.completion == 8
		and client.usage.inflight == 0 and client.usage.uncertain == 0,
		"valid gameplay reply applied once, cache and reasoning counts verified, debit reconciled")

	for entry in [["redirect","upstream_http"], ["unauthorized","upstream_auth"], ["limited","upstream_rate"],
			["dropped","upstream_network"], ["timeout","timeout"], ["bad_usage","bad_usage"]]:
		connected = await prepare(entry[0])
		sent = send(ai)
		var why = await receive()
		var cooled = entry[0] != "limited" or ai.rate_left() > 0
		var stopped = ai.blocked() and not send(ai) and client.usage.calls == 2
		check(connected and sent and why == entry[1] and cooled and stopped
			and client.usage.locked and client.usage.uncertain == 1 and world.orders.is_empty(),
			"%s -> %s (HTTP %d), paused with debit retained, no new dispatch" % [entry[0], why, ai.code])

	connected = await prepare("invalid")
	var rejected = connected
	for i in 3:
		sent = send(ai)
		var why = await receive()
		rejected = rejected and sent and why == "model_format"
	check(rejected and ai.blocked() and world.orders.is_empty() and client.usage.calls == 4
		and client.usage.spent == 72 and client.usage.uncertain == 0,
		"three malformed replies with valid usage settled and paused without applying actions")

	connected = await prepare("quota", 2)
	sent = send(ai)
	ai.pool.prepare(ai)
	var excluded = ai.pool.second.blocked() and not send(ai.pool.second, "shi")
	await receive()
	disk = Client.new()
	disk.ledger_path = client.ledger_path
	check(connected and sent and excluded and not send(ai) and disk.load_meter()
		and disk.usage.calls == 2 and disk.usage.spent == 36 and disk.usage.inflight == 0,
		"last call blocks peer and further requests, cumulative usage survives ledger reload")

	connected = await prepare("parallel")
	ai.pool.prepare(ai)
	var peer = ai.pool.second
	sent = send(ai, "xia", "first") and send(peer, "shi", "second")
	var pair_reserved = client.usage.inflight == 2 and client.holds.size() == 2
	await wait_for(func(): return peer.candidate != null)
	var reversed_order = ai.candidate == null and client.usage.inflight == 1
	peer.poll(world)
	await receive()
	check(connected and sent and pair_reserved and reversed_order and world.orders == ["hold", "hold"]
		and ai.last_request_id != peer.last_request_id and client.usage.calls == 3
		and client.usage.inflight == 0 and client.usage.spent == 54,
		"two parallel replies settled out of order on a shared ledger")

	connected = await prepare("pause")
	sent = send(ai)
	paused = true
	var arrived = await wait_for(func(): return ai.candidate != null)
	ai.poll(world)
	var deferred = arrived and client.usage.spent == 36 and world.orders.is_empty()
	paused = false
	ai.poll(world)
	ai.poll(world)
	check(connected and sent and deferred and world.orders == ["hold"],
		"pause allows accounting and defers application until resume, exactly once")

	connected = await prepare("expired")
	sent = send(ai)
	paused = true
	arrived = await wait_for(func(): return ai.candidate != null)
	var timely = Time.get_ticks_msec() < ai.deadline
	await wait_for(func(): return Time.get_ticks_msec() >= ai.deadline)
	paused = false
	check(connected and sent and arrived and timely and ai.poll(world) == "expired"
		and world.orders.is_empty() and client.usage.spent == 36,
		"a valid reply waiting past its real deadline during pause is billed but never applied")

	connected = await prepare("world")
	sent = send(ai)
	arrived = await wait_for(func(): return ai.candidate != null)
	var replacement = World.new()
	check(connected and sent and arrived and ai.poll(replacement) == "world_changed"
		and world.orders.is_empty() and replacement.orders.is_empty() and client.usage.spent == 36,
		"response from the previous journey cannot apply to a replacement with the same ID")

	connected = await prepare("cancel")
	sent = send(ai)
	arrived = await wait_for(func(): return FileAccess.file_exists("res://received"))
	ai.invalidate()
	await create_timer(0.8).timeout
	ai.pool.poll(ai, world)
	check(connected and sent and arrived and ai.pending.is_empty() and ai.candidate == null
		and ai.blocked() and client.usage.uncertain == 1 and client.usage.locked
		and world.orders.is_empty(), "cancel after server receipt discards late reply and retains debit")
	ai.queue_free()
	await process_frame
	print("T572 DONE")
	quit(0 if errors == 0 else 1)
