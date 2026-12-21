extends SceneTree
# Desktop integration only. Requires the virtualenv from gateway/README.md.
# Starts local Mock instances on temporary ports, never uses provider credentials.
const AI = preload("res://ai.gd")
const Expedition = preload("res://expedition.gd")
const LOOP = "127.0.0.1"
# Graceful shutdown also covers the Windows venv launcher and its Python child.
const START = """import asyncio, os, sys, threading, time, uvicorn
from pathlib import Path
sys.path.insert(0, sys.argv[1])
import app
# Hold a single designated request *after* the real route has admitted it.
# Run the real plan and ledger, then notify the test on the next event-loop
# turn, after the FastAPI handler's finally block has released the actor.
path = Path(os.environ['MT_DB'])
original = app.run_plan
async def observed(*args):
    if not path.with_suffix('.arm').exists():
        return await original(*args)
    path.with_suffix('.arm').unlink()
    path.with_suffix('.admitted').touch()
    async with asyncio.timeout(4):
        while not path.with_suffix('.release').exists():
            await asyncio.sleep(0.01)
    result = await original(*args)
    asyncio.get_running_loop().call_soon(path.with_suffix('.drained').touch)
    return result
app.run_plan = observed
server = uvicorn.Server(uvicorn.Config(app.app, host='127.0.0.1', port=int(sys.argv[2]), log_level='error'))
def watch():
    end = time.monotonic() + 60
    stop = Path(os.environ['MT_DB']).with_name('stop')
    while not server.started and not stop.exists() and time.monotonic() < end:
        time.sleep(0.02)
    if server.started:
        path.with_suffix(".ready").touch()
    while not stop.exists() and time.monotonic() < end:
        time.sleep(0.1)
    server.should_exit = True
threading.Thread(target=watch, daemon=True).start()
server.run()
"""
var base = ProjectSettings.globalize_path("res://").trim_suffix("/").get_base_dir()
var tmp = base.path_join("tmp/gateway")
var folder = base.path_join("tmp/net41/mock-" + Crypto.new().generate_random_bytes(6).hex_encode())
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
		# Local proxies may accept a TCP handshake before Uvicorn has started.
		if not FileAccess.file_exists(folder.path_join(str(port)+".ready")):
			await create_timer(0.05).timeout
			continue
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

func connect_port(port,key="mountain-local",client=ai):
	if not client.configure("http://127.0.0.1:" + str(port),key):
		return false
	var end=Time.get_ticks_msec()+6000
	while client.source=="checking" and Time.get_ticks_msec()<end:
		await process_frame
	return client.ready_for_plan()

func send(port, message, automatic=false):
	if not await connect_port(port): check(false,"mock handshake")
	replies.clear()
	ai.request(game, message, automatic)

func wait_candidate(max_ms = 4000, client=ai):
	var end = Time.get_ticks_msec() + max_ms
	while client.candidate == null and Time.get_ticks_msec() < end:
		await process_frame
	return client.candidate

func signal_mock(port, event):
	var file = FileAccess.open(folder.path_join(str(port) + "." + event), FileAccess.WRITE)
	if not file: return false
	file.close()
	return true

func observed(port, event):
	var path = folder.path_join(str(port) + "." + event)
	var end = Time.get_ticks_msec() + 4000
	while not FileAccess.file_exists(path) and Time.get_ticks_msec() < end:
		await process_frame
	return FileAccess.file_exists(path)

func rejected(plan):
	ai.poll(game)
	return ai.pending.is_empty() and game.s.plan == plan and replies.size() == 1 and "失效" in replies[0]

