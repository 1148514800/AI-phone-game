extends SceneTree
# Isolated worlds and meters. Intercept POSTs before the HTTPRequest is started.
const Advisor=preload("res://ai.gd")
const World=preload("res://expedition.gd")
const Client=preload("res://direct_client.gd")
const USAGE={"prompt_tokens":17,"completion_tokens":3,"total_tokens":20}
var checks=0
var errors=0
var folder="user://ai573-"+Crypto.new().generate_random_bytes(8).hex_encode()

class Stub extends "res://direct_client.gd":
	var posts=0
	var sent=""
	func post(_h,body):
		posts+=1
		sent=body
		return OK

func _initialize(): call_deferred("run")

func check(ok,label):
	checks+=1
	if not ok: errors+=1
	print("PASS " if ok else "FAIL ",label)

func client(name_):
	var p=Stub.new()
	p.ledger_path=folder+"/"+name_
	return p

func config():
	var c=Client.defaults()
	c.base="https://fixture.invalid"
	c.key="synthetic-only"
	c.model="offline"
	return c

func advisor(p):
	var ai=Advisor.new()
	root.add_child(ai)
	ai.start_pool()
	p.activate(ai,config())
	return ai

func answer(ai,proposal):
	var data={"usage":USAGE,"choices":[{"finish_reason":"stop","message":{"content":JSON.stringify(proposal)}}]}
	ai.direct.receive(HTTPRequest.RESULT_SUCCESS,200,[],JSON.stringify(data).to_utf8_buffer(),ai,ai.pending.request_id)

func chat():
	var g=World.new(folder+"/chat-world")
	var p=client("chat")
	var ai=advisor(p)
	var pool=ai.pool
	check(pool.ask(ai,g,"shi","你准备去哪儿？")=="sent","first chat dispatched")
	check(pool.ask(ai,g,"shi"," 你准备去哪儿？ ")=="busy" and pool.queue.is_empty(),"same active turn not queued twice")
	answer(ai,{"action":"talk","say":"我想去桥边看看。"})
	pool.poll(ai,g)
	print("Repeated tap POSTs=",p.posts," ledger calls=",p.usage.calls)
	check(p.posts==1 and p.usage.calls==1 and ai.flights().is_empty(),"one paid turn for a double tap")
	ai.invalidate()
	ai.free()
	g=World.new(folder+"/follow-world")
	p=client("follow")
	ai=advisor(p)
	pool=ai.pool
	check(pool.ask(ai,g,"shi","你准备去哪儿？")=="sent" and pool.ask(ai,g,"mi","你准备去哪儿？")=="sent","distinct actors can ask the same thing")
	check(pool.ask(ai,g,"mi","你准备去哪儿？")=="busy" and pool.ask(ai,g,"mi","为什么？")=="queued","second lane rejects duplicate but permits follow-up")
	answer(ai.peer,{"action":"talk","say":"我想先去西桥。"})
	pool.poll(ai,g)
	check(p.posts==3 and ai.peer.pending.get("context",{}).get("message")=="为什么？" and ai.peer.pending.context.status.conversation.size()==1,"follow-up uses the committed turn")
	var rid=ai.pending.request_id
	ai.invalidate()
	p.receive(HTTPRequest.RESULT_SUCCESS,200,[],PackedByteArray(),ai,rid)
	var disk=client("follow")
	check(disk.load_meter() and disk.usage.locked and disk.usage.inflight==0 and disk.usage.uncertain==2 and disk.usage.calls==3,"two cancellations retain debit and ignore stale callback")
	ai.free()

