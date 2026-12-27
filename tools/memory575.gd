extends "res://tests/social55_test.gd"
# Headless, one fixed historical save, no provider. Twin branches differ only by
# a real response to one staged request. Capacity cases below use synthetic rows
# deliberately, never as evidence that the AI decided to act.
const Who="xiu"

func payment(op):
	seed(575)
	var g=fixture()
	var t=shortage(g)
	check(t and g.Social.respond(g,t.id,"accept"),"accepted before branch "+op)
	var hash_before=var_to_bytes(g.s).hex_encode().sha256_text()
	var food=g.s.food
	var trust=g.s.folk.xiu.trust.get("player",0)
	check(g.Social.respond(g,t.id,op),"transaction "+op)
	check(not g.Social.respond(g,t.id,op),"no duplicate settlement")
	var settled=g.Social.tie(g,Who,"player")
	var positive=op=="give"
	check(settled.has("first_kept" if positive else "setback"),"receipt from engine")
	check(g.s.food==food-int(positive) and g.s.folk.xiu.trust.player==trust+(1 if positive else -1),"ration / trust delta")
	var original=settled.get("first_kept",settled.get("setback")).duplicate()
	var stats=[]
	for i in 6001:
		if i in [0,1200,3000,6000]:
			if i:
				var old=g.s.annals.duplicate(true)
				check(g.save(),"save "+str(i))
				g=W.new(g.vault.folder)
				check(old==g.s.annals,"social state across exit "+str(i))
			var f=g.s.folk.xiu
			var p=g.s.annals.people.xiu
			var stamp=g.Social.tie(g,Who,"player")
			var q=g.Social.context(g,Who,"咱们第一次约定送粮的结果呢？")
			var delta=g.Social.reliability(g,Who,"player")
			check(stamp.get("first_kept" if positive else "setback")==original,"original consequence retained")
			check(original.text in str(q["承诺记录"]),"retrieved named commitment")
			stats.append({"elapsed_s":int(i/10),"trust":f.trust.player,"reliability":delta,"trips":f.trips,"xp":f.xp,"skills":f.study.skills.duplicate(),"intent":p.purpose,"role":p.role,"plan":f.shore.aim,"dest":f.shore.dest,"clues":f.shore.clues.duplicate(),"coins":f.coin,"rations":f.rations,"receipts":q["承诺记录"][0],"events":g.s.annals.serial,"pages":g.s.annals.pages.size()})
		if i<6000: g.tick(.1,Vector2.ZERO,false)
	print("TWIN ",JSON.stringify({"choice":op,"initial_hash":hash_before,"stages":stats}))
	return [hash_before,stats.back()]

