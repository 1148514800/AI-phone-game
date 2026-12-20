extends SceneTree
# Separate adversarial fixtures. Natural autonomous tests remain in cloud20_field.gd.
const Expedition=preload("res://expedition.gd")
const AI=preload("res://ai.gd")
var ai=AI.new()
var failures=0

func _initialize():
	call_deferred("run")

func expect(ok,summary):
	print("PASS " if ok else "FAIL ",summary)
	if not ok: failures+=1

func finish():
	ai.invalidate()
	print("Offline guard failures=",failures)
	quit(int(failures!=0))

func wait_response():
	var end=Time.get_ticks_msec()+5000
	while ai.candidate==null and Time.get_ticks_msec()<end:
		await process_frame
	return ai.candidate

func run():
	root.add_child(ai)
	var g=Expedition.new("user://guard-"+Crypto.new().generate_random_bytes(10).hex_encode())
	var url=OS.get_environment("MT_TEST_URL")
	var token=OS.get_environment("MT_TEST_TOKEN")
	expect(ai.configure(url,token),"Loopback Mock initialized")
	var end=Time.get_ticks_msec()+5200
	while ai.source=="checking" and Time.get_ticks_msec()<end:
		await process_frame
	expect(ai.mode=="mock" and ai.supports_plans,"Mock advertises five travellers")
	if failures: return finish()
	expect(not ai.request_plan("shi",g),"Ignore plan before scheduled start")
	g.s.clock=g.s.folk.shi.at
	var before=g.s.duplicate(true)
	expect(ai.request_plan("shi",g) and not ai.party_busy(),"Independent plan uses no companion lock")
	expect(not ai.request_plan("shi",g),"No concurrent automatic dispatch")
	var reply=await wait_response()
	expect(reply is Dictionary and ai.valid(g,reply) and g.s==before,"HTTP receipt itself changes no state")
	if failures: return finish()
	var safe=true
	for key in ["actor_id","request_id","world_id","save_epoch","plan_id","source","action","ttl","version"]:
		var bad=reply.duplicate(true)
		bad[key]={"actor_id":"mi","source":"cloud","action":"seed","ttl":1,"version":7331}.get(key,"other")
		if ai.valid(g,bad): safe=false
	expect(safe,"Authenticated envelopes reject actor, world, request, source, action, timing and revision mismatch")
	g.s.world="fresh"
	expect(not ai.valid(g,reply),"Reject world changes after request")
	g.s.world=before.world
	g.s.folk.shi.revision+=1
	expect(not ai.valid(g,reply),"Reject replanned actor")
	g.s.folk.shi.revision-=1
	g.s.folk.shi.known.append(reply.action.trim_prefix("invite_"))
	expect(not ai.valid(g,reply),"Reject option when objective no longer available")
	g.s.folk.shi.known.clear()
	g.s.folk.mi.revision+=1
	expect(ai.valid(g,reply),"Other actors remain free to replan")
	ai.deadline=Time.get_ticks_msec()-1
	expect(not ai.valid(g,reply),"Discard expired proposal")
	ai.poll(g)
	expect(g.s.folk.shi.jobs.is_empty(),"No expired effects applied")
	# Manual decline must survive the original scout offer retry and slot reload.
	g.s.p.pos=g.CAMP
	expect(g.meet(true,35),"Companion fixture available")
	g.s.p.pos=Vector2(54,88)
	g.s.x.pos=Vector2(55,88)
	var data=g.perception()
	expect(data.scout_target=="pipe","Nearby evidence exists to exercise local takeover")
	g.record("agreement-old","之前守住了署名约定",true)
	for j in 10: g.record("routine"+str(j),"一段普通经历",true)
	expect(ai.request(g,"署名的事情你怎么看？") and ai.party_busy(),"Manual message has priority")
	expect("之前守住了署名约定" in ai.pending.context.memories,"Retrieve older related fact beyond recent events")
	reply=await wait_response()
	g.record("elsewhere","远处发生了和队伍无关的事",false)
	expect(reply is Dictionary and ai.valid(g,reply) and reply.action=="decline","A separate traveller does not stale valid refusal")
	if failures: return finish()
	ai.poll(g)
	var stop=g.s.ai_cool
	g.scout.finish(g)
	expect(g.s.ai_cool>=stop,"Finishing an earlier task cannot erase a refusal")
	for i in 32:
		g.scout.think(g)
		g.s.clock+=0.5
	expect(g.s.mode=="follow" and stop>g.s.clock and g.save(),"Local scouting respects manual decline")
	var copy=Expedition.new(g.vault.folder)
	copy.scout.think(copy)
	expect(copy.s.mode=="follow" and copy.s.ai_cool>=stop,"Decline survives reload")
	ai.configure("","")
	expect(ai.mode=="" and not ai.supports_plans and ai.token=="","Disconnect releases account and capabilities")
	finish()