func shore():
	var g=World.new(folder+"/shore-world")
	var s=g.s
	s.reach.seed=71
	var f=s.folk.lian
	f.at=s.clock+200
	f.shore.review=0.0
	s.sea.shift=s.clock+0.5
	var p=client("shift")
	var ai=advisor(p)
	var before=g.Agent.context(g,"lian","field",g.plan_context("lian","field"),true)
	var sent=ai.request_plan("lian",g,"","field")
	print("Pre-shift POSTs=",p.posts," ledger calls=",p.usage.calls)
	check(not sent and p.posts==0 and p.usage.calls==0 and ai.ready_for_plan(),"avoid a paid request just before the shift")
	s.clock=s.sea.shift
	s.sea.shift+=20.0
	g.sea.folk.shift(g)
	var after=g.Agent.context(g,"lian","field",g.plan_context("lian","field"),true)
	var proposal={"goal":"靠搬货挣一贝","metric":"cash","amount":1,"decision":"start","reason":"留作路费","steps":["labor"]}
	var r={"say":proposal.goal,"contract":proposal,"steps":proposal.steps}
	check(not ai.same_program_facts(before.status,after.status,r),"the displaced plan would fail the existing live facts check")
	if sent:
		answer(ai,proposal)
		print("Pre-shift actual result=",ai.poll(g))
		ai.next_auto=0
	check(ai.request_plan("lian",g,"","field"),"fresh shore planning remains available")
	if not ai.pending.is_empty():
		var state=ai.pending.context.status
		var wire=JSON.parse_string(JSON.parse_string(p.sent).messages[1].content)["现况"]
		print("Fresh plan request bytes=",p.sent.to_utf8_buffer().size())
		check(state.has_all(["agent53","agent54","version"]) and state.stage.has("version") and state.social55.has("人生志向"),"local snapshot retains revisions and purpose")
		var caps=JSON.parse_string(JSON.stringify(state.caps)) # JSON numbers decode as floats.
		check(not wire.has("agent53") and not wire.has("agent54") and not wire.has("version") and not wire.stage.has("version") and wire.tools==state.tools and wire.caps==caps,"wire omits control fields and preserves tools and limits")
		answer(ai,proposal)
		check(ai.invalid_reason(g,ai.candidate)=="","fresh contract is valid")
		s.sea.stock+=1
		check(ai.poll(g)=="facts_changed" and f.mind.mode=="" and p.usage.uncertain==0,"later stock change still blocks action and settles receipt")
	ai.invalidate()
	ai.free()

func near_shift():
	var g=World.new(folder+"/offer-world")
	var s=g.s
	var f=s.folk.lian
	f.at=s.clock+200
	f.shore.review=0.0
	f.shore.offer="yan"
	s.folk.yan.shore.partner="lian"
	s.folk.yan.shore.until=s.clock+20.0
	s.sea.shift=s.clock+0.5
	var p=client("offer")
	var ai=advisor(p)
	check(ai.request_plan("lian",g,"","field") and "reserve" in ai.pending.context.options,"time-sensitive invitation still sent near a shift")
	check(ai.pool.ask(ai,g,"xia","你准备去哪儿？")=="sent" and p.posts==2,"manual chat remains available near a shift")
	ai.invalidate()
	ai.free()

func ledger():
	var p=client("meter")
	var c=config()
	check(p.reserve("first",c,"{}",240)=="","reserve at configured rates")
	c.input_rate=1
	c.output_rate=1
	c.model="changed"
	var receipt=p.settle("first",c,USAGE)
	check(receipt.get("model")=="offline" and p.usage.spent==23 and p.settle("first",c,USAGE).is_empty(),"price and model bound once to original dispatch")
	for bad in [{"spent":0},{"prompt":0},{"completion":0},{"inflight":1}]:
		var file=FileAccess.open(p.ledger_path,FileAccess.WRITE)
		file.store_string(JSON.stringify(p.usage.merged(bad,true)))
		file.close()
		check(not client("meter").load_meter(),"inconsistent ledger blocked "+str(bad.keys()[0]))
	p=client("probe")
	var ai=Advisor.new()
	root.add_child(ai)
	check(p.open(ai,config()),"synthetic connection probe")
	var amount=p.usage.spent
	p.cancel("unrelated")
	check(p.testing and p.config and p.holds.has(ai.nonce),"unrelated cancellation cannot interrupt probe")
	ai.invalidate()
	p=client("timeout")
	check(p.open(ai,config()),"independent timeout probe")
	amount=p.usage.spent
	p.checked(HTTPRequest.RESULT_TIMEOUT,0,[],PackedByteArray(),ai,ai.nonce)
	var disk=client("timeout")
	check(disk.load_meter() and disk.usage.inflight==0 and disk.usage.uncertain==1 and disk.usage.locked and disk.usage.spent==amount,"failed probe is closed with durable uncertain debit")
	ai.invalidate()
	ai.free()

func run():
	DirAccess.make_dir_recursive_absolute(folder)
	chat()
	shore()
	near_shift()
	ledger()
	print("AI573 checks=",checks," failures=",errors)
	quit(int(errors>0))
