extends SceneTree
const Game=preload("res://expedition.gd")
var passed=0
var errors=0
var g
var page=""
var hud={"route_time":0}
var msg=""
var ai
var b
class Session:
	var cancelled=false
	func invalidate(): cancelled=true

func check(ok,title):
	if ok: passed+=1
	else: errors+=1
	print("PASS " if ok else "FAIL ",title)

func toast(line,_sound):
	msg=line

func show_page(where):
	page=where

func begin(number=40):
	g=Game.new("user://reach-spec-"+Crypto.new().generate_random_bytes(10).hex_encode())
	g.s.reach.seed=number
	ai=Session.new()
	b=g.reach
	g.panel.connect(show_page)

func site(id):
	page=""
	g.s.p.pos=b.SITES[id][0]
	g.interact("far_"+id)

func ask(action):
	msg=""
	b.book.action(self,action)

func branch(number,choice):
	begin(number)
	var s=g.s
	var r=s.reach
	site("post")
	ask("ride_mouth")
	check(s.p.pos.x==56,"No unvisited lift")
	ask("ride_pier")
	check(s.p.pos==b.SITES.pier[0] and ai.cancelled,"Carriage and request invalidation")
	b.pulse(g)
	check(r.outfitted and s.monsters.size()==29 and r.alarm==1,"Seeded event activated")
	s.clock=r.matures+1
	b.pulse(g)
	check(g.by_id("tide")!=null and r.alarm==2,"Unattended night tide spawns threat")
	site("hall")
	ask("take_pump")
	check(r.task=="pump" and b.next_site(g)==b.need(r),"Regional order points at missing part")
	var resources=b.gather_spots(g).duplicate()
	var loc=resources.front()
	s.p.pos=loc
	g.interact("herb_"+str(b.HERBS.find(loc)))
	g.interact("herb_"+str(b.HERBS.find(loc)))
	check(r.herbs==1 and b.gather_spots(g).size()==1,"Harvest physically consumed once")
	site("mill")
	ask("flow_"+choice)
	check(r.flow=="","No material, no power")
	site(b.need(r))
	check(b.ready(g) and r.herbs==2,"Seed-specific repair materials")
	site("mill")
	s.p.pos=g.HOME
	ask("flow_"+choice)
	check(r.flow=="","Stale interaction cannot repair remotely")
	site("mill")
	ask("flow_"+choice)
	check(r.flow==choice and g.by_id("tide").hp==0 and r.alarm==0,"Repair ends surge")
	site("mill")
	ask("flow_"+("wood" if choice=="town" else "town"))
	check(r.flow==choice,"Cannot claim both branches")
	site("hall")
	ask("far_pay")
	site("hall")
	ask("take_pump")
	ask("far_pay")
	check(r.credit==8 and r.task=="" and s.done.has("paid_pump"),"Single receipt")
	site("inn")
	s.p.hp=30
	ask("far_rest")
	check(s.p.hp==100 and r.credit==(8 if choice=="town" else 7),"Free inn only with power")
	s.clock+=100
	b.pulse(g)
	check(b.gather_spots(g).size()==(4 if choice=="wood" else 1),"Visible harvest after 100s reflects irrigation")
	check(g.save(),"Save regional event")
	var h=Game.new(g.vault.folder)
	check(h.s.reach==r and h.reach.gather_spots(h)==b.gather_spots(g) and h.by_id("tide").hp==0,"Persistent resources and branch")
	site("hall")
	var offer=b.demand(g)
	var available=s.market.medicine if offer=="medicine" else s.camp_stock
	var bal=r.credit
	ask("offer_"+offer)
	site("hall")
	ask("offer_"+offer)
	check(r.credit==bal+3 and (s.market.medicine if offer=="medicine" else s.camp_stock)==available+1 and g.vault.restore().reach.supply_season==s.market.season,"One replenishment per market season")
	print("WORLD ",number," ",choice," ",resources," ",b.need(r)," tune=",b.order(r)," tide=",g.by_id("tide").home)
	return [resources,b.need(r),b.order(r),g.by_id("tide").home]

