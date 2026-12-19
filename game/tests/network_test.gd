extends SceneTree
# Desktop integration only. Requires the virtualenv from gateway/README.md.
# Starts local Mock instances on temporary ports, never uses provider credentials.
const AI = preload("res://ai.gd")
const Expedition = preload("res://expedition.gd")
const LOOP = "127.0.0.1"
# Graceful shutdown also covers the Windows venv launcher and its Python child.
const START = """import os, sys, threading, time, uvicorn
from pathlib import Path
sys.path.insert(0, sys.argv[1])
server = uvicorn.Server(uvicorn.Config('app:app', host='127.0.0.1', port=int(sys.argv[2]), log_level='error'))
def watch():
    end = time.monotonic() + 60
    stop = Path(os.environ['MT_DB']).with_name('stop')
    while not stop.exists() and time.monotonic() < end:
        time.sleep(0.1)
    server.should_exit = True
threading.Thread(target=watch, daemon=True).start()
server.run()
"""
var base = ProjectSettings.globalize_path("res://").trim_suffix("/").get_base_dir()
var tmp = base.path_join("tmp/gateway")
var folder = tmp.path_join("run-" + Crypto.new().generate_random_bytes(6).hex_encode())
var processes = {}
var failed = 0
var ai = AI.new()
var game
var replies = []

func _init():
	run.call_deferred()

func check(condition, label):
	print("PASS " if condition else "FAIL ", label)
	if not condition:
		failed += 1

func start_mock(delay, fault):
	var listener = TCPServer.new()
	if listener.listen(0, LOOP) != OK: return -1
	var port = listener.get_local_port()
	listener.stop()
	var python = tmp.path_join(".venv/Scripts/python.exe" if OS.get_name() == "Windows" else ".venv/bin/python")
	if not FileAccess.file_exists(python): return -1
	OS.set_environment("PYTHONDONTWRITEBYTECODE", "1")
	OS.set_environment("MT_MODE", "mock")
	OS.set_environment("MT_DB", folder.path_join(str(port) + ".sqlite3"))
	OS.set_environment("MT_MOCK_DELAY_MS", str(delay))
	OS.set_environment("MT_MOCK_FAULT", fault)
	var pid = OS.create_process(python, [folder.path_join("serve.py"), base.path_join("gateway"), str(port)])
	if pid < 1: return -1
	processes[port] = pid
	return port

func ready(port):
	var end = Time.get_ticks_msec() + 15000
	while Time.get_ticks_msec() < end and processes.has(port) and OS.is_process_running(processes[port]):
		var socket = StreamPeerTCP.new()
		if socket.connect_to_host(LOOP, port) == OK:
			while socket.get_status() == StreamPeerTCP.STATUS_CONNECTING and Time.get_ticks_msec() < end:
				await process_frame
				socket.poll()
			if socket.get_status() == StreamPeerTCP.STATUS_CONNECTED:
				socket.disconnect_from_host()
				return true
		await create_timer(0.1).timeout
	return false

func finish():
	paused = false
	ai.invalidate()
	var stop = FileAccess.open(folder.path_join("stop"), FileAccess.WRITE)
	stop.close()
	var end = Time.get_ticks_msec() + 5000
	for pid in processes.values():
		while OS.is_process_running(pid) and Time.get_ticks_msec() < end:
			await process_frame
	check(not processes.values().any(func(pid): return OS.is_process_running(pid)), "Mock subprocesses closed")
	print("Mock only, no live model. Failures: ", failed)
	quit(1 if failed else 0)

func send(port, message):
	ai.configure("http://127.0.0.1:" + str(port), "mountain-local")
	replies.clear()
	ai.request(game, message)

func wait_candidate(max_ms = 4000):
	var end = Time.get_ticks_msec() + max_ms
	while ai.candidate == null and Time.get_ticks_msec() < end:
		await process_frame
	return ai.candidate

func rejected(plan):
	ai.poll(game)
	return ai.pending.is_empty() and game.s.plan == plan and replies.size() == 1 and "失效" in replies[0]

