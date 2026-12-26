extends "res://tests/ai573.gd"
# The inherited Stub intercepts each POST. UI cancellation tests connect
# only to a loopback socket. ai574_tls.py exercises the real handshake.
var samples=[]

func run():
	if OS.get_name()=="Android":
		quit(2) # Desktop tests must never touch an Android installation's keystore.
		return
	DirAccess.make_dir_recursive_absolute(folder)
	for id in ["lian","wan","xiu","yan"]:
		examples(id)
	accepted_plan()
	# The 5.7.3 evidence identified actors, not their actual model output.
	# These are independent counterexamples, not a reconstruction of that run.
	rejected("lian","sale",["sell"],"invalid_action","insufficient_resources")
	rejected("wan","sale",["rest"],"invalid_action","goal_step_mismatch")
	rejected("wan","cash",["rest","labor"],"invalid_action","unreachable")
	rejected("wan","sale",["salt","sell"],"model_format","unreachable",2)
	rejected("xiu","sale",["salt","sell"],"facts_changed","state_changed")
	rejected("xiu","sale",["sell","sell"],"model_format","protocol")
	rejected("lian","sale",[],"timeout","timeout")
	shared_failure()
	rate()
	gateway()
	background()
	panel()
	await create_timer(.4).timeout
	var args=OS.get_cmdline_user_args()
	if args:
		var file=FileAccess.open(args[0],FileAccess.WRITE)
		file.store_string(JSON.stringify(samples))
		file.close()
	print("AI574 checks=",checks," failures=",errors)
	quit(int(errors>0))

func island(id):
	var g=World.new(folder+"/"+id+"-"+str(checks))
	var s=g.s
	s.reach.seed=71
	s.sea.shift=s.clock+20.0
	var f=s.folk[id]
	f.at=s.clock+200
	f.shore.review=0.0
	f.shore.salt=0
	f.shore.effort=2
	f.shells=1
	return g

func examples(id):
	var g=island(id)
	var p=client(id+"-samples")
	var a=advisor(p)
	var valid=true
	var count=0
	var f=g.s.folk[id]
	for stamina in [0,1,4]:
		for salt in [0,1]:
			for cash in [0,1,12]:
				for bank in [0,1,12]:
					f.shore.salt=salt
					f.shells=cash
					f.shore.effort=stamina
					g.s.sea.shell_bank=bank
					var state=g.Agent.context(g,id,"field",g.plan_context(id,"field"),true).status
					var routes=a.shore_examples(g,id,state)
					for metric in routes:
						var c={"metric":metric,"amount":1,"decision":"start","reason":"验证条件"}
						for steps in routes[metric]:
							count+=1
							valid=valid and state.caps.get(metric,0)>=1 and g.Agent.Goals.admissible(c,state.stage,state.metrics,steps)
							valid=valid and steps.all(func(k):return k in state.tools)
							valid=valid and g.Agent.feasible(g,id,steps) and g.Social.reaches(g,id,c,steps)
	print("Island ",id," 54 stock/stamina cases, suggested routes=",count)
	check(valid and count>0 and p.posts==0,id+" every suggestion satisfies tools, limits, resources and goal check")
	f.shore.salt=0
	f.shore.effort=0
	f.shells=1
	check(a.request_plan(id,g,"","field"),id+" fresh shore dispatch")
	var wire=JSON.parse_string(JSON.parse_string(p.sent).messages[1].content)["现况"]
	var routes=wire["路线示例"]
	check(["rest","salt","sell"] in routes.get("sale",[]) and ["sell"] not in routes.sale,id+" empty hands and no stamina require rest then harvest before sale")
	check(["rest","labor"] not in routes.get("cash",[]),id+" paid rest offsets one wage and cannot be advertised as net income")
	check(wire.tools==a.pending.context.status.tools and not "agent54" in wire and a.pending.context.status.agent54,id+" preserved tools and full validation snapshot")
	samples.append(a.pending.context.duplicate(true))
	a.invalidate()
	a.free()

