extends SceneTree
# tools/budget30.py serves the real gateway with an in-process fake provider.
const AI=preload("res://ai.gd")

class Team:
	var pending={}
	func id(_g): return "xia"
	func partner(_g,who): return "player" if who=="xia" else ""
	func tag(who): return AI.CAST[who]

class Fixture:
	var s={"world":"budget30","clock":0.0,"market":{"commission":""},"folk":{},"joined":true,"x":{"hp":40}}
	var guild=Team.new()
	var party=Team.new()
	var destination="east_pump"
	var leg="抽水站"
	var life=80
	var accepted=[]
	func _init():
		for id in AI.CAST: s.folk[id]={"dialog_version":1,"jobs":[]}
	func plan_context(id,kind,_message):
		var options={"east_pump":"去鸣铃林测绘风轮泵","invite_east_pump":"先当面邀旅人，再去鸣铃林测绘风轮泵。被拒仍可独行"}
		if kind=="field": options={"push":"加速走向抽水站"}
		if kind=="chat": options={"talk":"只回应","push":"加速走向抽水站"}
		var status={"journey":"去鸣铃林测绘风轮泵","destination":destination,"route":[leg,"返驿"],"life":life,
			"actual_partner":guild.partner(self,id),"traveller":{"task":s.market.commission}}
		return {"revision":1,"name":AI.CAST[id],"traits":"惜粮","goal":"修水泵","memories":[],"status":status,"options":options}
	func accept_plan(id,action,_say,_source,_kind):
		accepted.append([id,action])
		return true

var ai=AI.new()
var g=Fixture.new()
var failures=0

func _initialize():
	call_deferred("run")

func check(ok,label):
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures+=1

func until(condition,ms=3000):
	var end=Time.get_ticks_msec()+ms
	while not condition.call() and Time.get_ticks_msec()<end: await process_frame
	return condition.call()

func finish():
	ai.invalidate()
	ai.queue_free()
	await process_frame
	print("BUDGET30 failures=",failures)
	quit(int(failures>0))

func journeys():
	# Generate actual options, pass every actor through the HTTP gateway and
	# apply each choice with the real local council and an isolated save.
	var world=preload("res://expedition.gd").new(OS.get_cmdline_user_args()[1])
	var before=ai.pool.team_snapshot(world,"shi")
	world.s.reach.task="pump"
	check(before!=ai.pool.team_snapshot(world,"shi"),"Queued messages detect changed eastern commission")
	for id in AI.CAST:
		var f=world.s.folk[id]
		f.at=world.s.clock
		ai.next_auto=0
		var sent=ai.request_plan(id,world)
		if not sent or not await until(func():return ai.candidate!=null):
			check(false,"Missing journey response for "+id)
			return
		var size_bytes=JSON.stringify(ai.pending).to_utf8_buffer().size()
		ai.pool.poll(ai,world)
		check(ai.outcomes.back().reason=="ok" and f.mission in world.guild.roam.MISSIONS and
			world.plan_context(id,"chat").status.destination==f.mission and size_bytes<=16384,
			"Real journey options and acceptance %s %s (%d bytes)"%[id,f.mission,size_bytes])

