extends SceneTree
const World=preload("res://expedition.gd")
var errors=0
var passed=0

func check(ok,what):
	if ok: passed+=1
	else: errors+=1
	print("PASS " if ok else "FAIL ",what)

func fresh():
	return World.new("user://check21-"+Crypto.new().generate_random_bytes(9).hex_encode())

func run_for(g,seconds):
	for i in roundi(seconds*50): g.tick(0.02,Vector2.ZERO,false)

func resources():
	var g=fresh()
	var s=g.s
	check(not g.eat() and s.food==3,"no waste at full supplies")
	s.p.pos=Vector2(39,114)
	check(g.spell("fire"),"cast at gate")
	run_for(g,0.3)
	check(is_equal_approx(s.energy,74.0),"cast pauses energy regeneration")
	g.dodge(Vector2.RIGHT)
	check(s.energy==58 and s.roll>0,"dodge competes for energy")
	check(g.eat() and s.food==2 and s.energy==100,"full health can spend food for immediate energy")
	s.p.hp=18
	check(not g.eat() and s.food==2,"food cooldown")
	g=World.new(g.vault.folder)
	s=g.s
	check(s.meal_cd>=4.9 and s.food==2 and not g.eat(),"meal and cooldown restored together")
	s.p.hp=33
	s.energy=22
	s.meal_cd=0
	check(g.eat() and s.energy==64 and s.p.hp==69,"one ration restores 36 life and 42 energy")
	s.p.pos=g.Valley.POINTS.camp[0]
	var enemy=g.make_enemy("ambush",s.p.pos+Vector2.LEFT,false)
	s.monsters.append(enemy)
	s.water=0
	s.energy=30
	g.interact("camp")
	check(s.water==0 and s.energy==30,"no partial rest while under threat")
	for m in s.monsters: m.hp=0
	s.p.hp=19
	s.food=0
	g.interact("camp")
	check(s.food==1 and s.camp_stock==1 and s.p.hp==62 and s.energy==100,"camp bounded recovery and real reserve")
	s.food=0
	g.interact("camp")
	s.food=0
	g.interact("camp")
	check(s.camp_stock==0 and s.food==0,"cannot farm infinite camp supplies")
	g.retreat(false)
	check(s.food==3 and s.p.hp==100 and s.p.pos==g.HOME and s.meal_cd==0,"withdraw for preparation")
	s.p.pos=g.Valley.POINTS.leak[0]
	s.energy=0
	s.p.hp=40
	g.interact("leak")
	check(s.energy==0 and s.p.hp==40,"spring only refills water")
	s.p.pos=g.Valley.POINTS.well[0]
	g.interact("well")
	check(s.energy==100 and s.p.hp==100,"safe village rest")

func social():
	var g=fresh()
	var s=g.s
	var c=g.council
	for id in g.guild.IDS:
		var before=s.folk[id].jobs.duplicate()
		check(c.local_chat(g,id,"你准备去哪？") and s.folk[id].jobs==before and s.folk[id].dialog.size()==1,"distinct dialogue histories, no implied order: "+id)
	g.guild.remember(g,"shi","pair","和弥朔组队去西桥","mi")
	check(c.ground(g,"shi","talk","和陶茵搭的伙。").contains("弥朔"),"wrongly attributed teammate corrected from event")
	check(c.ground(g,"shi","talk","西桥那边还有药草吗？")=="西桥那边还有药草吗？","ordinary speech preserved")
	s.p.pos=g.CAMP
	g.meet(true,35)
	s.p.pos=Vector2(54,88)
	s.x.pos=Vector2(55,88)
	check(g.accept_plan("xia","decline","稍后再说","模拟","chat"),"chat refusal recorded")
	g.scout.think(g)
	check(s.mode=="follow" and s.folk.xia.refuse>s.clock,"field refusal blocks immediate rule replacement")
	var folder=g.vault.folder
	g=World.new(folder)
	check(g.council.blocked(g,"xia") and g.s.dispatch_log.size()==g.guild.IDS.size()+1,"refusal and log survive load")
	var bad=g.s.duplicate(true)
	bad.folk.mi.rounds=[]
	check(not g.vault.write(bad),"reject invalid memory schema")
	bad=g.s.duplicate(true)
	bad.meal_cd="never"
	check(not g.vault.write(bad),"reject invalid resource cooldown")
	var h=fresh()
	h.s.food=0
	check(h.accept_plan("tao","share","我送一份","模拟","chat"),"meal delivery picked")
	var stock=h.s.folk.tao.rations
	check(h.s.food==0,"no remote transfer")
	run_for(h,3.6)
	check(h.s.food==1 and h.s.folk.tao.rations==stock-1,"contact transfers exactly one from real stock")
	var p=fresh()
	p.s.food=0
	p.s.folk.shi.rations=1
	check(p.accept_plan("shi","share","走来了","模拟","chat"),"second delivery picked")
	p.s.p.pos=Vector2(47,10)
	# Isolate the timeout from combat-triggered automatic retreat.
	for m in p.s.monsters: m.hp=0
	run_for(p,25)
	check(not "aid" in p.s.folk.shi.jobs and p.s.food==0,"abort unreachable delivery after 24s")
	var q=fresh()
	q.s.saga.next=15.0 # Wu must be on the individual seed route.
	run_for(q,12)
	var f=q.s.folk.wu
	var orig=f.jobs.duplicate()
	check(q.accept_plan("wu","cautious","绕开兽群","模拟","field"),"moving actor chooses cautious travel")
	check(q.guild.speed(q.s,"wu")<3 and f.jobs==orig,"tactic changes actual speed without abandoning the mission")
	q.s.clock+=21
	check(q.guild.speed(q.s,"wu")>3,"timed stance expires")
	var failed=fresh()
	failed.vault.folder+="/missing"
	check(not failed.accept_plan("tao","talk","没写入","模拟","chat") and failed.s.dispatch_log.is_empty(),"failed write cannot manufacture dialogue")

func _init():
	resources()
	social()
	print("PHASE21 pass=",passed," fail=",errors)
	quit(0 if not errors else 1)
