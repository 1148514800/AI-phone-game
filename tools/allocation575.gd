extends "res://tests/ai573.gd"
# The inherited Stub intercepts all POSTs. No provider or real meter is used.
func run():
	DirAccess.make_dir_recursive_absolute(folder)
	var p=client("limits")
	var ai=advisor(p)
	var pool=ai.pool
	var g=World.new(folder+"/world")
	var s=g.s
	s.clock=125.0
	s.folk.shi.at=0.0
	s.folk.shi.rations=2
	if s.has("first"): s.first.active=false
	p.config.calls=2
	check(p.left_calls()==2 and p.reserve_letters()==1,"only the last of two calls is reserved")
	check(g.council.dispatch(g,ai,"shi") and p.posts==1,"dispatch automatic field investigation")
	var q=ai.pending
	check(q.context.kind=="field" and q.context.status.has("inquiry") and "seek_rill" in q.context.allowed,"direct codec receives optional routes")
	answer(ai,{"action":"seek_rill","say":"我想去查鱼骨刻痕。"})
	pool.poll(ai,g)
	check(ai.outcomes.back().reason=="ok" and ai.outcomes.back().choice=="seek_rill" and ai.outcomes.back().survey and s.folk.shi.jobs==["seek_rill","trace_rill","sleep"],"synthetic direct reply reaches validated guild queue")
	check(p.letters_only() and not p.blocked() and pool.planning(ai,g)==null and p.posts==1,"manual reserve blocks further planning on both lanes")
	check(pool.ask(ai,g,"mi","你有何打算？")=="sent","manual message can spend final call")
	var lane=ai if ai.pending else ai.peer
	answer(lane,{"action":"talk","say":"我先去看一眼药圃。"})
	pool.poll(ai,g)
	check(p.posts==2 and p.usage.calls==2 and p.usage.inflight==0 and p.usage.uncertain==0,"both replies settled exactly once")
	check(not g.council.dispatch(g,ai,"mi") and pool.ask(ai,g,"mi","你还好吗？")=="invalid" and p.posts==2,"exhaustion stops both manual and automatic sends")
	var restored=client("limits")
	var ok=restored.load_meter()
	restored.config=p.config.duplicate()
	check(ok and restored.blocked() and restored.left_calls()==0 and restored.usage.spent==p.usage.spent,"cold meter preserves cap and spend")
	ai.free()
	negotiation_budget()
	print("ALLOCATION575 checks=",checks," failures=",errors)
	quit(int(errors>0))

func negotiation_budget():
	var p=client("offer")
	var ai=advisor(p)
	var pool=ai.pool
	var g=World.new(folder+"/offer-world")
	var d={"step":"open","seq":23,"a":"mi","b":"shi"}
	g.s.saga.dialog=d
	pool.spent_turn(ai,g,"mi",7)
	check(not pool.paired(g) and not pool.valuable(ai,g,"shi",7),"waiting to open a negotiation cannot reuse a turn")
	d.step="reply"
	check(pool.paired(g) and pool.valuable(ai,g,"shi",7) and not pool.valuable(ai,g,"shi",5.5),"only the paired reply can pass the soft gap")
	d.seq+=1
	check(not pool.paired(g) and not pool.valuable(ai,g,"shi",7),"later negotiation cannot reuse this reply slot")
	d.seq-=1
	d.b="tao"
	check(not pool.paired(g),"different pair cannot reuse reply slot")
	d.b="shi"
	pool.dispatched()
	check(pool.planning(ai,g)==null,"reply still honors short inter-send pause")
	pool.quiet_until=0
	for i in pool.MAX_PLANS-1: pool.plan_times.append(Time.get_ticks_msec())
	check(pool.planning(ai,g)==null,"reply cannot bypass the rolling minute ceiling")
	pool.plan_times.clear()
	p.config.calls=1
	check(pool.planning(ai,g)==null and not pool.valuable(ai,g,"shi",7) and p.posts==0,"a reserved last call still takes precedence")
	p.config.calls=60
	p.manual_first=true
	check(pool.planning(ai,g)==null and not pool.valuable(ai,g,"shi",7) and p.posts==0,"manual recovery remains mandatory")
	ai.free()
