extends SceneTree
# Fault injection only in throwaway snapshots. No model in this test.
const W=preload("res://expedition.gd")
const A=preload("res://agent53.gd")
var errors=0
func check(ok,line):
	if not ok: errors+=1
	print("PASS " if ok else "FAIL ",line)

func fixture():
	var path="user://agent53-"+Crypto.new().generate_random_bytes(9).hex_encode()
	DirAccess.make_dir_recursive_absolute(path)
	var file=FileAccess.open(path+"/000000000001.sav",FileAccess.WRITE)
	file.store_buffer(FileAccess.get_file_as_bytes(OS.get_cmdline_user_args()[0]))
	file.close()
	var g=W.new(path)
	for id in g.s.sea.crew:
		g.s.folk[id].at=280.0
		g.s.folk[id].shore.review=0.0
	return g

func _initialize(): call_deferred("run")
func run():
	var g=fixture()
	var f=g.s.folk.xiu
	check(g.s.folk.lian.trust.player==2 and f.mind.version==0,"old snapshot upgraded")
	for bad in [[],["sell"],["study"],["salt","salt"],["mint"],["salt","sell","rest","north","south","feed"],["consult","copy"]]:
		var prior=g.s.duplicate(true)
		check(not A.begin(g,"xiu","故障注入",bad,"本地") and prior==g.s,"atomic rejection "+str(bad))
	check(A.begin(g,"xiu","出海补贴家用",["salt","sell"],"本地"),"independent tools")
	check(not A.begin(g,"xiu","重复行程",["observe"],"本地"),"no replay")
	var bad_save=g.s.duplicate(true)
	bad_save.folk.xiu.mind.todo[0]="item"
	check(not g.vault.write(bad_save),"unknown tool in saves")
	for i in 350:
		g.tick(.1,Vector2.ZERO,false)
		if f.shore.salt: break
	check(f.shore.salt and f.mind.todo==["sell"] and g.save(),"physical harvest checkpoint")
	g=W.new(g.vault.folder)
	f=g.s.folk.xiu
	var money=f.shells
	var c=g.s.sea
	c.fund+=c.shell_bank
	c.shell_bank=0
	for i in 400:
		g.tick(.1,Vector2.ZERO,false)
		if f.mind.failed: break
	check(f.mind.failed==1 and f.shore.salt>0 and f.shells==money and f.mind.version==3,"failed sale keeps salt and debits nothing")
	print("failed step ",f.mind.past)
	check(not A.begin(g,"xiu","立刻重试",["observe"],"本地"),"failure wait")
	var plan=A.local(g,"xiu")
	check("sell" not in plan.steps and plan.steps.size()>=2,"replan without invalid suffix")
	print("replan ",plan)
	for i in 12: g.tick(.1,Vector2.ZERO,false)
	check(A.begin(g,"xiu",plan.goal,plan.steps,"本地"),"replacement installed")
	for i in 1050:
		g.tick(.1,Vector2.ZERO,false)
		if f.mind.mode=="": break
	check(f.mind.completed==1 and g.People.shell_total(g.s)==2416 and g.society.wealth(g)==2622,"second plan completed, both ledgers")
	check(g.save() and W.new(g.vault.folder).s.folk.xiu.mind==f.mind,"outcome reload")
	g.council.resolved(g,"xiu","field",false)
	g.council.resolved(g,"xiu","field",false)
	check(f.mind.retry_at>=g.s.clock+119 and g.council.priority(g,"xiu")==0,"bounded request retries")
	g=fixture()
	f=g.s.folk.xiu
	g.s.p.pos=f.actor.pos
	check(A.begin(g,"xiu","找织谱",["copy","rest"],"本地"),"expedition")
	A.encounter(g,"xiu")
	check(g.nearby().front()[0]=="sea_talk0","invitation ahead of dock")
	check(not "sail_with" in g.plan_context("xiu","chat","你上次和谁一起去的？").options and "sail_with" in g.plan_context("xiu","chat","和我一起去海底书房吧").options,"question and consent are different")
	check(g.party.id(g)=="" and A.answer(g,"xiu",false) and g.party.id(g)=="","player refuses")
	check(not A.answer(g,"xiu",true),"cannot reuse offer")
	f.mind.invited=0.0
	A.encounter(g,"xiu")
	check(A.answer(g,"xiu",true) and g.party.id(g)=="xiu" and g.s.sea.pin=="cache","accept and track")
	g.s.p.pos=A.C.at("cache")
	f.actor.pos=g.s.p.pos
	A.encounter(g,"xiu")
	check("盐封织谱" in f.shore.clues and g.s.sea.pin=="" and f.mem.back().key=="expedition","joint discovery")
	var chat=g.plan_context("xiu","chat","你准备去哪儿？")
	check("盐封织谱" in chat.status["已掌握的线索"] and chat.status["同行目的地"]=="随旅人自由探索","ground chat in joint discovery")
	g=fixture()
	f=g.s.folk.xiu
	var friend=g.s.folk.yan
	friend.actor.pos=f.actor.pos
	friend.shore.clues=["空心灯芯"]
	g.sea.folk.meet(g,"yan","xiu")
	check(f.mind.heard.get("空心灯芯")=="yan" and f.mem.any(func(e):return e.source=="传闻"),"preserve hearsay source")
	check(A.begin(g,"xiu","核对传闻",["south"],"本地"),"verify observation")
	for i in 380:
		g.tick(.1,Vector2.ZERO,false)
		if not f.mind.mode: break
	check("空心灯芯" not in f.mind.heard and f.mem.any(func(e):return "实地核对" in e.result and e.source=="亲历"),"verify at actual site")
	g=fixture()
	f=g.s.folk.shi
	f.at=0.0
	var actions=g.guild.context(g,"shi").options.keys()
	print("inland tools ",actions)
	var steps=actions.slice(0,2)
	check(steps.size()==2 and A.begin(g,"shi","采药后巡查",steps,"本地"),"mainland guild queue")
	for i in 2300:
		g.tick(.1,Vector2.ZERO,false)
		if f.mind.mode=="": break
	print("guild outcome ",f.mind," ",f.jobs)
	check(f.mind.completed==1 and f.mind.last==steps.back(),"completed both commissions")
	print("AGENT53 failures=",errors)
	quit(errors)
