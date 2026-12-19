extends SceneTree
# Explicit opt-in. One authorized gateway request, no automatic retries.
# Supply MT_TEST_URL and MT_TEST_TOKEN only to the desktop test process.
const AI=preload("res://ai.gd")
const Expedition=preload("res://expedition.gd")
var ai=AI.new()
var game
var failed=false

func _init():
	Engine.max_fps=60
	start.call_deferred()

func finish(ok,why):
	print("PASS " if ok else "FAIL ",why)
	ai.invalidate()
	quit(0 if ok else 1)

func start():
	root.add_child(ai)
	var args=OS.get_cmdline_user_args()
	if args.is_empty() or not args[0] in ["scout","gather"] or args.size()>2 or (args.size()==2 and not args[1] in ["event","chat"]):
		finish(false,"Use -- scout event | gather event | scout chat | gather chat")
		return
	var action=args[0]
	var automatic=args.size()==1 or args[1]=="event"
	var endpoint=OS.get_environment("MT_TEST_URL")
	var key=OS.get_environment("MT_TEST_TOKEN")
	if endpoint=="" or key=="" or not ai.configure(endpoint,key):
		finish(false,"No authorized gateway configured. Never enter a provider credential in the game.")
		return
	var deadline=Time.get_ticks_msec()+6000
	while ai.source=="checking" and Time.get_ticks_msec()<deadline:
		await process_frame
	if ai.source!="configured":
		finish(false,"Cloud handshake required. No proposal issued. "+ai.status_text())
		return
	game=Expedition.new("user://live-"+Crypto.new().generate_random_bytes(10).hex_encode())
	game.s.p.pos=game.CAMP
	if not game.meet(true,35):
		finish(false,"could not form party in test world")
		return
	game.s.monsters.clear()
	game.brain_busy=true
	var target="pipe" if action=="scout" else "berry"
	game.s.p.pos=Vector2(54,88) if action=="scout" else Vector2(60,45)
	game.s.x.pos=Vector2(55,88) if action=="scout" else Vector2(60,45)
	if action=="gather": game.s.food=0
	var start_x=game.s.x.pos
	var start_p=game.s.p.pos
	if game.perception().get(action+"_target")!=target or not action in game.allowed():
		finish(false,"local test preconditions unavailable, no proposal issued")
		return
	var prompt
	if automatic:
		prompt="附近有一段未检查的铜管，还缺回水线索。你打算做什么？" if action=="scout" else "附近发现山莓，同行者已没有干粮。你打算做什么？"
	else:
		prompt="请主动勘察眼前的回水铜管，我留在这里。" if action=="scout" else "请帮我去采集山莓当干粮。"
	if not ai.request(game,prompt,automatic):
		finish(false,"proposal did not start")
		return
	var rid=ai.pending.request_id
	print("Request ",rid," trigger=",ai.pending.context.trigger," choices=",ai.pending.context.allowed)
	var started=Time.get_ticks_msec()
	var steps=0
	while ai.candidate==null and Time.get_ticks_msec()-started<9000:
		await process_frame
		game.tick(1.0/60,Vector2.RIGHT if steps<6 else Vector2.ZERO,false)
		steps+=1
	var latency=Time.get_ticks_msec()-started
	print("HTTP ",ai.code," elapsed_ms=",latency," simulation_steps=",steps,
		" player_moved=",game.s.p.pos.distance_to(start_p))
	if game.s.done.has(target) or game.s.mode!="follow":
		finish(false,"world acted before proposal, cannot attribute effect to model")
		return
	ai.poll(game)
	if ai.source!="cloud" or ai.last_receipt.get("request_id")!=rid:
		finish(false,"no valid provider-backed proposal")
		return
	print("Provider usage and estimated cost (nano USD) ",JSON.stringify(ai.last_receipt))
	print("Model choice=",ai.last_action," accepted mode=",game.s.mode)
	if ai.last_action!=action or game.s.mode!=action:
		finish(false,"different model choice or failed local precondition, no forced action")
		return
	game.brain_busy=false
	for i in 600:
		game.tick(1.0/60,Vector2.ZERO,false)
		if game.s.done.has(target) and game.s.mode=="follow": break
	var point=game.Valley.POINTS[target][0]
	var witnessed=game.s.events.any(func(e):return e.id==target and e.xia and e.pos.distance_to(point)<=2.0)
	print("Walk ",start_x," -> ",game.s.x.pos," evidence=",target," observed=",witnessed," food=",game.s.food)
	var ok=witnessed and game.s.done.has(target) and game.s.mode=="follow" and game.s.x.pos.distance_to(start_x)>1.0
	if action=="gather": ok=ok and game.s.food==2
	if ok:
		var reload=Expedition.new(game.vault.folder)
		ok=reload.s.done.has(target) and reload.s.food==game.s.food
	finish(ok and steps>0 and game.s.p.pos!=start_p,"provider decision -> real local movement -> persistent "+target)
