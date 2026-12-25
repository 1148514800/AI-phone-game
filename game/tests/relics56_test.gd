extends "res://tests/agent53.gd"
# Deterministic fault injection. Never used in a recorded journey.
const S=preload("res://social55.gd")
const Coast=preload("res://coast.gd")
var app

func lamps():
	var g=fixture()
	var s=g.s
	var t=S.start(g,"lamp/wan|xiu","勘灯",["wan","xiu"],"fixture")
	S.add(g,t,"agree","pledged","xiu")
	for id in t.ids:
		var f=s.folk[id]
		f.shore.dest="first"
		f.shore.partner="wan" if id=="xiu" else "xiu"
		f.shore.until=s.clock+70
		f.actor.pos=Coast.at("first")
	g.sea.folk.meet(g,"xiu","wan")
	g.sea.folk.meet(g,"wan","xiu")
	check(t.state=="pledged" and t.get("lamps",[])==["first"] and S.tie(g,"wan","xiu").is_empty(),"two witnesses at a single lamp count once")
	check(g.save(),"save half pledge")
	g=W.new(g.vault.folder)
	s=g.s
	t=S.page(g,"lamp/wan|xiu")
	check(t and t.state=="pledged","pending across reload")
	for id in t.ids: s.folk[id].shore.dest="second"
	s.folk.xiu.actor.pos=Coast.at("second")
	s.folk.wan.actor.pos=Coast.at("second")+Vector2(3,0)
	g.sea.folk.meet(g,"xiu","wan")
	check(t.state=="pledged","partner outside lamp range")
	s.folk.wan.actor.pos=Coast.at("second")
	g.sea.folk.meet(g,"xiu","wan")
	check(t.state=="kept" and t.lamps==["first","second"] and S.tie(g,"wan","xiu").kept==1,"two different sites, one settlement")
	var bad=s.duplicate(true)
	for row in bad.annals.pages:
		if row.kind=="勘灯": row.lamps=["first","first"]
	check(not g.vault.write(bad),"reject repeated lamp save")
	s.folk.xiu.trust.wan=-3
	s.folk.wan.trust.xiu=4
	var more=S.start(g,"pair","同行",["wan","xiu"],"fixture")
	S.add(g,more,"agree","pledged")
	S.outcome(g,more,"kept","second contract")
	var tie=S.tie(g,"wan","xiu")
	check(tie.choices.wan and not tie.choices.xiu and not tie.partners,"one veto overrides count")

func meal():
	var g=fixture()
	var s=g.s
	s.clock=33.0
	var f=s.folk.xiu
	f.rations=0
	f.actor.hp=53
	var h=s.folk.wan
	h.actor.pos=f.actor.pos
	h.rations=4
	S.tick(g)
	var row=S.page(g,"meal/xiu")
	var before=s.food
	check(S.respond(g,row.id,"accept"),"player accepted")
	s.clock+=13
	S.tick(g)
	check(row.state=="kept" and f.rations==1 and h.rations==3 and s.food==before,"neighbor may help after acceptance")
	check(s.market.track=="" and S.tie(g,"xiu","player").is_empty() and not S.respond(g,row.id,"give"),"no unearned success, penalty or double payment")
	check(g.save() and W.new(g.vault.folder).s.annals==s.annals,"handoff restored")
	var a={"metric":"pact","base":0,"target":1,"origin":"测试"}
	var p=s.annals.people.xiu
	S.stamp(g,"xiu",a)
	check(not S.certify(g,"xiu",a,0),"below threshold")
	check(S.certify(g,"xiu",a,1) and not p.receipt.long_term and p.wins==0,"agreement is a stage, not lifelong progress")

func operation(k,op):
	var g=app.g
	g.s.p.pos=g.wild.aim(g,k)[1]
	g.s.p.cast=0.0
	g.s.energy=100.0
	g.s.spell_cd=0.0
	app.show_page("relic_"+k)
	app.action("wild56_"+op)

