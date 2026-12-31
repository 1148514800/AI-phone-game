extends SceneTree
# This driver selects synthetic situations, never a model choice or a reward.
# A refusal and a mid-route inventory transfer are controlled interventions.
const Game=preload("res://expedition.gd")
const Brain=preload("res://ai.gd")
class Audit extends "res://direct_client.gd":
	var reply=""
	func receive(result,status,headers,body,ai,id):
		if result==HTTPRequest.RESULT_SUCCESS and status==200 and id==ai.pending.get("request_id"):
			var data=ai.decoded(result,status,body)
			if data.get("choices") is Array and data.choices:
				var text=data.choices[0].get("message",{}).get("content","")
				if text is String and not contains_key(text): reply=text
		super(result,status,headers,body,ai,id)

var ai=Brain.new()
var p=Audit.new()
var dir=""
var trace
func _initialize(): run.call_deferred()
func record(row):
	row.meter=p.usage.duplicate()
	var line=JSON.stringify(row)
	if p.contains_key(line): quit(8); return
	trace.store_line(line)
	trace.flush()
	print("RC60 ",p.usage.calls," ",row.get("type")," ",row.get("verdict",""))
func observe(g,id):
	var f=g.s.folk[id]
	return {"t":g.s.clock,"jobs":f.jobs.duplicate(),"rations":f.rations,"hp":g.guild.actor(g.s,id).hp,
		"reported":g.s.voyages.reports.get(id,{}).duplicate(),"trust":f.trust.get("player",0),
		"recent":f.mem.slice(-3).duplicate(true),"location":g.guild.actor(g.s,id).pos}
func decision(g,id,text=""):
	if p.blocked() or ai.pending or p.usage.calls>=p.config.calls: return ""
	while text=="" and ai.next_auto>Time.get_ticks_msec(): await process_frame
	p.reply=""
	var before=observe(g,id)
	if not ai.request_plan(id,g,text,"field"):
		record({"type":"no dispatch","actor":id,"question":text,"before":before})
		return ""
	var ctx=ai.pending.context.duplicate(true)
	var key=ai.pending.request_id
	while not ai.pending.is_empty():
		await process_frame
		ai.poll(g)
	var receipt=ai.outcomes.back()
	var accepted=receipt.reason=="ok" and ai.last_request_id==key
	record({"type":"chat" if text else "decision","actor":id,"question":text,"before":before,
		"allowed":ctx.options,"evidence":ctx.status.get("inquiry",ctx.status.get("同行现场",{})),
		"raw":p.reply,"verdict":receipt.reason,"ms":receipt.ms,"accepted":accepted,"after":observe(g,id)})
	return ai.last_action if accepted else ""
func exercise(id,drain):
	var g=Game.new(dir+"/"+id+str(drain))
	var s=g.s
	var f=s.folk[id]
	# A synthetic, experienced traveller at the inn, familiar with this adventurer.
	f.trips=3
	f.rations=8
	s.clock=800
	s.market.season=5
	s.p.pos=g.guild.actor(s,id).pos
	f.trust.player=3
	f.at=798
	if not g.voyages.proposal(g,id):
		record({"type":"no offer","actor":id})
		return
	var choice=await decision(g,id)
	if not "voy_" in choice: return
	var refused=false
	var moved=false
	var failed=false
	var again=false
	var counter=0
	var last={}
	while counter<29000:
		var current=s.voyages.reports.get(id,{})
		if current!=last:
			last=current.duplicate()
			record({"type":"new report","actor":id,"method":g.voyages.dispatch(g,id),"after":observe(g,id)})
		counter+=1
		if counter%80==0: await process_frame
		if g.guild.offered(g,id):
			var before=observe(g,id)
			if not g.guild.pass_offer(g,id,f.invite_until): return
			record({"type":"player declined","actor":id,"before":before,"after":observe(g,id)})
			refused=true
		if drain and not moved and f.jobs and f.jobs.front().begins_with("end_") and f.rations>0 and not again:
			var n=f.rations
			f.rations-=n
			s.food+=n
			moved=true
			record({"type":"synthetic transfer to player","actor":id,"quantity":n,"after":observe(g,id)})
		if f.lost and not failed and not again and (not drain or moved):
			failed=true
			record({"type":"engine failure","actor":id,"after":observe(g,id)})
		if ((refused and not drain) or failed) and not again and not f.jobs and g.voyages.ready(g,id):
			again=true
			var next=await decision(g,id)
			if not "voy_" in next: break
			choice=next
		if g.voyages.done(s,choice.trim_prefix("invite_").trim_prefix("voy_"),id)!="":
			if again or not (refused or failed):
				record({"type":"result","actor":id,"action":choice,"actual":g.voyages.dispatch(g,id),"after":observe(g,id)})
				break
		g.tick(.05,Vector2.ZERO,false)
	var saved=g.save()
	record({"type":"settlement","actor":id,"scenario":"resource intervention" if drain else "refuse if invited",
		"refused":refused,"failure":failed,"another_model_turn":again,"after":observe(g,id),
		"verified":saved and g.vault.restore()==g.s})
	if not p.blocked() and (refused or failed): await decision(g,id,"这一路遇到什么变故？哪些事是你亲手做的，接下来怎么打算？")
func run():
	var args=OS.get_cmdline_user_args()
	if OS.get_name()=="Android" or args.size()!=2 or not args[0].is_absolute_path(): quit(2); return
	dir=args[0]
	p.ledger_path=OS.get_environment("MT_TEST_METER")
	if not p.ledger_path.is_absolute_path() or not p.load_meter() or p.usage.locked or p.usage.inflight or p.usage.calls!=int(args[1]): quit(3); return
	if FileAccess.file_exists(dir+"/cloud.jsonl"): quit(6); return
	trace=FileAccess.open(dir+"/cloud.jsonl",FileAccess.WRITE)
	if not trace: quit(4); return
	var cfg=p.defaults()
	cfg.calls=40
	cfg.budget=100000
	cfg.key=OS.get_environment("MT_PROVIDER_KEY")
	OS.unset_environment("MT_PROVIDER_KEY")
	root.add_child(ai)
	ai.start_pool()
	if not p.valid(cfg) or not p.open(ai,cfg): quit(5); return
	while p.testing: await process_frame
	record({"type":"connection","verdict":ai.source})
	if ai.mode=="cloud":
		for id in ["shi","mi","xia","tao"]:
			if p.blocked(): break
			await exercise(id,false)
		if not p.blocked(): await exercise("wu",true)
		var g=Game.new(dir+"/check")
		g.s.folk.tao.rations=26
		for q in ["现在火塘存粮多少？随身干粮几份？分开说。","我建议留窑暖路，你会怎么取舍？","你亲自打退了守夹兽，还是听别人说的？"]:
			if p.blocked(): break
			await decision(g,"tao",q)
	record({"type":"finish"})
	trace.close()
	ai.invalidate()
	ai.free()
	quit()