func pressure(baseline=false):
	var g=fixture()
	var f=g.s.folk.xia
	var b=g.guild
	# Synthetic fixtures deliberately share a semantic key.
	b.remember(g,"xia","field56","和旅人共研「水脉」，抄下术理","player",1)
	b.remember(g,"xia","field56","和旅人共研「风眼」，抄下术理","player",1)
	b.remember(g,"xia","lesson","向石遥学会岩甲","shi",1)
	b.remember(g,"xia","lesson","教会石遥冰锥","shi",1)
	b.remember(g,"xia","lesson","听说风刃","wu",0,"传闻")
	var samples=[]
	for i in 1500:
		b.remember(g,"xia","report","完成普通差事 "+str(i),"" if i%2 else "mi",1)
		if i in [99,1499]:
			var query=g.plan_context("xia","chat","咱们共研过哪些遗迹？")
			var key=str(query.memories)
			if not baseline: check(query.memories.size()==2 and "风眼" in key and "水脉" in key,"two distinct findings survive "+str(i+1)+" deliveries")
			var a=g.plan_context("xia","chat","你最初和石遥互相传授过什么？")
			var z=g.plan_context("xia","chat","最近和石遥互相传授过什么？")
			if not baseline: check("向石遥学会" in a.memories.front() and "教会石遥" in z.memories.front(),"participant and chronology")
			check(not a.memories.any(func(l):return "听说" in l and not "传闻" in l),"rumour label")
			samples.append({"ordinary":i+1,"rows":f.mem.size(),"bytes":var_to_bytes(f.mem).size(),"question_bytes":JSON.stringify(query.memories).to_utf8_buffer().size(),"answer_fields":query.memories,"early":a.memories.slice(0,1),"late":z.memories.slice(0,1)})
	check(f.mem.size()==32 and f.mem.back().result.ends_with("1499"),"latest row and fixed cap")
	check(samples[1].bytes<=samples[0].bytes+128,"bounded bytes despite repeated activity")
	print("SYNTHETIC ",JSON.stringify(samples))
	# Social intervention and unrelated terminal events saturate the page cap.
	var t=shortage(g)
	check(g.Social.respond(g,t.id,"give"),"aid delivered")
	var tie=g.Social.tie(g,Who,"player")
	var promised=tie.get("first_kept",{}).duplicate()
	var initial=t.id
	for i in 140:
		var actor=b.IDS[i%5]
		var op=g.Social.start(g,"repeat","同行",[Who,actor],"探路")
		g.Social.add(g,op,"并肩出发","pledged",actor)
		g.Social.outcome(g,op,"kept","共同回营 "+str(i))
	var bad=g.Social.start(g,"repeat","同行",[Who,"player"],"同行")
	g.Social.add(g,bad,"承诺","pledged","player")
	g.Social.outcome(g,bad,"broken","旅人中途撤约","player")
	for i in 90:
		var op=g.Social.start(g,"repeat","同行",[Who,"player"],"出行")
		g.Social.add(g,op,"一起出发","pledged","player")
		g.Social.outcome(g,op,"kept","一起归来 "+str(i))
	check(not g.s.annals.pages.any(func(row):return row.id==initial),"source page aged out")
	check(g.s.annals.pages.size()==60 and g.s.annals.people.xiu.anchors.size()==12,"60 pages / 12 anchors")
	if not baseline: check(tie.first_kept==promised and tie.setback.result=="broken","early success, later breach protected")
	check(g.save(),"saturated journal persists")
	var reload=W.new(g.vault.folder)
	if baseline:
		print("SYNTHETIC_TIE ",JSON.stringify(reload.Social.context(reload,Who)["承诺记录"]))
		return
	var status=reload.Social.context(reload,Who,"你还记得我和你的约定吗？")
	var actual=status["承诺记录"]
	check(actual.size()<=3 and actual[0]["姓名"]=="旅人" and promised.text in str(actual[0]) and "中途撤约" in str(actual[0]),"named player ahead of other contacts")
	var normal=reload.Social.context(reload,Who)["承诺记录"]
	check(not normal.any(func(row):return row.has("首次守约")),"no extra detail unless requested")
	check(actual[0]["撤约"]==1 and actual[0]["守约"]==91,"summary retains numeric totals")
	var bad_rows=reload.s.duplicate(true)
	bad_rows.folk.xia.mem.front().result=[]
	check(not reload.vault.validate_people(bad_rows),"bad receipt rejected before retrieval")
	reload.Social.tie(reload,Who,"player").setback=promised
	check(not reload.Social.valid(reload.s),"counterfeit outcome fails validation")
	print("SYNTHETIC_TIE ",JSON.stringify(actual[0]))

func run():
	if "baseline" in OS.get_cmdline_user_args():
		pressure(true)
		quit(int(errors>0))
		return
	var gave=payment("give")
	var left=payment("withdraw")
	check(gave[0]==left[0],"identical starting state")
	check(gave[1].reliability>left[1].reliability,"same actor, different future willingness")
	pressure()
	print("MEMORY575 failures=",errors," provider=none")
	quit(int(errors>0))