func trails():
	app=load("res://main.tscn").instantiate()
	app.snapshot_path="user://wild56-"+Crypto.new().generate_random_bytes(9).hex_encode()
	root.add_child(app)
	app.action("begin")
	var g=app.g
	var s=g.s
	var before=g.society.wealth(g)
	for k in g.wild.KEYS:
		var t=s.wild.trails[k]
		print("anchors ",k," ",g.wild.pos[k])
		for point in g.wild.pos[k]:
			check(g.map.open(point) and g.map.nav.get_id_path(Vector2i(g.HOME),Vector2i(point)).size()>0,"walkable "+str(point))
		app.show_page("relic_"+k)
		app.action("wild56_trace")
		check(t.step==0,"distance gate "+k)
		operation(k,"trace")
		if k=="rill":
			operation(k,"ice")
			check(t.step==1,"dry fountain cannot freeze")
			operation(k,"water")
			operation(k,"ice")
		if k=="chime":
			operation(k,"west")
			operation(k,"mid")
			check(t.dial==0 and t.step==1,"bell reset")
			for button in ["west","east","mid"]: operation(k,button)
		if k=="foam":
			s.clock=12.0
			operation(k,"lift")
			check(t.step==1,"rising tide denies lift")
			s.clock=19.0
			operation(k,"lift")
		check(t.step==2,"solved "+k)
		operation(k,"light" if k=="foam" else "fire")
		var m=g.by_id("wild_"+k)
		check(t.step==3 and m!=null and m.hp>0 and g.save(),"keeper "+k)
		if not m: continue
		var copy=W.new(app.snapshot_path)
		check(copy.s.wild==s.wild and copy.by_id(m.id).hp==m.hp,"live keeper restored")
		operation(k,"archive")
		check(t.step==3,"no reward before fight")
		g.combat.harm(g,m,9999,true)
		for stage in [1,2]:
			check(m.get("phase57",0)==stage and m.hp>0 and m.shell57==2,"keeper phase "+str(stage)+" "+k)
			s.clock+=.6
			g.wild.wave(g,m,.02)
			g.combat.harm(g,m,9999,true,g.wild.BREAK[k])
		check(m.hp==0,"keeper fell after both counters "+k)
		operation(k,"share")
		check(t.step==4,"cannot share remotely")
		operation(k,"archive")
		check(t.step==5 and s.wild.worn==k and k!="" and W.new(app.snapshot_path).s.wild==s.wild,"reward and reload "+k)
		var saved=s.duplicate(true)
		operation(k,"archive")
		check(s.wild==saved.wild and s.study==saved.study,"no repeat "+k)
	check(before==g.society.wealth(g) and g.People.shell_total(s)==s.sea.shell_total,"currency preserved")
	var invalid=s.duplicate(true)
	invalid.wild.trails.rill.step=1
	check(not g.vault.write(invalid),"reject forged earlier phase")
	var m=g.make_enemy("dummy",s.p.pos+Vector2.RIGHT,false,400)
	s.monsters.append(m)
	s.p.look=Vector2.RIGHT
	g.dodge(Vector2.RIGHT)
	for i in 13: g.tick(.022,Vector2.ZERO,false)
	check(m.wet>0,"surf cloak at dodge landing")
	s.wild.worn="rill"
	s.energy=23
	m.frozen=1.5
	g.combat.harm(g,m,20,true,"fire")
	check(m.frozen==0 and s.energy==38,"steam reaction")
	s.wild.worn="chime"
	s.p.cd=0.0
	s.p.combo=1
	s.p.next_cut=s.clock+1
	s.shots=[{"v":Vector2.RIGHT,"pos":s.p.pos,"life":1.0}]
	m.pos=s.p.pos+Vector2.RIGHT
	g.slash(s.p,true)
	check(s.shots.is_empty(),"chime finisher disperses thorns")
	app.free()

func asynchronous():
	var ai=preload("res://ai.gd").new()
	var before={"共勘对象":"xiu","tools":{"consult":true,"sell":true},"周转金":4,"关系":{"xiu":2}}
	var now=before.duplicate(true)
	now["共勘对象"]=""
	now.tools.erase("consult")
	var request={"contract":{"metric":"sale","reason":"周转"},"say":"运盐","steps":["sell"]}
	check(ai.same_program_facts(before,now,request),"unrelated partner availability may change")
	request.say="请岫一起运盐"
	check(not ai.same_program_facts(before,now,request),"named partner remains bound")
	request.say="运盐"
	now["周转金"]=0
	check(not ai.same_program_facts(before,now,request),"never weaken financial conditions")
	now["周转金"]=4
	request.steps=["consult"]
	check(not ai.same_program_facts(before,now,request),"consult requires unchanged partner")
	ai.free()

func invitation56():
	app=load("res://main.tscn").instantiate()
	app.snapshot_path="user://proposal56-"+Crypto.new().generate_random_bytes(9).hex_encode()
	root.add_child(app)
	app.action("begin")
	var g=app.g
	var s=g.s
	s.p.pos=s.x.pos
	check(g.meet(true,35),"fixture expedition with Xia")
	var origin=Vector2(46,120)
	s.p.pos=origin
	s.x.pos=g.wild.pos.rill[0]
	g.wild.tick(g)
	s.x.pos=origin
	s.clock+=2
	g.wild.tick(g)
	var thread=[{"旅人":"你准备去哪儿？"}]
	var topic=g.wild.question(g,"xia",thread)
	check("鱼骨刻痕" in topic[1] and "石鳃" in g.wild.recollect(g,"xia",topic[1]),"follow up on a witnessed clue")
	thread.append({"旅人":topic[1]})
	check(topic[1]!=g.wild.question(g,"xia",thread)[1],"avoid repeating the same question")
	check(g.wild.offer.get("id")=="xia" and s.wild.pin=="","observing a site can motivate an unforced proposal")
	app.action("trails56")
	app.action("offer56_yes")
	var t=S.page(g,"guide56/rill")
	check(s.wild.pin=="rill" and t and t.state=="pledged","acceptance is not proof of arrival")
	s.x.pos=g.wild.pos.rill[0]
	operation("rill","trace")
	check(t.get("state")=="kept" and g.save(),"on-site guide receipt")
	app.free()

func pair56():
	var link=preload("res://link_session.gd").new()
	var field=LineEdit.new()
	var ui={"page":"network","ai":null,"fields":[null,field]}
	field.text="example.invalid sk-"+"z".repeat(24)
	link.action(ui,"connect")
	check(field.text.is_empty() and link.info.contains("供应商"),"provider keys are rejected at the actual connect button")
	field.text="https://127.0.0.1:18156 token malformed"
	link.action(ui,"connect")
	check(link.info.contains("证书无效"),"invalid USB certificate fails closed")
	field.free()

func run():
	pair56()
	asynchronous()
	invitation56()
	lamps()
	meal()
	trails()
	print("RELICS56 failures=",errors)
	quit(int(errors>0))
