extends SceneTree
const Game=preload("res://expedition.gd")
var passed=0
var failed=0
var serial=0
var folder="user://party23-"+Crypto.new().generate_random_bytes(8).hex_encode()

func check(ok,label):
	if ok: passed+=1
	else: failed+=1
	print("PASS " if ok else "FAIL ",label)

func world():
	serial+=1
	var g=Game.new(folder+"/"+str(serial))
	for m in g.s.monsters: m.hp=0
	for f in g.s.folk.values(): f.at=100.0
	return g

func party(who,story=false,route=false):
	var g=world()
	var s=g.s
	g.guild.actor(s,who).pos=s.p.pos
	if story:
		check(g.meet(true,35),"story pact")
	else:
		if route:
			s.folk[who].jobs=["watch","report","sleep"]
			s.folk[who].mission="watch"
		check(g.guild.join(g,who),"join "+who)
	return g

func tick(g,n=1):
	for i in n: g.tick(0.02,Vector2.ZERO,false)

func mutual(who,story=false):
	var g=party(who,story,not story and who=="xia")
	var s=g.s
	var a=g.party.member(g)
	var jobs=s.folk[who].jobs.duplicate()
	var key="xia" if who=="xia" else "folk_"+who
	a.pos=s.p.pos+Vector2.UP*4
	g.harm(s.p,110)
	tick(g)
	check(s.p.hp==0 and s.food==3 and a.pos.y>s.p.pos.y-4,"must approach "+who)
	tick(g,36)
	check(s.p.hp==45 and s.p.hurt>2.5 and s.food==2 and s.folk[who].jobs==jobs,"rescue preserves route "+who)
	check(s.events.back().id=="rescue" and s.events.back().xia==(who=="xia") and s.events.back().text.contains(g.guild.tag(who)),"actual rescuer "+who)
	g.harm(a,150)
	if who!="xia": s.x.pos=s.p.pos
	tick(g,8)
	check(g.party.id(g)==who and a.hp==0 and g.nearby()[0][0]==key and g.nearby()[0][1].begins_with("救援"),"downed companion has priority "+who)
	g=Game.new(g.vault.folder)
	s=g.s
	a=g.party.member(g)
	check(a!=null and a.hp==0 and s.folk[who].jobs==jobs,"downed state restored "+who)
	g.interact(key)
	g.interact(key)
	check(a.hp==50 and s.food==1 and s.folk[who].mem.back().key=="aid" and s.folk[who].jobs==jobs,"aid spends one meal "+who)
	g=Game.new(g.vault.folder)
	s=g.s
	a=g.party.member(g)
	check(s.food==1 and a.hp==50 and s.joined==story,"aid persists "+who)
	s.folk[who].rations=0
	a.hp=20
	tick(g)
	check(a.hp==20 and s.food==1,"keep emergency meal "+who)
	s.food=2
	tick(g)
	check(a.hp==56 and s.food==1,"wound care "+who)
	s.food=2
	a.hp=20
	tick(g)
	check(a.hp==20 and s.food==2,"wound care cooldown "+who)
	var gate=g.by_id("gate")
	gate.hp=1
	gate.awake=true
	s.p.pos=gate.pos+Vector2.DOWN
	a.pos=s.p.pos
	a.cd=0.0
	tick(g)
	check(gate.hp==0 and s.loot.has("gate") and not "gate" in s.folk[who].bag and s.folk[who].mem.back().key=="battle","team drop at gate "+who)
	a.cd=0.0
	s.folk[who].stance="screen"
	s.shots=[{"pos":s.p.pos+Vector2.UP*1.5,"v":Vector2.DOWN,"life":2.0}]
	tick(g)
	check(s.shots.is_empty() and a.cd>0,"guard intercepts ordinary shot "+who)

func edge_cases():
	var h=party("tao")
	var mate=h.party.member(h)
	h.s.p.pos+=Vector2.UP*4
	h.s.folk.tao.stance="wait"
	h.s.folk.tao.until=0.8
	tick(h,30)
	check(mate.pos==h.HOME and h.s.folk.tao.jobs.is_empty(),"wait keeps follower in place")
	tick(h,45)
	check(h.party.together(h,1.5),"empty route follows after wait")
	h.harm(mate,110)
	h.guild.disband(h)
	tick(h,320)
	check(h.party.member(h)==null and mate.hp>0 and h.s.food==3,"disband restores autonomous recovery")
	var g=party("wu")
	var s=g.s
	var a=g.party.member(g)
	s.p.pos=Vector2(39,105.8)
	a.pos=Vector2(39,104.2)
	s.x.pos=s.p.pos
	s.pack=["ore0","frost"]
	s.sample=true
	s.p.hp=0
	tick(g)
	check(s.p.pos==g.HOME and s.pack==["frost"] and s.loot.has("ore0") and s.market.team=="" and s.folk.wu.jobs==["sleep"],"closed ford prevents rescue even beside Xia")
	check(a.hp==90 and a.pos==g.map.safe(g.guild.PEOPLE.wu[5]) and g.party.member(g)==null,"recovered at inn")
	g=party("mi")
	s=g.s
	s.food=0
	s.p.hp=0
	tick(g)
	check(s.p.hp==100 and s.market.team=="" and s.events.back().id=="return","no free revival")
	g=party("shi")
	s=g.s
	g.harm(g.party.member(g),120)
	g.vault.folder+="/missing"
	g.interact("folk_shi")
	check(g.party.member(g).hp==0 and g.s.food==3 and g.s.folk.shi.mem.back().key!="aid","failed save rolls back aid")
	g=world()
	s=g.s
	s.p.pos=g.CAMP
	s.decline_until=1.0
	check(not g.meet(true,35),"refusal blocks pact")
	s.clock=1.1
	g.meet(true,35)
	s.folk.xia.refuse=8.0
	check(not g.order("hold"),"refusal blocks direct order")
	s.p.hp=0
	tick(g)
	check(s.p.hp==45 and s.food==2 and s.folk.xia.refuse==8.0,"emergency does not erase refusal")

func _init():
	for who in ["xia","shi","mi","wu","tao"]: mutual(who)
	mutual("xia",true)
	edge_cases()
	print("PARTY23 pass=",passed," fail=",failed)
	quit(1 if failed else 0)
