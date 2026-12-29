extends RefCounted
# The server admits two people at once per world. Both use the same
# validation code, but have independent HTTP lifetimes and request IDs.
const COOLDOWN=60000
const MAX_PLANS=4
const MAX_QUEUE=3
var second
var queue=[]
var plan_times=[]
var quiet_until=0
var next_major=0
# A cloud goal which actually failed has a single chance to be reconsidered
# ahead of routine work. The receipt is per world, actor and goal version.
var reviewed={}
var next_review=0
var rescan_at=0
var seen_review=false

func reconsider(g,id,rank):
	if rank not in [4,5] or Time.get_ticks_msec()<next_review: return false
	var f=g.s.folk[id]
	var arc=f.get("arc",{})
	return arc.get("state")=="review" and arc.get("origin")=="云端" and f.mind.mode=="" and f.mind.cloud_errors==0 and reviewed.get(id,[])!=[g.s.world,arc.version]

func review_due(g):
	if g==null or not g.s.has("folk") or Time.get_ticks_msec()<next_review: return false
	var now=Time.get_ticks_msec()
	if now>=rescan_at:
		rescan_at=now+500
		seen_review=false
		for id in g.s.folk:
			if reconsider(g,id,4):
				seen_review=true
				break
	return seen_review

var next_routine=0
var last_priority=[]
var priority_times=[]

# A real new event can use one early decision and one partner reply.
# The same stage never gets another paid turn after a timeout.
func urgent(g):
	if g==null or not g.s.has("currents") or not g.s.currents.open: return false
	var e=g.s.currents.open
	if e.phase not in ["scout","reply","review"] or last_priority==g.currents.stamp(g): return false
	var now=Time.get_ticks_msec()
	while priority_times and priority_times.front()<=now-180000: priority_times.pop_front()
	return priority_times.size()<3 and (not priority_times or e.phase=="reply" or (e.phase=="scout" and e.has("rethink")) or now-priority_times.back()>=15000)
var revisit={}
var last_expedition=-1
var last_rank=0
var negotiation=[]

# Give a reply its own opportunity only for the exact pair and round that
# started this proposal. A later counter or an unrelated turn cannot reuse it.
func paired(g):
	if g==null or not negotiation: return false
	var d=g.s.get("saga",{}).get("dialog",{})
	return d.get("step")=="reply" and negotiation==[g.s.world,d.seq,d.a,d.b]

# Daily work can proceed locally. Spend infrequent automatic turns on a new
# lead, a change of direction or a real negotiation. Never gate a letter.
func autonomous(primary):
	if primary.direct==null: return true
	return not primary.direct.manual_first and not primary.direct.letters_only()

func valuable(primary,g,id,rank):
	if primary.direct==null: return true
	var now=Time.get_ticks_msec()
	if not autonomous(primary): return false
	if rank in [8,9]: return urgent(g)
	if rank==7 and paired(g): return true
	if reconsider(g,id,rank): return true
	if now<next_major: return false
	if rank>=5.5:
		if rank==5.5 and now<last_expedition+55000 and last_expedition>=0: return false
		return now>=revisit.get(id,0)
	var f=g.s.folk[id]
	if rank<4 and not f.get("retry_route",false): return false
	return now>=next_routine and now>=revisit.get(id,0)

func spent_turn(primary,g,id,rank):
	if primary.direct==null: return
	if rank in [8,9]:
		last_priority=g.currents.stamp(g)
		priority_times.append(Time.get_ticks_msec())
		last_rank=rank
		# Advancing an investigation replaces the next routine turn.
		next_major=maxi(next_major,Time.get_ticks_msec()+120000)
		return
	if reconsider(g,id,rank):
		reviewed[id]=[g.s.world,g.s.folk[id].arc.version]
		next_review=Time.get_ticks_msec()+180000
	negotiation=[]
	if rank==7:
		var d=g.s.saga.dialog
		if d.get("step")=="open": negotiation=[g.s.world,d.seq,d.a,d.b]
	var now=Time.get_ticks_msec()
	var remaining=primary.direct.left_calls()
	var gap=115000 if remaining>40 else 150000 if remaining>20 else 205000
	if next_major==0: gap=28000
	next_major=now+gap
	next_routine=next_major+10000
	revisit[id]=now+maxi(85000,gap*2)
	last_rank=rank
	if rank==5.5: last_expedition=now

func setup(primary):
	second=primary.get_script().new()
	primary.add_child(second)
	primary.peer=second
	second.peer=primary
	second.outcomes=primary.outcomes
	second.reply.connect(func(line): primary.reply.emit(line))
	second.plan_resolved.connect(func(id,kind,ok):
		if ok:
			primary.source=second.source
			primary.failure=""
			primary.last_request_id=second.last_request_id
			primary.last_action=second.last_action
			primary.last_kind=second.last_kind
			primary.last_actor=second.last_actor
			primary.last_say=second.last_say
			primary.last_receipt=second.last_receipt.duplicate()
		primary.plan_resolved.emit(id,kind,ok))

func reset(reason):
	negotiation=[]
	queue.clear()
	second.invalidate(reason)
	second.direct=null
	second.url=""
	second.token=""
	second.session_ca=null
	second.quota_calls=-1
	second.quota_revision=-1
	second.mode=""
	second.trouble=0
	second.next_auto=0
	second.last_receipt={}
	second.last_say=""
	second.last_request_id=""

