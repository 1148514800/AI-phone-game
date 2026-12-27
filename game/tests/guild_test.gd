extends SceneTree
const Game=preload("res://expedition.gd")
var passed=0
var failures=0
var nonce=Crypto.new().generate_random_bytes(9).hex_encode()

func expect(ok,label):
	if ok: passed+=1
	else: failures+=1
	print("PASS " if ok else "FAIL ",label)

func game(name_):
	return Game.new("user://people-"+nonce+name_)

func run(g,seconds):
	for i in roundi(seconds*25): g.tick(0.04,Vector2.ZERO,false)

func history(f,key):
	return f.mem.any(func(e):return e.key==key)

func autonomy():
	var g=game("free")
	var s=g.s
	var b=g.guild
	# Reproduce the original single-route market without competing group contracts.
	s.saga.next=800.0
	# This legacy exercise assumes an innkeeper on site and a free surveyor.
	# A separate 4.1 test covers an actual shipment blocking the report.
	for who in b.IDS:
		s.society.next[who]=520.0
		s.careers[who].due=520.0
	var coins=0
	for id in b.IDS: coins+=s.folk[id].coin
	expect(s.folk.size()==b.IDS.size() and not s.joined and s.monsters.size()==22,"fresh world, registered people, all encounters")
	run(g,5.9)
	expect(s.folk.shi.coin==1 and s.folk.shi.rations==1 and s.folk.tao.rations==4,"both buyers walk to Tao and pay from private wallets")
	run(g,5)
	expect(s.folk.shi.mate=="mi" and s.folk.mi.mate=="shi","mutual agreement at west road")
	var path=g.vault.folder
	g.save()
	g=Game.new(path)
	s=g.s
	b=g.guild
	expect(s.folk.shi.mate=="mi" and s.folk.shi.jobs[0]=="forage","in-progress team and next step restored")
	run(g,8.5)
	expect(s.market.patch==1 and "herb" in s.folk.mi.bag and "herb" in s.folk.shi.bag,"two distinct harvests at the actual site")
	expect(g.by_id("root").hp==0 and (history(s.folk.mi,"battle") or history(s.folk.shi,"battle")),"real enemy defeated away from idle player")
	expect(s.folk.mi.trust.get("shi")==2 and s.folk.shi.trust.get("mi")==2,"shared harvest creates mutual trust")
	run(g,13)
	expect(s.p.pos==g.HOME and not s.joined and s.market.team=="" and s.market.herbs==2 and s.folk.tao.bag.count("herb")==2,"off-screen return and delivery without player input")
	expect(s.folk.shi.trips==1 and s.folk.shi.xp>=2 and s.folk.shi.tool.ends_with("精制"),"stone gatherer earned improved gear")
	expect(history(s.folk.tao,"cook") and history(s.folk.tao,"trade"),"real well trip, cooking and trade")
	expect(s.market.owner=="" and not "seed" in s.folk.wu.bag,"remote seed has not been granted in advance")
	var before=s.duplicate(true)
	g.save()
	g=Game.new(path)
	s=g.s
	b=g.guild
	expect(s.folk==before.folk and s.market==before.market,"identity, relations, equipment, experience and individual inventory survive reload")
	run(g,65)
	expect(s.folk.xia.trips>0 and "pipe" in s.folk.xia.known and not s.done.has("pipe"),"Xia independently verifies pipe, personal knowledge does not overwrite player")
	expect("pipe" in s.folk.tao.known and history(s.folk.tao,"news"),"face-to-face relay to innkeeper")
	run(g,280)
	for id in b.IDS:
		var f=s.folk[id]
		print(id," trips=",f.trips," xp=",f.xp," known=",f.known," bag=",f.bag," trust=",f.trust)
		coins-=f.coin
		expect(g.map.open(b.actor(s,id).pos) and f.mem.size()<=32 and f.coin>=0 and f.trips>0,"sustained simulation "+id)
	expect(coins==0 and s.market.herbs==s.folk.tao.bag.count("herb"),"currency and medicine balance across repeated journeys")
	expect(s.market.owner=="wu" and s.folk.wu.bag.count("seed")==1,"Wu actually reached the seed before the player")
	s.pack=["ore10","ore11"]
	# The trader can now be back at the inn. Keep the negative probe genuinely remote.
	s.p.pos=g.map.safe(Vector2(95,109) if b.actor(s,"wu").pos.x<75 else Vector2(35,118))
	expect(not b.trade(g,"wu"),"remote trade prevented")
	s.p.pos=b.actor(s,"wu").pos
	expect(b.trade(g,"wu") and "seed" in s.market.pocket and not "seed" in s.folk.wu.bag and not b.trade(g,"wu"),"seed trade transfers single copy")
	s.p.pos=b.actor(s,"mi").pos
	expect(b.trade(g,"mi") and "seed" in s.folk.mi.bag and "bud" in s.market.pocket and not b.trade(g,"mi"),"share seed with Mi, gain persistent frost charm")
	for i in 42: b.remember(g,"mi","small","普通路况")
	expect(b.recall(g,"mi","deal","player")[0].contains("霜籽"),"important old exchange still retrieved after 42 ordinary memories")
	s.done.valve=true
	g.map.refresh(s)
	run(g,135)
	expect("bridge" in s.folk.xia.known or "bridge" in s.folk.shi.known,"opening a bridge creates an autonomous inspection route")

