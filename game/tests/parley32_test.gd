extends SceneTree
# Offline action, speaker and envelope tests. No model, network or real-world claims.
const World=preload("res://expedition.gd")
const Advisor=preload("res://ai.gd")
var passed=0
var failed=0

class Probe:
	var pending={}
	var supports_plans=true
	var supports_dialog=true
	var log=[]
	func ready_for_plan(): return true
	func request_plan(id,g,_line,kind):
		log.append([id,kind])
		return g.plan_context(id,kind).get("status",{}).has("negotiation")

func check(ok,label):
	print("PASS " if ok else "FAIL ",label)
	if ok: passed+=1
	else: failed+=1

func fresh():
	var g=World.new("user://parley32-"+Crypto.new().generate_random_bytes(10).hex_encode())
	g.s.reach.seed=71
	for i in 400:
		g.tick(0.04,Vector2.ZERO,false)
		if g.tales.speaker(g)!="": break
	return g

func envelope(ai,g,id,choice):
	var ctx=g.plan_context(id,"field")
	ctx.kind="field"
	ctx.trigger="journey"
	ctx.allowed=ctx.options.keys()+["decline"]
	ctx.protocol=2
	ai.mode="mock"
	ai.deadline=Time.get_ticks_msec()+8000
	ai.pending={"world_id":g.s.world,"actor_id":id,"request_id":"offline","plan_id":"1","save_epoch":ai.epoch,"version":ctx.revision,"ttl":8,"context":ctx.duplicate(true)}
	var r=ai.pending.duplicate(true)
	r.erase("context")
	r.merge({"say":"我先看看缺什么。","action":choice,"source":"mock"})
	return r

func wait_for(g,step):
	for i in 160:
		if g.tales.speaker(g)!="" and g.s.saga.dialog.step==step: return true
		g.tick(.04,Vector2.ZERO,false)
	return false

func opening(g):
	var s=g.s
	var p=g.council.parley
	var d=s.saga.dialog
	var a=d.a
	var b=d.b
	var c=g.plan_context(a,"field")
	check(g.tales.speaker(g)==a and g.tales.held(g,b),"An autonomous encounter appoints a speaker without player action")
	check(c.options.has_all(["claim","rally"]) and c.status.negotiation["发言对象"]==g.guild.tag(b),"Offer has alternatives and a named addressee")
	check(c.status.actual_partner=="无","An invitation cannot assert membership")
	check(g.plan_context(b,"field").is_empty() and g.plan_context(a).is_empty(),"Listener cannot initiate or take off mid-conversation")
	var listener=g.plan_context(b,"chat","一起走").options
	check(listener.size()==1 and listener.has("talk"),"Player cannot make the other person consent")
	check(p.options(g,a).has("decline") and not p.options(g,b),"Only the current speaker can decline")
	var probe=Probe.new()
	g.council.field_backoff[a]=s.clock+60
	check(g.council.dispatch(g,probe) and probe.log==[[a,"field"]],"Live encounter gets priority before ordinary travel")
	check(g.guild.pending.has(a) and not g.council.dispatch(g,probe),"Hold the speaker while a decision is in flight")
	var ai=Advisor.new()
	var r=envelope(ai,g,a,"rally")
	check(ai.valid(g,r),"Offer remains valid during deliberation")
	s.folk[b].rations+=1
	check(ai.invalid_reason(g,r)=="facts_changed","Counterparty's resources changed")
	s.folk[b].rations-=1
	s.folk[a].trust[b]=s.folk[a].trust.get(b,0)+1
	check(ai.invalid_reason(g,r)=="facts_changed","Changed trust invalidates intent")
	s.folk[a].trust[b]-=1
	s.saga.event.serial+=1
	check(not ai.valid(g,r),"Offer cannot be moved to another incident")
	s.saga.event.serial-=1
	d.seq+=1
	check(not ai.valid(g,r),"A new conversation cannot inherit an old offer")
	d.seq-=1
	d.until=s.clock
	check(not ai.valid(g,r),"Deadline is exclusive")
	ai.free()
	g.council.resolved(g,a,"field",false)
	check(a not in g.guild.pending and p.rank(g,a)==0,"Do not retry failed deliberation indefinitely")

