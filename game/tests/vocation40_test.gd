extends SceneTree
# Exercise the real pool, request builder, envelope validator, polling and
# transactional game actions. Intercept transport so this script is offline.
const World=preload("res://expedition.gd")
const Vocation=preload("res://vocation.gd")
var passed=0
var failed=0

class Channel extends "res://ai.gd":
	func dispatch(g,id,plan,version,context):
		started=Time.get_ticks_msec()
		deadline=started+8000
		pending={"world_id":g.s.world,"actor_id":id,"request_id":"offline-"+id,
			"plan_id":plan,"save_epoch":epoch,"version":version,"ttl":8,"context":context.duplicate(true)}
		code=200
		return true
	func respond(choice,words):
		candidate=pending.duplicate(true)
		candidate.erase("context")
		candidate.merge({"action":choice,"say":words,"source":"mock"})

func check(ok,label):
	if ok: passed+=1
	else: failed+=1
	print("PASS " if ok else "FAIL ",label)

func fresh():
	var g=World.new("user://careers40-"+Crypto.new().generate_random_bytes(10).hex_encode())
	g.s.reach.seed=71
	return g

func channel(g):
	var ai=Channel.new()
	root.add_child(ai)
	ai.start_pool()
	ai.mode="mock"
	ai.supports_dialog=true
	ai.supports_plans=true
	ai.plan_resolved.connect(func(id,kind,ok):g.council.resolved(g,id,kind,ok))
	return ai

func careers():
	var g=fresh()
	var s=g.s
	var v=g.council.vocation
	check(Vocation.valid(s) and s.careers.keys().size()==g.guild.IDS.size(),"Registered persistent initial aims")
	for id in g.guild.IDS:
		check(v.progress(g,id)==0 and v.info(g,id)==g.plan_context(id,"chat","志向").status.career,"Identity, objective and actual counters "+id)
	var legacy=s.duplicate(true)
	legacy.erase("careers")
	check(Vocation.valid(legacy) and g.vault.write(legacy),"Accept a journey without the new section")
	var restored=World.new(g.vault.folder)
	check(restored.s.careers==s.careers,"Migrate using existing knowledge as the baseline")
	for row in [["focus","money"],["since",INF],["due",-1],["serial",2.5],["source","unknown"],["baseline",-1]]:
		var broken=s.duplicate(true)
		broken.careers.shi[row[0]]=row[1]
		check(not Vocation.valid(broken),"Reject malformed "+row[0])
	var missing=s.duplicate(true)
	missing.careers.erase("tao")
	check(not Vocation.valid(missing),"Reject partial careers")
	var f=s.folk.shi
	f.trips=1
	var opts={"survey":"勘察","east_reed":"割穗","supply":"送粮","book_frost":"读简"}
	for pair in [["venture","east_reed"],["research","book_frost"],["trade","supply"]]:
		v.decide(g,"shi",pair[0],"模拟")
		check(v.choose(g,"shi",opts,"survey")==pair[1],"Same offers, different itinerary for "+pair[0])
	check(v.choose(g,"shi",{"sleep":"休养"},"sleep")=="sleep","Keep urgent recovery")
	v.decide(g,"shi","research","模拟")
	check(g.study.learn(g,"shi","gale") and v.progress(g,"shi")==1,"Learning changes the goal once")
	check(not g.study.learn(g,"shi","gale") and v.progress(g,"shi")==1,"No credit for a repeated claim")
	check(g.study.study_hint(g,"shi","gale") and v.progress(g,"shi")==v.target(g,"shi"),"Real notes complete the second milestone")
	check(g.save() and World.new(g.vault.folder).s.careers==s.careers,"Save and reload preserve career source and baseline")
	var n=s.careers.shi.serial
	s.clock=s.careers.shi.due+25
	v.tick(g)
	check(s.careers.shi.serial>n and v.progress(g,"shi")==0,"Local planner actually starts another cycle without a channel")
	check(g.council.local_chat(g,"shi","你以后的志向呢？") and v.info(g,"shi") in g.radio.card.line,"Local questions use the current record")