func reroute():
	var g=game("rival")
	var s=g.s
	s.saga.next=300.0
	run(g,23)
	expect(s.folk.wu.mission=="seed","seed seeker already on his way")
	s.p.pos=g.guild.SEED
	g.interact("guild_seed")
	g.interact("guild_seed")
	s.p.pos=g.HOME
	run(g,260)
	expect(s.market.owner=="player" and s.market.pocket.count("seed")==1 and not "seed" in s.folk.wu.bag,"player first discovery persists, no duplicate flower")
	expect("botany" in s.folk.wu.known,"rival switches to another real harvest")
	var k=game("changed")
	k.s.clock=2.1
	expect(k.plan_context("shi").options.has("forage"),"field offer originally eligible")
	k.s.market.patch=0
	expect(not k.accept_plan("shi","forage","去采药","模拟"),"depleted site invalidates late decision")
	var d=game("decline")
	d.s.clock=2.1
	expect(d.accept_plan("shi","decline","我先休息","模拟"),"independent refusal saved")
	d=Game.new(d.vault.folder)
	run(d,32)
	expect(d.s.folk.shi.jobs.is_empty() and d.s.folk.shi.mission=="decline","refusal held across reload")
	run(d,5)
	expect(d.s.folk.shi.jobs.size()>0,"replans only after refusal expires")

func migration():
	var g=game("prior")
	var old=g.s.duplicate(true)
	for key in ["sea","roster","society","econ","careers","folk","garden","market"]: old.erase(key)
	old.schema=2
	old.monsters=old.monsters.filter(func(m):return not m.id in ["root","briar"])
	old.skills=["fire","gale"]
	old.paid=true
	old.sample=true
	old.desk=["frost"]
	old.trust=4
	old.pack=["ore3"]
	old.power=2
	expect(not g.vault.write(old),"reject schema 2 with 5.8 expedition data")
	old.erase("currents")
	expect(old.monsters.size()==20 and g.vault.write(old),"standalone v1.1 schema fixture without new arrays")
	g=Game.new(g.vault.folder)
	expect(g.s.world==old.world and g.s.schema==3 and g.s.monsters.size()==22 and g.s.pack==old.pack and g.s.desk==old.desk and g.s.skills==old.skills and g.s.power==2 and g.s.trust==4,"migration preserves old rewards and adds unique encounters once")
	g.save()
	var bad=g.s.duplicate(true)
	bad.folk.wu.jobs=["unknown"]
	expect(not g.vault.write(bad),"malformed plan cannot replace working generation")
	bad=g.s.duplicate(true)
	bad.garden.switches="invalid"
	expect(not g.vault.write(bad) and g.vault.restore().world==old.world,"invalid chapter transaction rejected")
	g=Game.new(g.vault.folder)
	expect(g.s.monsters.size()==22 and not g.vault.damaged,"reopen without doubling new world content")

func _init():
	autonomy()
	reroute()
	migration()
	print("GUILD pass=",passed," fail=",failures)
	quit(0 if failures==0 else 1)
