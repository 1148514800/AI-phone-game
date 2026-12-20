extends SceneTree
# Offline integration. Test payloads are labelled 模拟.
const World=preload("res://expedition.gd")
var errors=0
var passed=0

func fresh():
	return World.new("user://phase23-"+Crypto.new().generate_random_bytes(10).hex_encode())

func check(ok,message):
	print("PASS " if ok else "FAIL ",message)
	if ok: passed+=1
	else: errors+=1

func step(g,sec):
	for i in roundi(sec*50): g.tick(.02,Vector2.ZERO,false)

func plan():
	var g=fresh()
	g.s.clock=2.1
	var options=g.plan_context("shi").options
	check(options.has("survey") and options.has("invite_survey"),"Same trip can be solo or shared")
	check(g.accept_plan("shi","invite_survey","去北门浅槽看看？","模拟","plan"),"Accept a model proposal with a real objective")
	check(g.s.market.team=="" and g.s.folk.shi.jobs==["meet","buy","survey","report","sleep"],"Invitation is not a teleport or a team")
	check(not g.guild.join(g,"shi"),"Must actually arrive before accepting")
	step(g,1.6)
	check(g.guild.offered(g,"shi") and g.radio.active(g) and g.radio.card.get("invite",false),"In-person invitation")
	return g

func meetings():
	var g=plan()
	var until=g.s.folk.shi.invite_until
	check(not g.guild.join(g,"shi",until-1.0),"Stale invitation token rejected")
	check(g.save(),"Invitation stored")
	var h=World.new(g.vault.folder)
	check(h.guild.offered(h,"shi") and h.radio.active(h) and h.radio.card.until==until,"Remaining time survives loading")
	h.s.clock=until
	check(not h.guild.join(h,"shi",until) and not h.radio.active(h),"No acceptance on exact deadline")
	step(h,.1)
	check(not "meet" in h.s.folk.shi.jobs and h.s.folk.shi.mission=="survey","Expiry resumes original route")
	check(g.guild.join(g,"shi",until) and not g.guild.join(g,"shi",until),"Acceptance once")
	check(g.s.market.team=="shi" and g.s.folk.shi.jobs[0]=="buy","Trip resumes with required provisions")
	var before=g.s.food
	for i in 2200:
		var a=g.guild.actor(g.s,"shi")
		var dir=g.map.step_to(g.s.p.pos,a.pos) if not g.in_reach(a.pos,1.6) else Vector2.ZERO
		g.tick(.02,dir,true)
		if g.s.market.team=="": break
	var f=g.s.folk.shi
	check(f.trips==1 and "survey" in f.known and f.xp>=2 and f.mem.any(func(e):return e.key=="team"),"Complete real co-op objective and report")
	check(g.s.food==before+1 and g.s.market.team=="","One reward, party released")
	check(g.save() and World.new(g.vault.folder).s.folk.shi.trips==1,"Finished trip persisted")
	h=plan()
	until=h.s.folk.shi.invite_until
	check(h.guild.pass_offer(h,"shi",until) and not h.guild.pass_offer(h,"shi",until),"Player declines once")
	check(not h.radio.active(h) and not h.guild.join(h,"shi",until) and not h.council.can_invite(h,"shi"),"Passing clears card, old acceptance and repeat offer")
	h=plan()
	h.s.p.pos=Vector2(45,117)
	step(h,.1)
	check(not h.radio.active(h) and "meet" not in h.s.folk.shi.jobs,"Leaving after arrival cancels instead of restarting the chase")
	h=plan()
	check(h.accept_plan("shi","decline","先独行。","模拟","chat") and not h.radio.card.get("invite",false) and h.radio.card.verb=="暂缓" and not h.guild.offered(h,"shi"),"Refusal replaces invitation with explanation")
	check(not h.guild.join(h,"shi") and not h.accept_plan("shi","push","赶路。","模拟","field"),"Cannot override refusal from guild or chat")
	var expiry=h.s.folk.shi.refuse
	h=World.new(h.vault.folder)
	check(h.council.blocked(h,"shi") and not h.accept_plan("shi","decline","再等等。","模拟","chat") and h.s.folk.shi.refuse==expiry,"Restart and repeated decline cannot extend cooldown")
	h.s.clock=expiry
	check(not h.council.blocked(h,"shi"),"Refusal expires at exact boundary")
	var q=fresh()
	q.guild.pending["mi"]=12.0
	q.council.resolved(q,"mi","chat",false)
	check(not q.guild.pending.has("mi"),"Failed request does not leave resting actor busy")
	q.s.folk.wu.met=0
	check(not q.council.can_invite(q,"wu"),"Once per season")
	q.s.market.season+=1
	check(q.council.can_invite(q,"wu"),"Next season can invite again")