func run():
	Engine.max_fps=60
	root.add_child(ai)
	ai.start_pool()
	var pool=ai.pool
	var second=pool.second
	ai.configure("http://127.0.0.1:"+str(int(OS.get_cmdline_user_args()[0])),"budget30-loopback-fixture-only")
	check(await until(func():return ai.supports_dialog),"Loopback gateway authenticated")
	if failures: return await finish()
	check(ai.request_plan("shi",g,"","field") and ai.pending.ttl==6 and ai.http.timeout==5.5,"Field TTL and HTTP cutoff")
	check(pool.ask(ai,g,"xia","你去哪儿？")=="sent" and second.pending.ttl==9 and second.http.timeout==8.5,"Chat TTL on the other lane")
	var first_id=ai.pending.request_id
	check(not ai.request(g,"守位") and ai.pending.request_id==first_id,"Legacy chat cannot replace a planner or duplicate Xia")
	check(await until(func():return second.candidate!=null),"Fast dialogue arrived")
	pool.poll(ai,g)
	check(g.accepted==[["xia","talk"]] and ai.pending.request_id==first_id,"Chat committed while planner still waiting")
	check(pool.ask(ai,g,"mi","限流样本")=="sent" and pool.ask(ai,g,"tao","排队样本")=="queued","Rate-limit sample with queued message")
	check(await until(func():return second.candidate!=null) and second.server_reason=="upstream_rate","Upstream 429 classified by gateway")
	check(pool.ask(ai,g,"wu","不能插队")=="limited","Rate limit effective before next poll")
	pool.poll(ai,g)
	check(ai.mode=="cloud" and ai.rate_left()>28000 and "模型限流" in ai.status_text() and not pool.queue,"Temporary limit clears unsent messages and keeps session")
	check(pool.available(ai,true)==null and pool.planning(ai)==null and not second.request_plan("wu",g,"重试"),"Shared cooldown blocks both kinds of dispatch")
	check(await until(func():return ai.candidate!=null,5500),"Planner completed without blocking frames")
	pool.poll(ai,g)
	var outcome=ai.outcomes.back()
	check(outcome.id==first_id and outcome.reason=="upstream_timeout" and outcome.http==504 and outcome.ms>=3900 and outcome.ms<5500,
		"Gateway timeout arrives before field HTTP cutoff at %dms"%outcome.ms)
	check(pool.ask(ai,g,"mi","重试")=="limited" and g.accepted.size()==1,"Other lane timeout does not clear shared cooldown")
	if failures: return await finish()

	# Skip the remainder of the cooldown only after observing the real timeout.
	second.rate_until=0
	ai.next_auto=0
	pool.quiet_until=0
	check(ai.request_plan("shi",g) and ai.pending.ttl==9 and ai.http.timeout==8.5,"Planning budget after cooldown")
	check(await until(func():return ai.candidate!=null) and ai.valid(g,ai.candidate),"Remote invitation is a valid option")
	if failures: return await finish()
	var r=ai.candidate
	ai.receive(HTTPRequest.RESULT_SUCCESS,429,[],PackedByteArray(),ai.pending.request_id)
	check(ai.candidate==r and ai.code==200,"Duplicate completion cannot replace a response")
	g.destination="east_vault"
	check(not ai.valid(g,r),"New destination invalidates delayed action")
	g.destination="east_pump"
	g.leg="返驿"
	check(not ai.valid(g,r),"Same destination but new route leg invalidates delayed action")
	g.leg="抽水站"
	g.life=0
	check(not ai.valid(g,r),"Downed actor cannot act on earlier invitation")
	g.life=80
	g.s.market.commission="map"
	check(not ai.valid(g,r),"Changed commission invalidates invitation")
	g.s.market.commission=""
	var stale=AI.new()
	root.add_child(stale)
	stale.mode=ai.mode
	stale.epoch=ai.epoch
	stale.pending=ai.pending.duplicate(true)
	stale.deadline=Time.get_ticks_msec()+300
	stale.receive(HTTPRequest.RESULT_SUCCESS,200,[],JSON.stringify(r).to_utf8_buffer(),ai.pending.request_id)
	check(stale.poll(g)=="timeout" and g.accepted.size()==1,"Late HTTP success cannot consume validation grace")
	stale.queue_free()
	paused=true
	pool.poll(ai,g)
	check(g.accepted.size()==1,"Paused polling cannot commit a choice")
	paused=false
	pool.poll(ai,g)
	pool.poll(ai,g)
	check(g.accepted.back()==["shi","invite_east_pump"] and g.accepted.size()==2,"Invitation accepted exactly once")

	await journeys()
	if failures: return await finish()
	check(pool.ask(ai,g,"xia","最后一次")=="sent" and await until(func():return ai.candidate!=null),"Final response held for same-frame race")
	check(pool.ask(ai,g,"wu","超额")=="sent" and pool.ask(ai,g,"mi","排队")=="queued","Quota sample on second lane")
	check(await until(func():return second.candidate!=null) and second.code==429 and second.server_reason=="quota","Account quota is distinct from provider rate limit")
	pool.poll(ai,g)
	check(not ai.flights() and not pool.queue and ai.mode=="" and second.mode=="" and g.accepted.size()==2,"Account failure invalidates both lanes before any same-frame commit")
	await finish()