func prepare(primary):
	if second.pending.is_empty():
		for key in ["direct","url","token","session_ca","quota_calls","quota_revision","handshake_quota","mode","model_name","supports_plans","supports_dialog","supports_agents","supports_goals","roster","source","failure"]:
			second.set(key,primary.get(key))

func active(primary,id):
	for lane in [primary,second]:
		if lane.pending.get("actor_id","")==id: return true
	return false

func queued(id):
	return queue.any(func(row):return row.actor==id)

func available(primary,manual):
	if primary.mode=="" or primary.blocked(): return null
	prepare(primary)
	for lane in [primary,second]:
		if lane.pending.is_empty() and (manual or lane.ready_for_plan()): return lane
	return null

func planning(primary,g=null):
	if primary.get("direct")!=null and (not autonomous(primary) or (Time.get_ticks_msec()<next_major and not paired(g) and not urgent(g) and not review_due(g))): return null
	var now=Time.get_ticks_msec()
	if now<quiet_until or queue.any(func(row):return not active(primary,row.actor)): return null
	while plan_times and now-plan_times[0]>=COOLDOWN: plan_times.pop_front()
	if plan_times.size()>=MAX_PLANS: return null
	return available(primary,false)

func dispatched():
	var now=Time.get_ticks_msec()
	plan_times.append(now)
	quiet_until=now+1450

func launch(lane,g,id,line):
	if not lane.request_plan(id,g,line,"chat"): return false
	if g.s.folk[id].jobs.is_empty() and g.party.id(g)!=id:
		g.guild.pending[id]=g.s.clock+9.0
	return true

func team_snapshot(g,id):
	var q=g.s.get("saga",{})
	var d=q.get("dialog",{})
	var t=q.get("team",{})
	var social=[]
	if id in t.get("ids",[]) or t.get("player",false):
		social=[q.serial,t.lead,t.ids.duplicate(),t.player,t.phase]
	elif id in [d.get("a"),d.get("b")]: social=[d.seq,d.step]
	var shipping=[]
	for o in g.s.get("econ",{}).get("orders",[]):
		if id in o.crew or "player" in o.crew: shipping.append([o.id,o.stage])
	return [shipping,g.party.id(g),g.guild.partner(g,id),g.s.market.commission,g.s.get("reach",{}).get("task",""),social]

func ask(primary,g,id,line):
	if primary.rate_left()>0: return "limited"
	if primary.mode=="" or not primary.supports_dialog or primary.blocked(): return "invalid"
	if primary.direct!=null and primary.direct.manual_first and primary.flights(): return "busy"
	if queued(id): return "busy"
	# A second tap must not become a second paid turn. Different follow-ups
	# still wait for the first answer and rebuild their context at dispatch.
	for q in primary.flights():
		if q.actor_id==id and q.context.get("kind")=="chat" and q.context.message==line.strip_edges():
			return "busy"
	var lane=available(primary,true)
	if lane!=null and not active(primary,id) and queue.is_empty():
		return "sent" if launch(lane,g,id,line) else "invalid"
	if queue.size()>=MAX_QUEUE: return "busy"
	queue.append({"actor":id,"line":line,"world":g.s.world,"origin":g.get_instance_id(),
		"team":team_snapshot(g,id),"until":Time.get_ticks_msec()+6000})
	return "queued"

func failure(primary,lane,reason):
	# Never promote a queued question through a failed/uncertain turn.
	if reason in ["network","upstream_network","timeout","upstream_timeout","upstream_http","gateway","upstream_rate","ledger","quota","auth","upstream_auth","bad_usage","bad_response"] or (lane.direct!=null and lane.direct.blocked()):
		if queue:
			queue.clear()
			primary.reply.emit("模型限流，排队消息未发出，请稍后再试" if reason=="upstream_rate" else "连接或用量异常，排队消息未发出")
	if lane.mode=="" or reason in ["quota","auth","upstream_auth","bad_source"]:
		var message=lane.failure
		primary.invalidate()
		primary.offline(message if message!="" else "请重新验证")
	elif lane.code!=200 and lane.source=="fallback" and primary.mode!="":
		primary.failure=lane.failure
		primary.source="fallback"
		# The two lanes share automatic backoff.
		quiet_until=maxi(quiet_until,lane.next_auto)

func poll(primary,g):
	if primary.get_tree().paused: return
	# Process an account rejection before any same-frame success on its peer.
	for lane in ([second,primary] if second.account_error() else [primary,second]):
		if lane.pending.is_empty(): continue
		var reason=lane.poll(g)
		if reason!=null and reason!="world_changed": failure(primary,lane,reason)
	if primary.mode=="":
		queue.clear()
		return
	for entry in queue.duplicate():
		if entry.world!=g.s.world or entry.origin!=g.get_instance_id():
			queue.erase(entry)
		elif entry.until<=Time.get_ticks_msec():
			queue.erase(entry)
			primary.reply.emit("未发出 · "+g.guild.tag(entry.actor)+"还在忙，请稍后再试")
		elif entry.team!=team_snapshot(g,entry.actor):
			queue.erase(entry)
			primary.reply.emit(g.guild.tag(entry.actor)+" · 同行或委托有变，消息未发出")
		elif not active(primary,entry.actor):
			var lane=available(primary,true)
			if lane==null: continue
			queue.erase(entry)
			if not launch(lane,g,entry.actor,entry.line): primary.reply.emit("情形已变，消息未发出")