func agreement(g):
	var s=g.s
	var a=s.saga.dialog.a
	var b=s.saga.dialog.b
	var offer="我想领队，多拿一份，愿同行吗？"
	check(not g.accept_plan(b,"agree","愿同行。","模拟","field"),"Cannot sign a nonexistent proposal")
	check(g.accept_plan(a,"claim",offer,"模拟","field"),"Speaker can propose leader-weighted shares")
	if not wait_for(g,"reply"):
		check(false,"Waiting for listener")
		return
	var c=g.plan_context(b,"field")
	check(c.status.negotiation["对方原话"]==s.folk[a].dialog.back().text and "两份" in s.folk[a].dialog.back().text and c.status.negotiation["对方来源"]=="模拟","Listener receives confirmed terms and source")
	check("两份" in c.options.agree and "平分" in c.options.counter,"A real change to the proposed split is possible")
	check(not g.accept_plan(a,"agree","就这么办。","模拟","field"),"No self-acceptance")
	check(g.accept_plan(b,"counter","不如均分？","模拟","field"),"Listener can counter")
	if not wait_for(g,"counter"):
		check(false,"Waiting for counteroffer")
		return
	c=g.plan_context(a,"field")
	check(c.options.size()==1 and c.options.has("agree") and "平分" in c.options.agree,"No counteroffer loop")
	check(not s.saga.team,"No team until the first speaker signs")
	check(g.accept_plan(a,"agree","好，咱们平分。","模拟","field"),"Sign the new terms")
	check(s.saga.team.get("split")=="equal" and s.saga.team.get("ids",[]).has(a) and s.saga.team.get("ids",[]).has(b),"Persist agreed terms")
	var ctx=g.plan_context(b,"chat","和谁同行")
	check(g.guild.tag(a) in ctx.status.actual_partner and not ctx.status.with_player and ctx.options.size()==1 and ctx.options.has("talk"),"Facts distinguish an expedition from membership of the player")
	check(not g.accept_plan(a,"agree","再签一次。","模拟","field"),"An agreement cannot be applied twice")
	var t=World.new(g.vault.folder)
	check(t.s.saga.team==s.saga.team,"Reload preserves the agreement and its exact roster")

func trading(g):
	var s=g.s
	var p=g.council.parley
	var d=s.saga.dialog
	var a=s.folk[d.a]
	var b=s.folk[d.b]
	a.rations=2
	b.rations=0
	b.coin=1
	check(p.options(g,d.a).has("barter"),"A stocked seller can propose terms")
	b.coin=0
	check(not p.options(g,d.a).has("barter"),"No proposal for an insolvent buyer")
	b.coin=1
	check(g.accept_plan(d.a,"barter","一份粮换一文。","模拟","field"),"A trade is a proposal")
	if not wait_for(g,"reply"):
		check(false,"Waiting for proposed trade")
		return
	check(a.rations==2 and b.coin==1 and not s.saga.team,"No advance charge")
	var who=d.b
	check(g.accept_plan(who,"decline","我不想换。","模拟","field"),"Buyer can decline without entering a team")
	check(a.rations==2 and b.coin==1 and not s.saga.team,"Refusal conserves resources")
	check(not g.accept_plan(who,"agree","又同意了。","模拟","field"),"Refusal cannot be overwritten by an old acceptance")

func instruction(g):
	var s=g.s
	var d=s.saga.dialog
	var a=d.a
	var b=d.b
	var key=g.study.START[a]
	var choice="teach_"+key
	var p=g.council.parley
	var ai=Advisor.new()
	ai.start_pool()
	ai.mode="mock"
	ai.supports_dialog=true
	p.observe(ai)
	check(p.waiting(g,a),"A live channel has a bounded opportunity to decide")
	for i in ai.pool.MAX_PLANS: ai.pool.dispatched()
	p.observe(ai)
	check(not p.waiting(g,a),"Plan budget exhausted opens local fallback")
	var f=s.folk[a]
	check(p.options(g,a).has(choice),"Learner is eligible for a spell the teacher actually knows")
	f.trust[b]=-1
	check(not p.options(g,a).has(choice),"Bad relations can withhold instruction")
	f.trust[b]=0
	check(g.accept_plan(a,choice,"我可以带你练一招。","模拟","field"),"Offer a specific lesson")
	check(key not in g.study.skills(g,b),"An offer alone transfers no knowledge")
	var r=envelope(ai,g,b,"agree")
	check(ai.valid(g,r),"Listener may accept this lesson")
	d.line="另一个问题。"
	check(not ai.valid(g,r),"Listener must answer the same interlocutor's utterance")
	d.line=s.folk[a].dialog.back().text
	check(g.accept_plan(b,"counter","我们改一下分成吧。","模拟","field"),"A lesson can accompany a counteroffer")
	var ctx=g.plan_context(a,"field")
	check(g.study.NAMES[key] in ctx.options.agree and "两份" in ctx.options.agree,"New cut preserves the proposed lesson")
	check(g.accept_plan(a,"agree","好，先练这一招。","模拟","field"),"Both parties commit to the lesson")
	check(key in g.study.skills(g,b) and s.folk[b].focus_skill==key,"Student can prepare the new spell for battle")
	var people=g.plan_context(b,"chat","谁教会了你？").status.relationships
	check(g.study.NAMES[key] in people[g.guild.tag(a)]["向对方学过"],"Answer is grounded in the relationship ledger")
	ai.free()

func _init():
	var g=fresh()
	check(g.tales.speaker(g)!="","New game has a live meeting")
	if failed==0:
		opening(g)
		agreement(fresh())
		trading(fresh())
		instruction(fresh())
	print("PARLEY32 pass=",passed," fail=",failed)
	quit(1 if failed else 0)