func dispatch_review():
	var g=fresh()
	var s=g.s
	var v=g.council.vocation
	var ai=channel(g)
	s.clock=36.0
	check(g.council.dispatch(g,ai),"Dispatch a strategic decision before ordinary routes")
	var q=ai.pending
	if not q:
		ai.free()
		return
	var id=q.actor_id
	check(q.context.kind=="field" and q.context.status.has("horizon") and q.context.options.has_all(["career_trade","career_research","career_venture"]) and "decline" in q.context.allowed,"Bounded career alternatives on protocol 2")
	check(q.context.status.horizon["待运货物"] and JSON.stringify(q).to_utf8_buffer().size()<4096,"Compact request includes actual open lots")
	check(id in g.guild.pending and v.candidate(g)=="" and ai.pool.plan_times.size()==1,"Single in-flight review spends a shared slot")
	ai.respond("agree","让我接单。")
	check(ai.invalid_reason(g,ai.candidate)=="invalid_action","A field review cannot consent to a party")
	ai.respond("career_trade","我想做买卖。")
	check(ai.valid(g,ai.candidate),"Legal strategic response")
	s.careers[id].serial+=1
	check(ai.invalid_reason(g,ai.candidate)=="facts_changed","A new review cannot inherit a stale decision")
	s.careers[id].serial-=1
	s.econ.orders[0].stage="pickup"
	check(ai.invalid_reason(g,ai.candidate)=="facts_changed","An intervening order change invalidates the old offer")
	s.econ.orders[0].stage="open"
	ai.pool.poll(ai,g)
	check(ai.outcomes.back().reason=="ok" and ai.last_action=="career_trade" and s.careers[id].source=="模拟","Response accepted and journalled after main-loop validation")
	check(v.candidate(g)=="" and id not in g.guild.pending,"No immediate repeat, no reservation leak")
	var o=g.society.assignment(g,id)
	check(o and o.stage=="pickup" and v.progress(g,id)==0 and g.society.busy(g,id),"Trade focus starts a physical shipment, no credit in advance")
	if o:
		check(not g.council.parley.held(g,id) and g.council.priority(g,id)==0 and not g.plan_context(id,"field"),"No parley or detours for a working courier")
		var ctx=g.plan_context(id,"chat","送到哪儿？")
		check(ctx.options.size()==1 and ctx.options.has("talk") and ctx.status.shipment["编号"]==o.id and ctx.status.shipment["总运费"]==o.fee,"Courier can talk about the correct shipment")
		var reload_world=World.new(g.vault.folder)
		check(reload_world.s.careers==s.careers and reload_world.society.assignment(reload_world,id)==o,"One save contains the chosen role and accepted shipment")
		for i in 2600:
			g.tick(.04,Vector2.ZERO,false)
			if not g.society.busy(g,id): break
		check(v.progress(g,id)==1 and s.society.earned[id]>0,"Only a real delivery advances the trade goal")
	ai.free()

func refusal_and_failure():
	for mode in ["decline","failure","stale"]:
		var g=fresh()
		var ai=channel(g)
		g.s.clock=36.0
		g.council.dispatch(g,ai)
		var id=ai.pending.actor_id
		var old=g.s.duplicate(true)
		if mode=="failure": g.vault.folder+="/absent"
		if mode=="stale": g.s.folk[id].agenda+=1
		ai.respond("decline" if mode=="decline" else "career_trade","钱先付我，才给你送货。")
		ai.pool.poll(ai,g)
		var s=g.s
		check(s.econ==old.econ and s.society==old.society and not g.society.busy(g,id),"No phantom cargo or escrow on "+mode)
		check(id not in g.guild.pending and g.council.vocation.reviewing=="","Reservation released on "+mode)
		if mode=="decline":
			var f=s.folk[id]
			check(ai.outcomes.back().reason=="ok" and s.careers[id].focus==old.careers[id].focus and f.refuse==0 and f.agenda==old.folk[id].agenda and f.jobs==old.folk[id].jobs,"Decline preserves agenda, career and availability")
			check("钱先付我" not in g.radio.card.line,"No counterpromise in a declined review")
		else: check(s.careers==old.careers and not g.radio.card and ai.outcomes.back().reason!="ok","Reject uncommitted roles on "+mode)
		ai.free()

