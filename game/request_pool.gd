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

func planning(primary):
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
