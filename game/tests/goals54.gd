extends "res://tests/agent53.gd"
# Deterministic contracts exercise the same commit path without a model.
const G=preload("res://goals54.gd")

func contract(metric,amount=1,decision="start"):
	return {"metric":metric,"amount":amount,"decision":decision,"reason":"渡口等着开饭"}

func walk(g,id):
	for i in 1300:
		g.tick(.1,Vector2.ZERO,false)
		if g.s.folk[id].mind.mode=="": return
	check(false,"timed out")

func run():
	var g=fixture()
	var f=g.s.folk.wan
	var m=f.mind
	var a=f.arc
	check(G.valid(a) and a.state=="" and a.proof.is_empty(),"old save no manufactured outcomes")
	var original=g.s.duplicate(true)
	for c in [contract("relief",0),contract("relief",4),contract("mint"),contract("cash",1,"continue"),contract("cash",1,"pause")]:
		check(not A.begin(g,"wan","不合法",["feed"],"测试",c) and g.s==original,"non-authoritative contract "+str(c.metric))
	for key in ["state","proof","target","bond","wage","log","tries"]:
		var dirty=f.duplicate(true)
		dirty.arc[key]=null
		check(not A.valid(dirty),"reject broken "+key)
	check(A.begin(g,"wan","送两回米汤",["feed"],"测试",contract("relief",2)),"first leg")
	walk(g,"wan")
	check(m.completed==1 and a.wins==0 and a.state=="review" and a.proof.get("relief")==1,"route ended but goal pending")
	check(g.save() and W.new(g.vault.folder).s.folk.wan.arc==a,"save retains partial delivery")
	check(not A.begin(g,"wan","改写起点",["observe","feed"],"测试",contract("relief",1,"continue")),"cannot shift baseline")
	check(a.advanced,"repetition is productive only with proof")
	var bad={"state":"review","advanced":false,"amount":2,"metric":"relief","previous":"feed"}
	check(not G.admissible(contract("relief",2,"continue"),bad,{"relief":"助餐"},["feed"]),"cannot blindly repeat")
	check(A.begin(g,"wan","再送一回",["labor","feed"],"测试",contract("relief",2,"continue")),"earn and deliver")
	walk(g,"wan")
	check(a.wins==1 and a.state=="won" and a.target==2 and a.tries==2 and not "labor" in A.tools(g,"wan"),"two receipts and wage cooldown")
	check(g.People.shell_total(g.s)==2416 and g.society.wealth(g)==2622,"wage and relief conserved")
	g=fixture()
	f=g.s.folk.xiu
	check(A.begin(g,"xiu","两贝结余",["labor"],"测试",contract("cash",2)),"new cash goal")
	walk(g,"xiu")
	check(f.arc.state=="review" and A.begin(g,"xiu","暂缓搬货",[],"测试",contract("cash",2,"pause")),"pause without mutation")
	check(f.arc.state=="paused" and f.mind.retry_at>g.s.clock and g.save(),"pause persisted")
	g=fixture()
	f=g.s.folk.xiu
	var peer=g.council.Intents.peer(g,"xiu")
	check(peer!="","available partner")
	if peer!="":
		var p=g.s.folk[peer]
		check(A.begin(g,"xiu","邀人合校",["consult"],"测试",contract("pact")),"consult")
		f.actor.pos=A.C.at("port")
		A.progress(g,"xiu",.1)
		check(f.arc.state=="waiting" and f.arc.wins==0,"no success on unilateral offer")
		check(g.council.Intents.change(g,peer,"reserve","先送盐") and f.arc.state=="review","real refusal")
		check(f.arc.bond.size()>=2 and f.arc.proof.pass==1 and not f.arc.proof.has("pact"),"no false relationship")
		for i in 600:
			if f.shore.aim=="": break
			g.tick(.1,Vector2.ZERO,false)
		check(A.begin(g,"xiu","先放下约定",[],"测试",contract("pact",1,"abandon")) and f.arc.state=="abandoned","abandon with reason")
	g=fixture()
	f=g.s.folk.xiu
	var rumor=f.arc.duplicate(true)
	g.guild.remember(g,"xiu","pact","据说有人结伴","yan",0,"传闻")
	check(f.arc==rumor,"rumor is not an accepted invitation")
	var k="xiu"
	var partner=g.council.Intents.peer(g,k)
	check(A.begin(g,k,"一起看灯",["consult"],"测试",contract("pact")),"second proposal")
	f.actor.pos=A.C.at("port")
	A.progress(g,k,.1)
	check(g.council.Intents.change(g,partner,"agree","一起去") and f.arc.state=="won" and f.arc.proof.pact==1,"mutual agreement counts")
	check(g.save() and W.new(g.vault.folder).s.folk==g.s.folk,"pact durable")
	g=fixture()
	f=g.s.folk.yan
	f.shore.clues=["空心灯芯","双潮刻度"]
	if "tide" not in f.study.skills: g.study.learn(g,"yan","tide")
	f.study.xp.tide=g.study.NEED-1
	check("practice" in A.tools(g,"yan") and not "study" in A.tools(g,"yan"),"no relearning finished skill")
	check(A.begin(g,"yan","把退潮练熟",["practice"],"测试",contract("practice")),"practice starts")
	walk(g,"yan")
	check(f.arc.state=="won" and g.study.advanced(g,"yan","tide") and not "practice" in A.tools(g,"yan"),"mastery retires practice")
	check(g.save() and W.new(g.vault.folder).s.folk.yan==f,"mastery reload")
	g=fixture()
	f=g.s.folk.xiu
	var old_money=f.shells
	for attempt in 3:
		var steps=[["observe"],["salt"],["rest"]][attempt]
		var c=contract("cash",3,"start" if attempt==0 else "continue")
		check(A.begin(g,"xiu","想攒三贝",steps,"测试",c),"alternate route "+str(attempt))
		walk(g,"xiu")
	check(f.arc.wins==0 and f.arc.state=="paused" and f.mind.retry_at>g.s.clock and f.shells<=old_money,"stall has a ceiling")
	g=fixture()
	f=g.s.folk.xiu
	check(A.begin(g,"xiu","挣两贝",["labor"],"测试",contract("cash",2)),"prepare revision")
	walk(g,"xiu")
	check(A.begin(g,"xiu","先救急",["feed"],"测试",contract("relief",1,"revise")),"intent explicitly revised")
	walk(g,"xiu")
	check(f.arc.metric=="relief" and f.arc.wins==1 and f.arc.log.any(func(t):return "改换方向" in t),"revision preserves reason")
	print("GOALS54 failures=",errors)
	quit(errors)