func run():
	root.add_child(ai)
	ai.reply.connect(func(message): replies.append(message))
	game = Expedition.new(folder.path_join("save"))
	var script = FileAccess.open(folder.path_join("serve.py"), FileAccess.WRITE)
	script.store_string(START)
	script.close()
	game.s.p.pos = game.CAMP
	check(game.meet(true,35), "real party formed using isolated save")
	var normal = start_mock(350, "")
	var illegal = start_mock(0, "illegal")
	var stale = start_mock(0, "stale")
	var slow = start_mock(9000, "")
	for port in [normal, illegal, stale, slow]:
		if not await ready(port):
			check(false, "gateway startup; see gateway/README.md for virtualenv")
			await finish()
			return
	check(true, "four Uvicorn Mock endpoints listening on loopback")

	# Pause world processing while allowing HTTP completion. No client polling until resume.
	var valve = game.Valley.POINTS.valve[0]
	game.s.p.pos = valve
	game.s.x.pos = valve + Vector2.LEFT * 3
	var plan = game.s.plan
	var before = game.s.duplicate(true)
	ai.process_mode = Node.PROCESS_MODE_ALWAYS
	send(normal, "帮我看机关")
	paused = true
	var answer = await wait_candidate()
	check(answer is Dictionary and answer.get("action") == "assist" and answer.get("source") == "mock"
		and game.s == before and replies.is_empty(), "HTTP response cached while paused, world untouched")
	if answer is Dictionary and not answer.is_empty():
		var denied = true
		for field in answer:
			var bad = answer.duplicate()
			bad[field] = "2" if field in ["ttl", "version"] else [42]
			if not is_same(ai.valid(game,bad), false): denied = false
		check(denied and answer.size() == 10, "wrong JSON types rejected in all ten response fields")
	paused = false
	ai.poll(game)
	ai.poll(game)
	check(game.s.mode == "assist" and game.s.plan == plan+1 and replies.size() == 1
		and "模拟提议" in replies[0] and not game.s.done.has("valve"), "resume consumes exactly one intent")
	# Isolate movement and interaction from the surrounding enemies.
	for i in 300:
		game.companion(1.0/60)
		game.handle(1.0/60)
		if game.s.done.has("valve"): break
	check(game.s.done.has("valve") and game.map.open(game.Valley.GATE)
		and game.s.x.pos.distance_to(valve) < 1.1, "companion reached valve, turned handle and opened bridge")
	game.retreat(false)
	plan = game.s.plan

	send(normal, "守住这里")
	await create_timer(0.15).timeout
	check(ai.candidate == null and not ai.pending.is_empty(), "request still pending before cancellation")
	ai.invalidate()
	await create_timer(0.55).timeout
	ai.poll(game)
	check(ai.candidate == null and replies.is_empty() and game.s.plan == plan, "in-flight cancellation")

	send(normal, "守住这里")
	answer = await wait_candidate()
	ai.invalidate()
	game = Expedition.new(folder.path_join("save"))
	ai.poll(game)
	check(answer is Dictionary and answer.get("action") == "hold" and game.s.plan == plan
		and game.s.done.has("valve") and game.s.mode == "follow" and replies.is_empty(), "reload drops queued intent")

	send(normal, "守住这里")
	answer = await wait_candidate()
	game.order("retreat")
	plan = game.s.plan
	check(answer is Dictionary and answer.get("action") == "hold" and rejected(plan)
		and game.s.mode == "retreat", "revalidation preserves newer local order")
	for port in [illegal, stale]:
		send(port, "跟我走")
		answer = await wait_candidate()
		var bad = answer is Dictionary and (answer.get("action") == "add_item" if port == illegal
			else answer.get("version") == game.s.events.size()+1)
		check(bad and rejected(plan) and game.s.pack.is_empty(), "illegal action" if port == illegal else "wrong version")

	# Do not substitute an artificial deadline. Allow real client timeout while gameplay continues.
	var start = Time.get_ticks_msec()
	var origin = game.s.p.pos
	send(slow, "跟我走")
	var steps = 0
	while not ai.pending.is_empty() and Time.get_ticks_msec()-start < 10000:
		await process_frame
		game.tick(1.0/60, Vector2.RIGHT if steps < 24 else Vector2.ZERO, false)
		steps += 1
		ai.poll(game)
	var elapsed = Time.get_ticks_msec() - start
	check(elapsed >= 7000 and elapsed <= 9500 and replies.size() == 1 and "失效" in replies[0]
		and game.s.plan == plan and game.s.p.pos.distance_to(origin) > 0.8 and game.save(),
		"timeout with active movement and save (%d ms)" % elapsed)

	var unused = TCPServer.new()
	if unused.listen(0, LOOP) == OK:
		var port = unused.get_local_port()
		unused.stop()
		send(port, "跟我走")
		answer = await wait_candidate(9000)
		check(answer == {} and rejected(plan), "connection refused, current plan preserved")
	else:
		check(false, "failed to allocate unused loopback port")
	ai.configure("", "")
	replies.clear()
	ai.request(game, "跟我走")
	check(game.s.mode == "follow" and replies.size() == 1 and "基础对话" in replies[0], "offline local rule action")
	await finish()