func relics():
	begin()
	var s=g.s
	var r=s.reach
	site("mouth")
	b.pulse(g)
	site("vault")
	check(not r.book and not s.done.has("far_vault"),"Vault sealed")
	site("east")
	ask("far_tune")
	check(r.tuned.is_empty() and r.mark=="rift","Incorrect tone resets")
	site("rift")
	site("west")
	ask("far_tune")
	var h=Game.new(g.vault.folder)
	check(h.s.reach.tuned==["west"] and h.s.skills.has("bolt"),"One resonator and book restored")
	site("east")
	ask("far_tune")
	site("bell")
	ask("far_ring")
	site("vault")
	site("vault")
	check(r.rung and r.book and r.credit==7 and r.tuned.size()==2,"Ritual and one grimoire reward")
	s.energy=4
	var mob=g.by_id("wild_0")
	g.combat._burst(g,{"power":0,"pos":mob.pos})
	check(s.energy==12,"Learned fire refund")
	site("glade")
	check(r.worn=="lens" and g.combat.cost(g,"bolt")==27,"Secret lens modifies mana cost")
	site("smith")
	s.sample=true
	s.pack=["frost","ore17"]
	r.herbs=2
	ask("make_blade")
	check(r.worn=="blade" and s.pack==["frost"] and r.herbs==0,"Trade preserves chapter crystal")
	site("smith")
	ask("buy_guard")
	s.p.hurt=0
	g.harm(s.p,12)
	check(r.credit==3 and s.p.hp==92,"Armor absorbs four")
	site("tutor")
	ask("learn_gale30")
	s.p.pos=g.Valley.POINTS.wind[0]
	g.unseal("wind")
	check(r.credit==0 and s.skills.count("gale")==1 and s.done.has("wind"),"Town learning plus original chest")
	page="way_pack"
	ask("wear_blade")
	s.p.pos=mob.pos+Vector2.LEFT
	s.p.next_cut=s.clock+1
	s.p.combo=1
	s.p.cd=0
	s.p.hurt=0
	s.p.cast=0
	s.energy=10
	mob.hp=90
	g.slash(s.p,true)
	check(s.energy==16 and mob.hp==42,"Gauntlet finisher")
	begin(33)
	site("mouth")
	b.pulse(g)
	var boss=g.by_id("deep_bell")
	check(boss.hp>450 and boss.elite and not b.fallen(g),"Guardian guards bell")
	var hero=g.s.p
	hero.pos=Vector2(108,19)
	g.s.skills.append("bolt")
	for i in 2200:
		if boss.hp<=0: break
		var dist=hero.pos.distance_to(boss.pos)
		var dir=g.map.step_to(hero.pos,boss.pos) if dist>1.2 else Vector2.ZERO
		if hero.hp<50: g.eat()
		if boss.warn>0.3 and boss.wet<=0 and g.s.water>0 and g.s.energy>=46: g.cast(false)
		if boss.wet>0: g.spell("bolt")
		if boss.warn>0 and boss.warn<0.19 and g.s.dodge<=0: g.dodge(boss.aim.orthogonal())
		if boss.get("stomp",0)>0 and dist<3.5: dir=boss.pos.direction_to(hero.pos)
		g.tick(0.02,dir,dist<2)
	print("Bell duel hp=",boss.hp," elapsed=",g.s.clock," player=",hero.hp," food=",g.s.food)
	check(boss.hp==0 and hero.hp>0 and hero.pos.x>=80,"Live standalone duel without retreat")
	site("bell")
	ask("far_ring")
	check(g.s.reach.rung and g.s.reach.tuned.is_empty(),"Combat route can ring without ritual")

func compatibility():
	begin()
	var s=g.s
	s.reach.clear()
	for key in ["econ","society","careers","reach"]: s.erase(key)
	s.paid=true
	s.sample=true
	s.desk=["frost"]
	s.upgrade="water"
	s.power=2
	s.folk.wu.xp=14
	check(g.save(),"2.3.1 shaped snapshot")
	var h=Game.new(g.vault.folder)
	check(h.s.reach.regions=={"home":1} and h.s.folk.wu.xp==14 and h.s.power==2 and h.s.desk==["frost"] and h.s.paid and h.s.upgrade=="water","Additive migration")
	var again=Game.new(g.vault.folder)
	check(h.s.reach.seed==again.s.reach.seed,"Legacy world seed stable across first loads")
	check(h.save(),"Migrated save")
	h.s.reach.worn="blade"
	check(not h.save(),"Cannot wear unowned equipment")
	h=Game.new(g.vault.folder)
	check(h.s.reach.worn=="" and h.s.power==2,"Last good generation retained")
	begin()
	g.s.p.pos=g.s.x.pos
	check(g.meet(true,35),"Start with Xia")
	site("post")
	ask("ride_pier")
	check(g.s.p.pos==b.SITES.post[0],"Cannot teleport a distant partner")
	g.s.x.pos=g.s.p.pos
	ask("ride_pier")
	check(g.s.p.pos.x==88 and g.together(),"Side by side in town")
	check(g.plan_context("xia","chat","我们在哪？").status.place=="灯河镇","Model sees town")
	begin()
	b.set_east(g,"rift")
	site("post")
	ask("ride_pier")
	check(b.next_site(g)=="rift","Transit preserves destination")
	b.set_east(g,"post")
	b.pulse(g)
	check(b.next_site(g)!="post","Walk past a sign without getting stuck")
	var f=g.s.folk.shi
	f.actor.pos=g.DESK
	g.s.p.pos=g.DESK
	f.mission="east_reed"
	f.jobs=["east_home","sleep"]
	check(not g.guild.can_join(g,"shi"),"No last-second eastern home reward")

func reunion():
	begin()
	var words="用蜜蜡向岚铎换了口粮，换上鸣铃霜杖"
	g.guild.remember(g,"mi","east_market","上次拿荧穗换了口粮","smith",1)
	g.guild.remember(g,"mi","east_market",words,"smith",1)
	for i in 50: g.guild.remember(g,"mi","route","日常行程 "+str(i),"player",1)
	check(g.save(),"Trade truth saved after memory eviction")
	g=Game.new(g.vault.folder)
	var question="这趟远行拿什么和岚铎换了东西？"
	var ctx=g.plan_context("mi","chat",question)
	check(ctx.status.get("last_trade")==words and words in ctx.memories[0],"Latest merchant record outranks recurring news")
	check(g.council.local_chat(g,"mi",question) and words in g.s.folk.mi.dialog.back().text,"Local account matches the actual exchange")
	check(not g.plan_context("shi","chat",question).status.has("last_trade"),"No borrowing another traveller's purchase")

func _init():
	reunion()
	var a=branch(40,"wood")
	var c=branch(43,"town")
	check(a[0]!=c[0] and a[1]!=c[1] and a[2]!=c[2] and a[3]!=c[3],"Independent resource, fault, puzzle and surge changes")
	relics()
	compatibility()
	print("REACH30 pass=",passed," fail=",errors)
	quit(int(errors>0))
