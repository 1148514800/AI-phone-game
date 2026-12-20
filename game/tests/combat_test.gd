extends SceneTree
# Deterministic combat encounters using Expedition's state and real map.
# Tests deliberately isolate actors so damage, timings and line of sight
# can be checked without incidental attacks from other parts of the valley.

const Game=preload("res://expedition.gd")
const Combat=preload("res://combat.gd")
var combat=Combat.new()
var g
var s
var clear_field
var checks=0
var failures=0

func check(ok,desc):
	if ok:
		checks+=1
		print("PASS ",desc)
	else:
		failures+=1
		print("FAIL ",desc)

func reset_field():
	g.s=clear_field.duplicate(true)
	s=g.s
	g.fx.clear()

func place(index,at,thorn=false):
	var m=s.monsters[index]
	m.hp=70
	m.max_hp=70
	m.thorn=thorn
	m.pos=at
	m.home=at
	m.elite=false
	m.starter=false
	return m

func run(seconds):
	for i in roundi(seconds*50):
		s.clock+=0.02
		combat.tick(g,0.02)
		for m in s.monsters:
			m.cd=maxf(m.cd-0.02,0.0)
			combat.hostile(g,m,0.02)

func _init():
	g=Game.new("user://combat-test-"+Crypto.new().generate_random_bytes(6).hex_encode())
	for m in g.s.monsters: m.hp=0
	g.s.p.pos=Vector2(37,120)
	clear_field=g.s.duplicate(true)
	reset_field()
	check(not combat.cast(g,"fire") and s.energy==100,"no target does not consume energy")
	var a=place(0,Vector2(41,120),true)
	check(not combat.cast(g,"gale") and not combat.cast(g,"bolt"),"unknown spells cannot be cast")
	s.energy=20
	check(not combat.cast(g,"fire") and s.missiles.is_empty(),"insufficient energy")
	s.energy=100
	var b=place(1,Vector2(41,121),true)
	var c=place(2,Vector2(45,120),true)
	check(combat.cast(g,"fire") and s.energy==74 and s.missiles.size()==1 and s.recover_delay>1.3,"fire orb launches")
	s.p.cast=0.0
	check(not combat.cast(g,"fire") and s.energy==74,"cooldown rejects repeated input")
	run(0.24)
	check(a.hp==70 and b.hp==70,"charge and travel precede fire damage")
	check(g.save(),"in-flight checkpoint")
	var restored=Game.new(g.vault.folder)
	check(restored.s.missiles==s.missiles and restored.s.spell_cd==s.spell_cd,"flight and cooldown survive load")
	run(0.31)
	check(a.hp==22 and b.hp==43 and c.hp==70,"fire center, splash and out-of-range damage differ")
	b.wet=3.0
	run(1.8)
	check(a.hp==7 and b.hp==43,"three burn ticks and wet extinguishing")
	reset_field()
	a=place(0,Vector2(41,120),true)
	a.hp=48
	combat.cast(g,"fire")
	run(0.6)
	check(a.hp==0 and s.loot.has(a.id),"fire kill uses normal drop path")
	var ore=s.loot.duplicate()
	combat.harm(g,a,60)
	check(s.loot==ore,"dead targets cannot drop twice")
	reset_field()
	s.p.pos=Vector2(33,117)
	a=place(0,Vector2(33,113))
	check(not combat.cast(g,"fire") and s.energy==100,"house blocks target lock")
	reset_field()
	s.skills.append("bolt")
	a=place(0,Vector2(39,120))
	b=place(1,Vector2(41,120))
	c=place(2,Vector2(43,120))
	var d=place(3,Vector2(45,120))
	a.warn=0.55
	check(combat.cast(g,"bolt") and a.hp==27 and b.hp==33 and c.hp==39 and d.hp==70,"chain jumps once per target with falloff")
	check(a.warn==0 and a.stagger>0 and s.energy==68,"lightning interrupts charge")
	reset_field()
	s.skills.append("bolt")
	a=place(0,Vector2(39,120))
	a.wet=4
	b=place(1,Vector2(41,120))
	c=place(2,Vector2(43,120))
	d=place(3,Vector2(45,120))
	combat.cast(g,"bolt")
	check(a.hp==5 and d.hp==45 and a.wet==0,"wet conductor gains damage and fourth link")
	reset_field()
	s.skills.append("gale")
	a=place(0,Vector2(39,120))
	a.frozen=2
	b=place(1,Vector2(41,120))
	c=place(2,Vector2(43,122))
	s.shots=[{"pos":Vector2(41,120),"v":Vector2.LEFT,"life":1.0},{"pos":Vector2(41,123),"v":Vector2.LEFT,"life":1.0}]
	check(combat.cast(g,"gale"),"wind launches")
	run(.45)
	check(a.hp==3 and a.frozen==0 and b.hp==39 and c.hp==70,"wind shatters ice and cuts only the corridor once")
	check(s.shots.size()==1 and b.pos.x>41.7,"wind dispels thorns and pushes back")
	reset_field()
	s.skills.append("gale")
	s.shots=[{"pos":s.p.pos+Vector2(4,0),"v":Vector2.LEFT*6.7,"life":0.9}]
	check(g.spell("gale"),"defensive wind still targets an incoming thorn after caster death")
	for i in 20: g.tick(0.02,Vector2.ZERO,false)
	check(s.shots.is_empty() and s.p.hp==100,"world tick resolves the parry before contact")
	reset_field()
	a=place(0,Vector2(38,120))
	combat.slash(g,s.p,true)
	check(a.hp==51,"combo first cut")
	s.p.cd=0.0
	s.clock+=0.42
	combat.slash(g,s.p,true)
	s.p.cd=0.0
	s.clock+=0.42
	combat.slash(g,s.p,true)
	check(a.hp==0 and s.p.combo==2,"third cut finishes ordinary enemy")
	reset_field()
	a=place(0,Vector2(38,120))
	a.aim=Vector2.LEFT
	a.warn=0.6
	combat.slash(g,s.p,true)
	check(a.hp==62,"frontal slash glances off a charging boar")
	s.p.pos=Vector2(38,119)
	s.p.cd=0
	combat.slash(g,s.p,true)
	check(a.hp==39,"sidestep bypasses charge armor")
	s.p.pos=Vector2(37,120)
	s.p.cd=0
	combat.slash(g,s.p,true)
	check(a.hp==5 and a.warn==0,"finisher breaks ordinary armor and interrupts the rush")
	reset_field()
	s.power=3
	a=place(0,Vector2(38,120))
	combat.slash(g,s.p,true)
	check(a.hp==45,"upgrades strengthen melee")
	s.skills.append("bolt")
	combat.cast(g,"bolt")
	check(a.hp==0,"upgrades strengthen magic")
	reset_field()
	a=place(0,Vector2(41,120),true)
	run(0.90)
	check(s.shots.size()==1,"thorn opens with a single shot")
	s.shots.clear()
	run(2.60)
	check(s.shots.size()==3 and s.shots[0].v!=s.shots[1].v,"second volley is a telegraphed fan")
	reset_field()
	a=place(0,Vector2(41,120))
	a.hp=145
	a.max_hp=145
	a.elite=true
	run(0.1)
	check(a.warn>0 and s.p.hp==100,"elite telegraphs before charging")
	run(1.44)
	check(a.get("stomp",0)>0 and s.p.hp==82,"elite rush prepares second strike")
	check(a.pos.distance_to(s.p.pos)<1.0,"king stops at the warned strike point")
	s.p.hurt=0
	for tick in 48:
		if a.get("stomp",0)<=0.13: break
		g.tick(0.02,Vector2.ZERO,false)
	g.dodge(Vector2.UP)
	for i in 10: g.tick(0.02,Vector2.UP,false)
	check(s.p.hp==82 and a.stomp<=0,"dodge avoids stomp")
	reset_field()
	s.p.pos=Vector2(39,116)
	a=g.by_id("gate")
	a.hp=a.max_hp
	for i in 40: g.tick(0.02,Vector2.ZERO,false)
	check(a.warn<=0 and s.p.hp==100,"first encounter waits outside the inn")
	for i in 16: g.tick(0.02,Vector2.UP,false)
	check(a.warn>0 and g.spell("fire"),"first encounter telegraph can be countered with fire")
	for i in 30: g.tick(0.02,Vector2.ZERO,false)
	check(a.hp==0 and s.p.hp==100 and s.loot.has("gate"),"first fire strike wins without harm and grants real loot")
	print("COMBAT pass=",checks," fail=",failures)
	quit(1 if failures else 0)