func negotiation():
	var g=fresh()
	var s=g.s
	s.reach.seed=819957
	for i in 200:
		g.tick(0.04,Vector2.ZERO,false)
		if g.tales.speaker(g)!="": break
	var d=s.saga.dialog
	if not d:
		check(false,"Missing live negotiation")
		return
	var a=d.a
	var b=d.b
	check(a=="tao" and b=="wu","Replay the original seller and buyer")
	s.folk[a].rations=3
	s.folk[b].coin=4
	check(g.accept_plan(a,"barter","我愿意换粮。","模拟","field"),"Propose a conditional exchange")
	s.clock=6.0
	var ai=channel(g)
	check(g.council.dispatch(g,ai) and ai.pending.actor_id==b and ai.pending.context.status.has("negotiation"),"Live negotiation outranks an eligible strategic review")
	ai.respond("counter","我领队，换粮照旧。")
	ai.pool.poll(ai,g)
	var line=g.radio.card.line
	check(ai.outcomes.back().reason=="ok" and "我领队" in ai.last_say and "我领队" not in line,"Retain the transport reply separately from the screen")
	check("陶茵领队" in line and "两份" in line and "陶茵出一份干粮" in line and "乌澈付一枚铜钱" in line and line.length()<=36,"Screen shows unchanged leader, changed shares and actual exchange")
	check(line==s.dispatch_log.back().line and line==s.folk[b].dialog.back().text and line in s.saga.log[0].text,"Radio and both journals agree")
	check(g.accept_plan(a,"decline","两份太多，只给领队三份，你钱照付。","模拟","field"),"Decline the counteroffer")
	line=g.radio.card.line
	check("不" in line and "三份" not in line and "钱" not in line and line==s.folk[a].dialog.back().text,"Refusal contains no invented price or promise")
	check(not s.saga.team and not s.saga.dialog and s.folk[a].rations==3 and s.folk[b].coin==4,"Refusal changes neither roster nor inventory")
	ai.free()

func opening_budget():
	# Advance 30 game seconds at 60 Hz with a simulated 0.6 s transport.
	# Mirror the two lane cooldowns and quiet interval on this test clock.
	var g=fresh()
	var ai=channel(g)
	g.plan_request=func(id):return g.council.dispatch(g,ai,id)
	var lanes=[ai,ai.pool.second]
	var started={}
	var next={}
	var quiet=0.0
	var reviews=[]
	var log=[]
	for i in 1800:
		var now=g.s.clock
		var wall=Time.get_ticks_msec()
		for lane in lanes:
			lane.next_auto=wall+roundi(1000.0*(next.get(lane,0.0)-now))
			if lane.pending and started.get(lane,now)+0.60<=now:
				var ctx=lane.pending.context
				var action=ctx.options.keys()[0]
				if ctx.status.has("horizon"):
					action="career_research"
					reviews.append(now)
				elif ctx.status.has("negotiation"):
					action="counter" if "counter" in ctx.options else ("agree" if "agree" in ctx.options else "rally")
				lane.respond(action,"先按这份计划试试。")
				started.erase(lane)
		ai.pool.quiet_until=wall+roundi(1000.0*(quiet-now))
		ai.pool.poll(ai,g)
		g.council.tick(g,ai)
		g.tick(1.0/60.0,Vector2.ZERO,false)
		for lane in lanes:
			if not lane.pending or lane in started: continue
			started[lane]=now
			quiet=now+1.45
			next[lane]=now+lane.EVENT_COOLDOWN/1000.0
			var q=lane.pending
			log.append([snapped(now,0.01),q.actor_id,q.context.options.keys()[0]])
	print("Simulated opening ",log," reviews=",reviews)
	check(reviews.size()==1 and reviews.front()<30.0 and ai.pool.plan_times.size()<=ai.pool.MAX_PLANS,"One long-term review inside the shared opening budget")
	check(g.s.saga.team and ai.outcomes.all(func(row):return row.reason=="ok"),"Negotiation and career requests coexist on the two lanes")
	g.plan_request=Callable()
	ai.free()

func freight_window():
	var g=fresh()
	var s=g.s
	s.clock=15.0
	var ai=channel(g)
	g.council.dispatch(g,ai)
	var id=ai.pending.actor_id
	ai.respond("career_trade","我想先等运单。")
	ai.pool.poll(ai,g)
	var due=s.careers[id].bid_at
	check(due>28 and due<=36 and s.folk[id].at==due and not g.society.busy(g,id),"Wait for opening without reserving stock")
	check(g.council.priority(g,id)==0 and ai.pool.plan_times.size()==1,"Wait adds no request")
	var h=World.new(g.vault.folder)
	h.s.clock=due
	h.council.vocation.tick(h)
	check(h.society.busy(h,id) and h.s.careers[id].bid_at==0,"A saved plan may bid once at opening time")
	s.clock=due
	s.folk[id].refuse=due+12
	g.council.vocation.tick(g)
	check(not g.society.busy(g,id) and s.careers[id].bid_at==0 and s.folk[id].refuse==due+12,"An intervening refusal cancels the attempt")
	ai.free()

func _initialize():
	call_deferred("run")

func run():
	careers()
	dispatch_review()
	refusal_and_failure()
	negotiation()
	opening_budget()
	freight_window()
	print("VOCATION40 pass=",passed," fail=",failed)
	quit(1 if failed else 0)
