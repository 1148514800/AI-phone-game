extends "res://tests/agent53.gd"
# Local engine only. A controlled shortage is setup, never a model result.
func shortage(g):
	var s=g.s
	s.clock=31.0
	var f=s.folk.xiu
	f.actor.hp=54
	f.rations=0
	s.p.pos=f.actor.pos
	g.Social.tick(g)
	return g.Social.page(g,"meal/xiu")

func run():
	for op in ["give","withdraw","timeout","restocked","decline"]:
		var g=fixture()
		var s=g.s
		var f=s.folk.xiu
		var before=s.food
		var trust=f.trust.get("player",0)
		var t=shortage(g)
		check(t and t.state=="open","request from actual shortage")
		if not t: continue
		var number=t.id
		if op=="decline":
			check(g.Social.respond(g,number,"decline") and not g.Social.respond(g,number,"decline"),"decline once")
			var helper=s.folk.wan
			helper.actor.pos=f.actor.pos
			helper.rations=4
			check(g.Social.help_near(g,t,"xiu") and t.ids[1]=="wan" and f.rations==1 and helper.rations==3,"independent handoff")
			check(g.Social.tie(g,"xiu","player").is_empty() and g.Social.tie(g,"xiu","wan").kept==1,"correct parties")
		else:
			check(g.Social.respond(g,number,"accept") and s.market.track=="xiu" and s.food==before,"consent reserves no food")
			check("送粮" in g.target()[0] or "交粮" in g.target()[0],"tracked deadline")
			g=W.new(g.vault.folder)
			s=g.s
			f=s.folk.xiu
			t=g.Social.page(g,"meal/xiu")
			check(t and t.id==number and t.state=="pledged","pledge reloaded")
			if op=="give":
				var pos=s.p.pos
				s.p.pos=Vector2(34,117)
				check(not g.Social.respond(g,number,"give"),"no remote transfer")
				s.p.pos=pos
				check(g.Social.respond(g,number,"give") and f.rations==1 and s.food==before-1 and f.trust.player==trust+1,"one ration and trust on receipt")
			if op=="withdraw":
				check(g.Social.respond(g,number,"withdraw") and f.trust.player==trust-1 and t.state=="broken" and g.Social.reliability(g,"xiu","player")<0,"withdrawal matters")
			if op=="timeout":
				s.clock=t.until
				g.Social.tick(g)
				check(t.state=="failed" and s.food==before,"missed deadline")
			if op=="restocked":
				f.rations=1
				s.clock+=2.0
				g.Social.tick(g)
				check(t.state=="resolved" and s.food==before and f.trust.get("player",0)==trust,"need disappeared")
		check(not g.Social.respond(g,number,"give"),"no double spending")
		check(g.save() and W.new(g.vault.folder).s.annals==s.annals,"journal reload")
		var bad=s.duplicate(true)
		bad.annals.pages[0].events.back().prev=-1
		check(not g.Social.valid(bad),"broken causal chain refused")
	var g=fixture()
	var s=g.s
	var old=s.annals.duplicate(true)
	g.guild.remember(g,"yan","joint","我听说有两个人一起核灯","wan",0,"传闻")
	check(old==s.annals,"rumour is not a commitment")
	for step in [["survey",1,["observe"]],["cash",3,["labor"]],["cash",1,["rest"]],["tide",2,["north","south","study"]],["field",1,["observe"]]]:
		var c={"decision":"start","reason":"测试","metric":step[0],"amount":step[1]}
		check(not A.begin(g,"xiu","无效约定",step[2],"测试",c),"bad counter "+str(step))
	check(not g.Social.reaches(g,"shi",{"metric":"skill"},["wear_lens"]),"equipment is not learning")
	for n in 85:
		var row=g.Social.start(g,"audit","同行",["yan","xiu"],"controlled")
		g.Social.add(g,row,"controlled consent","pledged","yan")
		g.Social.outcome(g,row,"kept" if n<84 else "broken","controlled "+str(n),"xiu")
	check(s.annals.pages.size()==60 and s.annals.people.xiu.anchors.size()==12 and g.Social.valid(s),"bounded history")
	check(s.annals.pages[0].prior.seq==s.annals.pages[1].events.back().seq and not g.Social.tie(g,"yan","xiu").partners,"partner history survives pruning and ends")
	check(g.save() and W.new(g.vault.folder).s.annals==s.annals,"pruned journal reload")
	print("SOCIAL55 failures=",errors)
	quit(int(errors>0))
