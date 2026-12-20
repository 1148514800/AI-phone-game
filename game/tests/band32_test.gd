extends SceneTree
# Offline engine probes. The party composition is fixed here to isolate
# movement, costs, rescue and attribution from the negotiation tests.
const Game=preload("res://expedition.gd")
const Band=preload("res://band.gd")
var passed=0
var failed=0

func check(ok,label):
	if ok: passed+=1
	else: failed+=1
	print("PASS " if ok else "FAIL ",label)

func world(n=32):
	var g=Game.new("user://band32-"+Crypto.new().generate_random_bytes(10).hex_encode())
	g.s.reach.seed=n
	return g

func rally(g,ids,player=false):
	if not g.s.saga.event: g.tales.post(g)
	g.tales.start(g,ids,ids[0],"equal")
	var t=g.s.saga.team
	if player: t.player=true
	return t

func resource_rules():
	var g=world()
	var s=g.s
	var a=s.folk.shi.actor
	var pos=Vector2(39,120)
	a.pos=pos
	var m=g.make_enemy("spar",pos+Vector2.LEFT*2,false,240)
	s.monsters.append(m)
	a.focus31=29.0
	check(not g.combat.npc_cast(g,"shi","quake",m) and m.hp==240,"No cast when below the same 30 point cost")
	a.focus31=100.0
	check(g.combat.npc_cast(g,"shi","quake",m) and m.hp<240 and a.focus31==70 and s.energy==100,"A real hit spends the caster's focus")
	g.party.recover(g,"shi",a,0.1)
	check(a.focus31==70 and not g.combat.npc_cast(g,"shi","quake",m),"Recovery delay and shared cooldown")
	s.clock=1.5
	g.party.recover(g,"shi",a,0.5)
	check(absf(a.focus31-71.2)<0.001,"Combat regeneration is 2.4 per second")
	m.hp=0
	s.clock=2.0
	a.walk=true
	g.party.recover(g,"shi",a,0.5)
	a.walk=false
	g.party.recover(g,"shi",a,0.5)
	check(absf(a.focus31-77.2)<0.001,"Walking and resting follow the 5 / 7 rates")
	a.focus31=15.0
	check(not g.party.dodge(g,a,Vector2.RIGHT),"Low focus cannot dodge")
	a.focus31=45.0
	check(g.party.dodge(g,a,Vector2.RIGHT) and a.focus31==29.0 and not g.party.dodge(g,a,Vector2.RIGHT),"One paid dodge, never double-spend")
	g.harm(a,15)
	check(a.hp==108,"Active dodge avoids damage")
	check(g.save(),"Store the ongoing dodge")
	g=Game.new(g.vault.folder)
	a=g.s.folk.shi.actor
	check(a.focus31==29.0 and not g.party.dodge(g,a,Vector2.RIGHT),"Dodge cost and cooldown survive reload")
	g.s.clock+=0.32
	g.harm(a,15)
	check(a.hp==93,"Dodge is no longer active")
	g.party.meal(g,a)
	check(a.focus31==71.0 and not g.party.can_eat(g,a),"A meal restores 42 focus and starts cooldown")
	g.s.clock+=5.0
	check(g.party.can_eat(g,a),"Meal cooldown runs on the game clock")

func aid_rules():
	var g=world()
	var s=g.s
	var t=rally(g,["shi","mi","wu"],true)
	check(t.ids.size()==3 and t.player and g.party.id(g)=="" and g.party.allied(g,"wu"),"Four people without claiming the story pact")
	check(Band.valid(t) and not Band.valid({"hits":{"shi":-1}}) and not Band.valid({"hits":{"forged":1}}),"No negative or fictitious hit credits")
	var helper=s.folk.mi.actor
	var victim=s.folk.shi.actor
	helper.pos=g.DESK
	victim.pos=helper.pos+Vector2.RIGHT*3.5
	s.folk.mi.rations=2
	s.folk.wu.rations=0
	g.combat.harm(g,victim,999)
	g.tick(0.04,Vector2.ZERO,false)
	check(victim.hp==0 and s.folk.mi.rations==2 and helper.pos.x>g.DESK.x,"A rescuer must walk over before spending food")
	for i in 20: g.tick(0.04,Vector2.ZERO,false)
	check(victim.hp==50 and s.folk.mi.rations==1 and s.food==3,"Exactly one personal ration to rescue another NPC")
	check(s.folk.mi.trust.get("shi",0)>0 and s.folk.shi.trust.get("mi",0)>0 and g.save(),"Reciprocal trust and rescue can be saved")
	g=Game.new(g.vault.folder)
	s=g.s
	check(s.folk.shi.actor.hp==50 and s.folk.mi.rations==1,"No duplicate rescue on reload")
	s.p.pos=s.folk.mi.actor.pos
	s.p.hp=0
	s.food=0
	g.tick(0.04,Vector2.ZERO,false)
	check(s.p.hp==45 and s.folk.mi.rations==0 and s.food==0,"The medic can rescue an empty-handed player")
	s.food=2
	s.folk.wu.actor.hp=0
	s.folk.wu.actor.pos=s.p.pos
	s.folk.mi.actor.focus31=37.0
	s.folk.shi.actor.focus31=28.0
	s.folk.shi.actor.pos=Vector2(48,120)
	g.party.rest(g,true)
	check(s.folk.mi.actor.focus31==100 and s.folk.shi.actor.focus31==28 and s.folk.wu.actor.hp==0,"Rest reaches nearby living teammates only")
	check(g.party.aid(g,"wu") and s.food==1 and s.folk.wu.actor.hp==50 and not g.party.aid(g,"wu"),"Player aid is available for a third member exactly once")
	for id in s.saga.team.ids: g.guild.actor(s,id).hp=0
	for i in 280:
		g.tick(0.04,Vector2.ZERO,false)
		if not s.saga.team: break
	check(s.saga.team.is_empty(),"A fallen team without a medic cannot deadlock the event")