func run():
	root.add_child(ai)
	ai.reply.connect(func(message): replies.append(message))
	game = Expedition.new(folder.path_join("save"))
	game.brain_busy=true
	var script = FileAccess.open(folder.path_join("serve.py"), FileAccess.WRITE)
	script.store_string(START)
	script.close()
	game.s.p.pos = game.CAMP
	check(game.meet(true,35), "real party formed using isolated save")
	var delay = 1040 if "slow" in OS.get_cmdline_user_args() else 350
	print("Normal Mock delay_ms=",delay)
	var normal = start_mock(delay, "")
	var illegal = start_mock(0, "illegal")
	var stale = start_mock(0, "stale")
	var slow = start_mock(9000, "")
	for port in [normal, illegal, stale, slow]:
		if not await ready(port):
			check(false, "gateway startup; see gateway/README.md for virtualenv")
			await finish()
			return
	check(true, "four Uvicorn Mock endpoints listening on loopback")
	check(not ai.configure("http://example.org","fake") and not ai.configure("http://127.0.0.1:0","fake")
		and not ai.configure("https://host?key=fake","fake") and not ai.configure("https://host","fake\r\nheader")
		and not ai.configure("https://host","sk-fake"), "reject URL credentials, plain HTTP, provider key and header injection")
	check(not await connect_port(normal,"unauthorized") and ai.source=="fallback" and "令牌" in ai.status_text(),
		"bad account rejected before plan")
	check(await connect_port(normal) and ai.source=="mock" and "Mock" in ai.status_text(),"authenticated mock handshake")
	var status = ai.status_text()
	check(not ai.configure("https://token@host","wrong") and ai.status_text()==status,"invalid replacement preserves last connection")
	ai.configure("http://127.0.0.1:"+str(normal)+"/v1/plan","mountain-local")
	ai.invalidate()
	await create_timer(0.1).timeout
	check(not ai.ready_for_plan() and ai.source=="fallback","cancel pending handshake")

	# Pause world processing while allowing HTTP completion. No client polling until resume.
	var valve = game.Valley.POINTS.valve[0]
	game.s.p.pos = valve
	game.s.x.pos = valve + Vector2.LEFT * 3
	var plan = game.s.plan
	var before = game.s.duplicate(true)
	ai.process_mode = Node.PROCESS_MODE_ALWAYS
	await send(normal, "帮我看机关")
	if ai.pending.is_empty():
		check(false,"no request after handshake")
		await finish()
		return
	var first_goal=ai.pending.context.goal
	var initial_match=first_goal==game.perception().get("goal")
	paused = true
	var answer = await wait_candidate()
	ai.poll(game)
	check(answer is Dictionary and answer.get("action") == "assist" and answer.get("source") == "mock"
		and game.s == before and replies.is_empty(), "HTTP response cached while paused, world untouched")
	if answer is Dictionary and not answer.is_empty():
		var denied = true
		for field in answer:
			var bad = answer.duplicate()
			bad[field] = "2" if field in ["ttl", "version"] else [42]
			if not is_same(ai.valid(game,bad), false): denied = false
		check(denied and answer.size() == 10, "wrong JSON types rejected in all ten response fields")
		var forged=answer.duplicate(true)
		forged.source="cloud"
		check(not ai.valid(game,forged),"mock cannot self-label as cloud")
		# Validate receipt shape locally. This fixture never reaches poll() or the UI.
		var fixture={"request_id":answer.request_id,"model":"test-only","prompt":11.0,"completion":3.0,"cached":5.0,"reasoning":1.0,"charge_nusd":13.0}
		var valid_usage=ai.valid_receipt(fixture)
		for key in fixture:
			var broken=fixture.duplicate(true)
			broken[key]=null
			if ai.valid_receipt(broken): valid_usage=false
		fixture.request_id="wrong-request"
		check(valid_usage and not ai.valid_receipt(fixture),"isolated usage validator binds typed counters to exact request")
		forged.source="mock"
		forged.say="我记得上次说好了要一起回去。"
		var ok=ai.valid(game,forged)
		forged.say="我已经交付了。"
		check(ok and not ai.valid(game,forged),"normal Chinese allowed, fabricated handoff blocked")
		var accepted=true
		for line in ["你已经拿到干粮了吗？","你刚刚获得了什么？","之前我们不是已经完成勘察了吗？",
			"请问，你已经拿到两份干粮了吗?", "我们先回去完成交接吧。"]:
			forged.say=line
			if not ai.valid(game,forged): accepted=false
		check(accepted,"genuine questions about progress pass local filtering")
		var blocked=true
		for line in ["已经拿到干粮了？","我已经获得了霜晶，你呢？","你已经完成勘察了，对吧？",
			"你已经拿到干粮了吗？奖励到账。","奖励到账？","你刚刚获得了什么？\n任务完成",
			"你已经拿到干粮了吗？<script>","你刚刚获得了什么？https://example.org","你刚刚获得了什么？\u202e"]:
			forged.say=line
			if ai.valid(game,forged): blocked=false
		check(blocked,"counterfeit settlement and markup cannot piggyback on questions")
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

	check(signal_mock(normal,"arm"), "arm cancellation probe")
	await send(normal, "守住这里")
	var original_rid=ai.pending.request_id
	check(not ai.request(game,"路口",true) and ai.pending.request_id==original_rid,"automatic event cannot preempt explicit chat")
	check(await observed(normal,"admitted") and ai.candidate == null and ai.pending.get("request_id")==original_rid,
		"request still pending before cancellation")
	ai.invalidate()
	# Cancellation drops the local callback. It cannot free a remote actor.
	# Exercise the real 409 rather than assuming a 550 ms sleep is enough.
	var probe = AI.new()
	root.add_child(probe)
	var rejected_lines=[]
	probe.reply.connect(func(line):rejected_lines.append(line))
	var retry = await connect_port(normal,"mountain-local",probe) and probe.request(game,"守住这里")
	if retry: await wait_candidate(4000,probe)
	check(retry and probe.code==409 and probe.server_reason=="busy" and probe.poll(game)=="busy" and "网关繁忙" in probe.status_text()
		and probe.pending.is_empty() and rejected_lines.size()==1 and "网关繁忙" in rejected_lines[0] and game.s.plan==plan,
		"HTTP 409 busy while cancelled actor still running, no order applied")
	probe.queue_free()
	var release_at=Time.get_ticks_msec()
	check(signal_mock(normal,"release") and await observed(normal,"drained"),
		"gateway completed cancelled work and released actor (%d ms)" % (Time.get_ticks_msec()-release_at))
	ai.poll(game)
	check(ai.candidate == null and replies.is_empty() and game.s.plan == plan, "in-flight cancellation")

	await send(normal, "守住这里")
	answer = await wait_candidate()
	ai.invalidate()
	game = Expedition.new(folder.path_join("save"))
	game.brain_busy=true
	ai.poll(game)
	check(ai.code==200 and answer is Dictionary and answer.get("action") == "hold" and game.s.plan == plan
		and game.s.done.has("valve") and game.s.mode == "follow" and replies.is_empty(), "reload drops queued intent")

	await send(normal, "守住这里")
	answer = await wait_candidate()
	game.order("retreat")
	plan = game.s.plan
	check(ai.code==200 and answer is Dictionary and answer.get("action") == "hold" and rejected(plan)
		and ai.outcomes.back().reason=="plan_changed" and game.s.mode == "retreat", "revalidation preserves newer local order")
	for port in [illegal, stale]:
		await send(port, "跟我走")
		answer = await wait_candidate()
		var bad = answer is Dictionary and (answer.get("action") == "add_item" if port == illegal
			else answer.get("version") == game.s.events.size()+1)
		check(bad and rejected(plan) and game.s.pack.is_empty(), "illegal action" if port == illegal else "wrong version")

	# Do not substitute an artificial deadline. Allow real client timeout while gameplay continues.
	var start = Time.get_ticks_msec()
	var origin = game.s.p.pos
	await send(slow, "跟我走")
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
		check(not await connect_port(port) and ai.source=="fallback" and game.s.plan==plan,
			"connection refused, current plan preserved")
	else:
		check(false, "failed to allocate unused loopback port")
	ai.configure("", "")
	replies.clear()
	for message in ["别跟我走","你怎么知道该撤退？","你会开门吗？","水在往哪儿流？"]:
		ai.request(game,message)
	check(game.s.plan==plan and ai.source=="local" and game.s.mode=="retreat", "offline questions and negations never issue orders")
	replies.clear()
	ai.request(game, "跟我走")
	check(game.s.mode == "follow" and replies.size() == 1 and "基础对话" in replies[0], "offline local rule action")
	await send(normal,"夏芒在驿站观察。",true)
	answer=await wait_candidate()
	var received=Time.get_ticks_msec()
	ai.poll(game)
	check(ai.source=="mock" and ai.last_action=="decline" and game.s.ai_cool>=game.s.clock+8.0,
		"automatic decline retains plan for eight game seconds")
	check(not ai.ready_for_plan() and ai.next_auto>=received+12000 and not ai.request(game,"同一契机",true),
		"real-time event cooldown prevents repeated requests")
	check(ai.request(game,"守住这里") and ai.pending.context.trigger=="chat","manual chat bypasses event cooldown")
	await wait_candidate()
	ai.poll(game)
	check(game.s.mode=="hold","manual command accepted during cooldown")
	# The companion is idle at the start. The HTTP response is the only source of the new order.
	for action in ["scout","gather"]:
		game=Expedition.new(folder.path_join(action))
		game.s.p.pos=game.CAMP
		game.meet(true,35)
		game.brain_busy=true
		game.s.monsters.clear()
		game.s.p.pos=Vector2(54,88) if action=="scout" else Vector2(60,45)
		game.s.x.pos=Vector2(55,88) if action=="scout" else Vector2(60,45)
		if action=="gather": game.s.food=0
		var target="pipe" if action=="scout" else "berry"
		var pos=game.Valley.POINTS[target][0]
		var origin_x=game.s.x.pos
		await send(normal,"周围有所发现。",true)
		answer=await wait_candidate()
		if answer is Dictionary and not answer.is_empty() and answer.get("action")==action:
			var prior_target=ai.pending.context.perception[action+"_target"]
			ai.pending.context.perception[action+"_target"]="other"
			check(not ai.valid(game,answer),"stale "+action+" target is rejected")
			ai.pending.context.perception[action+"_target"]=prior_target
		ai.poll(game)
		check(game.s.mode==action and ai.last_action==action and ai.source=="mock" and
			not game.s.done.has(target) and game.s.x.pos==origin_x, "Mock "+action+" proposal triggers plan but not receipt")
		game.brain_busy=false
		for i in 600:
			game.tick(1.0/60,Vector2.ZERO,false)
			if game.s.done.has(target) and game.s.mode=="follow": break
		var event=game.s.events.any(func(e):return e.id==target and e.xia and e.pos.distance_to(pos)<=2)
		var persisted=Expedition.new(game.vault.folder)
		check(game.s.done.has(target) and event and game.s.x.pos.distance_to(origin_x)>1.0 and
			game.s.mode=="follow" and persisted.s.done.has(target) and
			(action!="gather" or (game.s.food==2 and persisted.s.food==2)), "Mock "+action+" real path, evidence and restart")
	game=Expedition.new(folder.path_join("cover"))
	game.s.p.pos=game.CAMP
	game.meet(true,35)
	game.brain_busy=true
	game.s.p.pos=Vector2(54,88)
	game.s.x.pos=Vector2(55,88)
	var foe=game.s.monsters[0]
	game.s.monsters=[foe]
	foe.pos=Vector2(58,88)
	foe.home=foe.pos
	var hp=foe.hp
	await send(normal,"危险接近。",true)
	answer=await wait_candidate()
	ai.poll(game)
	check(game.s.mode=="cover" and foe.hp==hp,"cover plan does not inflict damage before local execution")
	for i in 120:
		game.tick(1.0/60,Vector2.ZERO,false)
		if game.s.mode=="follow": break
	check(foe.hp<hp and game.s.events.any(func(e):return e.id=="cover" and e.xia),"Mock cover inflicts real damage and records event")
	game.s.sample=true
	game.s.pack.append("frost")
	game.s.p.pos=game.DESK
	game.s.x.pos=game.DESK
	var bounty_started=game.finish(true) and game.bounty()
	await send(normal,"下一步做什么？")
	check(initial_match and bounty_started and ai.pending.context.goal!=first_goal and
		ai.pending.context.goal==game.perception().get("goal") and "兽王" in ai.pending.context.goal,
		"request goal changes from water investigation to active bounty")
	await wait_candidate()
	ai.poll(game)
	await finish()