func followers():
	for id in ["tao","wu","mi","shi"]:
		var g=fresh()
		var s=g.s
		var a=g.guild.actor(s,id)
		s.p.pos=a.pos
		check(g.guild.join(g,id) and s.market.team==id,"Idle partner joins "+id)
		s.p.pos=Vector2(39,114)
		var d=a.pos.distance_to(s.p.pos)
		step(g,1.7)
		check(a.pos.distance_to(s.p.pos)<d and s.folk[id].jobs.is_empty(),"Physical following without new solo route "+id)
		check(g.council.local_chat(g,id,"等我") and s.folk[id].stance=="wait" and g.council.local_chat(g,id,"跟我走") and s.folk[id].stance=="","Stop and resume "+id)
		check(g.save() and World.new(g.vault.folder).s.market.team==id,"Party survives save "+id)
		g.guild.disband(g)
		check(s.market.team=="" and s.folk[id].jobs==["sleep"],"Released partner returns "+id)

class DecisionProbe:
	var supports_plans=true
	var supports_dialog=true
	var pending={}
	func ready_for_plan(): return true
	func request_plan(id,g,_message,kind):
		return id=="shi" and kind=="field" and g.plan_context(id,kind).get("options",{}).has("screen")

func resumption():
	var g=fresh()
	g.s.p.pos=g.guild.actor(g.s,"shi").pos
	g.guild.join(g,"shi")
	g.s.clock=9
	var boss=g.by_id("watcher")
	g.s.p.pos=boss.pos+Vector2.RIGHT
	g.guild.actor(g.s,"shi").pos=g.s.p.pos
	check(g.council.dispatch(g,DecisionProbe.new()),"Idle follower can make a field decision during a boss fight")
	g.guild.actor(g.s,"shi").hp=0
	check(g.guild.state(g,"shi")=="负伤求援" and g.council.local_chat(g,"shi","你准备去哪？") and "倒下" in g.radio.card.line,"Injured follower asks for aid")
	g.retreat(false)
	step(g,4.0)
	check(not g.s.folk.shi.lost and not g.s.folk.shi.jobs,"Returned companion recovers after sleep without medicine")

func errors_and_speech():
	var g=fresh()
	var ai=preload("res://ai.gd").new()
	ai.mode="mock"
	ai.source="mock"
	var f=g.s.folk.wu
	var ctx=g.plan_context("wu","chat","去哪里？")
	ctx.kind="chat"
	ctx.trigger="journey"
	ctx.message="去哪里？"
	ctx.allowed=ctx.options.keys()+["decline"]
	ai.pending={"world_id":g.s.world,"actor_id":"wu","request_id":"sample","plan_id":"1","save_epoch":ai.epoch,"version":f.agenda,"ttl":8,"context":ctx}
	ai.deadline=Time.get_ticks_msec()+8000
	ai.chat_serial=f.dialog_version
	var reply=ai.pending.duplicate(true)
	reply.erase("context")
	reply.merge({"say":"我想去花台。","action":"talk","source":"mock"})
	f.agenda+=1
	check(ai.valid(g,reply),"Ordinary speech survives a completed job")
	reply.action="seed"
	check(ai.invalid_reason(g,reply)=="plan_changed","Stale action rejected")
	reply.action="talk"
	f.dialog_version+=1
	check(ai.invalid_reason(g,reply)=="plan_changed","Newer conversation invalidates a delayed reply")
	reply.source=[]
	check(ai.invalid_reason(g,reply)=="bad_source","Malformed source rejected without crash")
	ai.receive(HTTPRequest.RESULT_SUCCESS,502,[],'{"code":"upstream_auth","detail":"private"}'.to_utf8_buffer(),"sample")
	check(ai.server_reason=="upstream_auth","Only approved server reason retained")
	for i in 25: ai.note_result(ai.pending,"bad_receipt")
	check(ai.outcomes.size()==24 and "private" not in str(ai.outcomes) and "去哪里" not in str(ai.outcomes),"Limited diagnostics exclude content")
	ai.free()

func _init():
	resumption()
	meetings()
	followers()
	errors_and_speech()
	print("PHASE23 pass=",passed," fail=",errors)
	quit(0 if errors==0 else 1)