func accepted_plan():
	var path=folder+"/commit-world"
	var g=World.new(path)
	var f=g.s.folk.lian
	f.at=g.s.clock+200
	f.shore.review=0.0
	f.shore.effort=0
	g.s.sea.shift=g.s.clock+20.0
	var p=client("commit")
	var a=advisor(p)
	var funds=f.shells
	var before=f.mind.started
	check(a.request_plan("lian",g,"","field"),"dispatch fresh plan with an empty pack and no stamina")
	var route=["rest","salt","sell"]
	check(route in a.pending.context.status["路线示例"].sale,"sample includes a feasible sale route")
	answer(a,{"goal":"试着运盐","metric":"sale","amount":1,"decision":"start","reason":"供给盐栈","steps":route})
	a.pool.poll(a,g)
	a.pool.poll(a,g)
	check(a.outcomes.size()==1 and a.outcomes[0].reason=="ok" and f.mind.started==before+1 and f.mind.todo==route and f.mind.mode=="shore","validated example enters the real NPC scheduler exactly once")
	check(f.shore.salt==0 and f.shells==funds and f.arc.state=="active" and p.usage.uncertain==0,"acceptance cannot mint salt, income or a completed goal")
	var loaded=World.new(path)
	check(loaded.s.folk.lian.mind.todo==route and loaded.s.folk.lian.arc.state=="active","reload preserves the pending physical trip")
	a.free()

func rejected(id,metric,steps,reason,detail,amount=1):
	var g=island(id)
	var p=client("case-"+str(checks))
	var a=advisor(p)
	var sent=a.request_plan(id,g,"","field")
	if not sent:
		check(false,"fixture unavailable "+id)
		a.free()
		return
	var prior=g.s.folk[id].duplicate(true)
	if reason=="timeout":
		a.deadline=Time.get_ticks_msec()+a.HTTP_GRACE_MS
	else:
		answer(a,{"goal":"攒点盐贝","metric":metric,"amount":amount,"decision":"start","reason":"留作路费","steps":steps})
	if reason=="facts_changed": g.s.sea.stock+=1
	var why=a.poll(g)
	var e=a.outcomes.back()
	print("Field ",id," ",e.reason," / ",e.detail," / ",e.layer," HTTP=",e.http," transport=",e.transport)
	check(why==reason and e.reason==reason and e.detail==detail and e.kind=="field",id+" classified "+detail)
	check(g.s.folk[id]==prior and p.posts==1 and p.usage.calls==1 and p.usage.uncertain==int(reason=="timeout"),id+" rejected action never applied, no repeat or unverified refund")
	var record=JSON.stringify(e)
	check(not p.config.key in record and not "攒点" in record and not p.config.base in record and not "留作路费" in record,"safe outcome has no prompt, URL, model text or key")
	a.free()

func shared_failure():
	var p=client("multi")
	var a=advisor(p)
	var g=World.new(folder+"/multi-world")
	var pool=a.pool
	check(pool.ask(a,g,"shi","准备去哪里？")=="sent" and pool.ask(a,g,"mi","粮食够吗？")=="sent" and pool.ask(a,g,"shi","为什么？")=="queued","two active chats and one unsent follow-up")
	var old=a.pending.request_id
	p.receive(HTTPRequest.RESULT_TIMEOUT,0,[],PackedByteArray(),a,old)
	answer(a.peer,{"action":"talk","say":"我想先去西桥。"})
	pool.poll(a,g)
	var e=a.outcomes[0]
	check(e.layer=="transport" and e.detail=="timeout" and e.transport==HTTPRequest.RESULT_TIMEOUT and e.provider_http==0,"transport timeout distinct from provider HTTP")
	check(p.usage.locked and p.usage.inflight==0 and p.usage.uncertain==1 and pool.queue.is_empty() and p.posts==2,"peer receipt settles once and does not resume a frozen connection")
	check(p.recovery_left()>0 and p.recovery_left()<=3000 and not p.recover(a,config()) and not p.testing,"first cooldown blocks immediate manual restore and does not call a model")
	var spent=p.usage.spent
	p.receive(HTTPRequest.RESULT_SUCCESS,200,[],JSON.stringify({"usage":USAGE}).to_utf8_buffer(),a,old)
	a.pool.poll(a,g)
	var cold=client("multi")
	check(cold.load_meter() and cold.usage.locked and cold.usage.spent==spent and cold.usage.uncertain==1 and cold.usage.calls==2 and p.posts==2,"late reply ignored, durable debit and lock survive restart")
	for wait in [6,12,24,48,60,60]:
		p.cool_down()
		check(p.recovery_left()>(wait-1)*1000 and p.recovery_left()<=wait*1000,"bounded manual cooldown "+str(wait)+" seconds")
	a.free()