func march(seed_num,ids):
	var g=world(seed_num)
	if seed_num==127: g.s.reach.alarm=2
	var t=rally(g,ids)
	var s=g.s
	var e=s.saga.event
	var start=s.p.pos
	var bag=s.reach.credit
	var formed=false
	var saved=false
	var mixed=false
	var turn=false
	var prev=""
	var site=e.at
	for frame in 25*240:
		g.tick(0.04,Vector2.ZERO,false)
		if not s.saga.team: break
		t=s.saga.team
		if t.phase!=prev:
			print("BAND route seed=",seed_num," clock=",s.clock," title=",e.title," site=",site," phase=",t.phase," hits=",t.hits)
			prev=t.phase
		if frame%375==0: print("BAND party ",frame/25,"s positions=",ids.map(func(who):return g.guild.actor(s,who).pos)," hp=",ids.map(func(who):return g.guild.actor(s,who).hp))
		if t.hits.size()>1: mixed=true
		if t.phase=="return": turn=true
		if t.phase!="out": continue
		if not formed:
			formed=ids.all(func(id):return s.folk[id].rations>0 and "water" not in s.folk[id].bag)
		if saved or g.guild.actor(s,ids.front()).pos.distance_to(g.DESK)<8: continue
		var before=t.duplicate(true)
		check(g.save(),"Save the column while travelling")
		g=Game.new(g.vault.folder)
		s=g.s
		t=s.saga.team
		check(t==before,"Restored party preserves the agreed trip")
		saved=true
	check(formed and saved,"The party prepared real rations before departure")
	check(mixed and turn,"At least two members dealt damage to marked foes and returned")
	check(e.foes.all(func(key):return not g.by_id(key) or g.by_id(key).hp==0),"All live foes were defeated")
	check(not s.saga.team and ids.all(func(id):return g.guild.actor(s,id).pos.distance_to(g.DESK)<4.0),"All arrived at the inn before disbanding")
	check(s.p.pos==start and not s.joined and s.reach.credit==bag,"No input and no unearned player share")

func lead():
	var g=world(58)
	var s=g.s
	g.tales.post(g)
	var e=s.saga.event
	check(g.tales.command(g,"lead_shi") and g.tales.command(g,"lead_mi") and g.tales.command(g,"lead_tao"),"Recruit three companions directly at the desk")
	check(not g.tales.command(g,"lead_xia") and not g.meet(true,35),"No overflow and no second team through the story pact")
	var t=s.saga.team
	for frame in 25*10: g.tick(0.04,Vector2.ZERO,false)
	check(t.phase=="prep" and g.tales.command(g,"depart"),"Player controls departure after preparation")
	var followed=false
	var returned=false
	var assist=false
	for frame in 25*120:
		if not s.saga.team: break
		var at=g.DESK if t.phase=="return" or g.tales.all_fallen(g) else e.at
		var move=g.map.step_to(s.p.pos,at) if s.p.pos.distance_to(at)>1.2 else Vector2.ZERO
		g.tick(0.04,move,true)
		if t.phase=="out" and s.p.pos.distance_to(g.DESK)>14 and t.ids.all(func(id):return g.guild.actor(s,id).pos.distance_to(s.p.pos)<5.5): followed=true
		if t.phase=="return":
			returned=true
			if t.ids.any(func(id):return id in t.hits): assist=true
	check(followed and returned and assist,"Three companions actually followed and fought under player leadership")
	check(s.saga.completed==1 and "player" in s.saga.chronicle[0].awards and s.saga.chronicle[0].awards.size()==4,"Exactly four shares on a completed escort")
	if s.saga.chronicle: print("BAND player led ",s.saga.chronicle[0])

func _init():
	resource_rules()
	aid_rules()
	march(32,["shi","mi"])
	march(71,["wu","tao","xia"])
	march(127,["mi","wu"])
	lead()
	print("BAND32 pass=",passed," fail=",failed)
	quit(1 if failed else 0)