func rate():
	var p=client("limit")
	var a=advisor(p)
	var g=World.new(folder+"/limit-world")
	check(a.pool.ask(a,g,"shi","准备去哪里？")=="sent","rate fixture dispatched")
	p.receive(HTTPRequest.RESULT_SUCCESS,429,["Retry-After: 54","X-Test: private"],PackedByteArray(),a,a.pending.request_id)
	a.pool.poll(a,g)
	var e=a.outcomes.back()
	check(e.http==429 and e.provider_http==429 and e.layer=="provider" and e.transport==0 and e.reason=="upstream_rate","HTTP 429 was a provider response, not a transfer failure")
	check(a.rate_left()>53000 and a.pool.ask(a,g,"mi","去哪里？")=="limited" and a.peer.blocked(),"both lanes honor numeric Retry-After beyond the default 30 seconds")
	a.configure("","")
	check(a.rate_left()>53000 and not p.open(a,config()) and not p.recover(a,config()) and p.posts==1,"mode change, probe and restore cannot bypass cooldown")
	a.free()

func gateway():
	var g=World.new(folder+"/gateway-world")
	for row in [[429,"upstream_rate","provider"],[503,"upstream_http","provider"],[0,"upstream_network","transport"]]:
		var a=Advisor.new()
		root.add_child(a)
		a.mode="cloud"
		a.pending={"request_id":"test","actor_id":"wan","world_id":g.s.world,"context":{"trigger":"journey","kind":"field"}}
		a.receive(HTTPRequest.RESULT_SUCCESS,502,["X-Mountain-Upstream: ignored","X-Mountain-Upstream: "+str(row[0])],JSON.stringify({"code":row[1],"detail":"never copy"}).to_utf8_buffer(),"test")
		a.poll(g)
		var e=a.outcomes.back()
		check(e.reason==row[1] and e.http==502 and e.provider_http==row[0] and e.layer==row[2] and not "never copy" in JSON.stringify(e),"gateway HTTP 502 isolated from "+row[1])
		a.free()

func background():
	var p=client("background")
	var a=advisor(p)
	var g=World.new(folder+"/bg-world")
	a.pool.ask(a,g,"shi","准备去哪里？")
	a.pool.ask(a,g,"shi","为什么？")
	a.invalidate("background")
	var e=a.outcomes.back()
	check(e.reason=="background" and e.layer=="local" and p.usage.locked and p.usage.uncertain==1 and p.usage.inflight==0 and not a.pool.queue,"background cancels, removes unsent text and keeps interrupted debit")
	a.pool.poll(a,g)
	check(a.blocked() and p.posts==1 and a.flights().is_empty(),"return from background cannot send a paid retry")
	a.free()

func panel():
	var loop=TCPServer.new()
	if loop.listen(0,"127.0.0.1")!=OK:
		check(false,"local fixture socket unavailable")
		return
	var app=load("res://main.gd").new()
	var p=client("panel")
	app.snapshot_path=""
	app.personal=p
	root.add_child(app)
	var c=config()
	c.base="https://127.0.0.1:"+str(loop.get_local_port())
	p.saved=c.duplicate()
	app.show_page("direct")
	app.action("restore_direct")
	var first=p.probe
	app.action("restore_direct")
	app.action("test_direct")
	check(p.recovering and p.probe==first and p.posts==0 and not p.testing,"double tapping Restore or Test during a handshake does not replace it or bill")
	app._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	app._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	check(not p.recovering and p.probe==null and p.usage.locked and not p.usage.calls and app.page=="pause","background closes TLS and resume stays local")
	app.show_page("direct")
	app.action("restore_direct")
	app.action("offline")
	check(p.probe==null and not p.recovering and app.ai.direct==null and p.saved==c and p.usage.route=="offline","offline disconnect cancels the socket and retains saved settings")
	app.action("restore_direct")
	app.action("forget_direct")
	check(p.probe==null and not p.recovering and not p.saved and not p.config and p.usage.route=="offline","Forget removes saved settings and cancels recovery")
	p.saved=c.duplicate()
	app.show_page("direct")
	app.action("restore_direct")
	app.link.tick(app.ai,p.probe_end)
	check(not p.recovering and p.probe==null and p.usage.locked and not p.usage.calls and p.recovery_left()>0 and p.posts==0,"expired TLS probe is closed with no POST, conservative lock and cooldown")
	app.music.stop()
	app.breeze.stop()
	app.free()
	loop.stop()
