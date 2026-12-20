extends SceneTree
# Fixed encounters isolate cast trajectories from the travellers' automatic AI.
# Use the actual Expedition, save validator, terrain and progress ledger.
const Game=preload("res://expedition.gd")
var g
var s
var baseline
var passed=0
var failed=0

func check(ok,line):
	print("PASS " if ok else "FAIL ",line)
	if ok: passed+=1
	else: failed+=1

func arena():
	g.s=baseline.duplicate(true)
	s=g.s
	g.guild.refresh(g)
	g.fx.clear()

func place(index,x,y=120):
	var m=s.monsters[index]
	m.pos=Vector2(x,y)
	m.home=m.pos
	m.hp=200
	m.max_hp=200
	m.thorn=true
	m.elite=false
	return m

func advance(seconds):
	for i in roundi(seconds*50):
		s.clock+=0.02
		s.p.cast=maxf(0,s.p.cast-0.02)
		g.combat.tick(g,0.02)

func master(skill,who="player"):
	g.study.learn(g,who,skill)
	g.study.study_hint(g,who,skill)
	for i in g.study.NEED: g.study.practice(g,who,skill)

func restore():
	var previous=s.missiles.duplicate(true)
	check(g.save(),"checkpoint with active effect")
	g=Game.new(g.vault.folder)
	s=g.s
	check(s.missiles==previous,"snapshot restores rays, practice flag and owners")

func ice():
	arena()
	check(not g.spell("spike") and not g.spell("quake") and s.energy==100,"no lock, no expense")
	var a=place(0,39)
	var b=place(1,42)
	var c=place(2,42,121.7)
	a.wet=3.0
	b.warn=0.5
	check(g.spell("spike") and s.energy==76 and not g.spell("quake"),"ice cost and shared cooldown")
	advance(0.52)
	check(a.hp==172 and a.wet==0 and a.frozen>2 and a.guard>5,"wet target freezes longer and gains immunity")
	check(b.hp==172 and b.frozen>1.4 and b.warn==0 and c.hp==200,"ice pierces along a single line and cancels the warning")
	check(s.study.xp.spike==1,"one cast, two hits and one practice")
	advance(0.64)
	check(g.spell("gale"),"wind follow-up within freeze window")
	advance(0.36)
	check(a.hp==105 and a.frozen==0 and b.hp==105,"two shatters from one wind cast")
	advance(0.52)
	g.spell("spike")
	advance(0.45)
	check(a.hp==77 and a.frozen==0 and b.frozen==0,"freeze immunity survives shatter")
	arena()
	a=place(0,39)
	a.elite=true
	a.warn=0.44
	g.spell("spike")
	advance(0.4)
	check(a.frozen==0 and a.warn>0 and a.hp>180,"armoured boss shrugs off dry ice")
	a.wet=4.0
	advance(0.8)
	g.spell("spike")
	advance(0.4)
	check(a.frozen>0 and a.warn==0 and g.combat.boss.open(a),"wet boss can be frozen")
	arena()
	master("spike")
	a=place(0,38)
	b=place(1,42,121.7)
	c=place(2,42,118.3)
	g.spell("spike")
	advance(0.08)
	check(s.missiles[0].rays.size()==3 and a.hp==172,"overlapping fan hits only once")
	restore()
	advance(0.52)
	check(s.monsters[0].hp==172 and s.monsters[1].hp==172 and s.monsters[2].hp==172,"both outside paths persist after loading")
	arena()
	a=place(0,41)
	g.spell("spike")
	a.pos.y+=3
	advance(0.6)
	check(a.hp==200 and not s.study.xp.has("spike"),"an aimed miss grants no practice")

func earth():
	arena()
	var a=place(0,40)
	a.thorn=false
	a.rush=0.6
	var b=place(1,44)
	b.thorn=false
	b.warn=0.5
	check(g.spell("quake") and s.energy==70 and a.rush==0 and a.hp==165,"quake spends 30 and stops a rush")
	b.pos.x=42
	b.rush=0.55
	s.shots.append({"pos":b.pos,"v":Vector2.LEFT,"life":1.0})
	advance(0.04)
	check(b.hp==200 and b.rush==0 and b.warn==0 and s.shots.size()==1,"new rushes blocked by residual ground but ordinary shots fly through")
	advance(1.64)
	g.spell("fire")
	advance(0.5)
	check(a.hp==99 and b.hp==155 and s.missiles.is_empty(),"lava consumes fracture and adds radius and damage")
	check(s.study.xp.quake==1 and s.study.xp.fire==1,"field and chain do not inflate experience")
	arena()
	master("quake")
	a=place(0,40)
	g.spell("quake")
	advance(1.0)
	restore()
	s.shots=[{"pos":a.pos,"v":Vector2.RIGHT,"life":0.8},{"pos":Vector2(44,120),"v":Vector2.LEFT,"life":0.8}]
	advance(0.05)
	check(s.shots.size()==1 and s.shots[0].pos.x==44,"upgraded field shields its footprint after reload")
	advance(2.1)
	s.shots[0].pos=a.pos
	advance(0.08)
	check(s.shots.size()==1 and s.missiles.is_empty(),"ground expires in three seconds")

func refinements():
	arena()
	master("fire")
	var a=place(0,41)
	var b=place(1,44)
	check(g.spell("fire"),"advanced fire launches")
	advance(0.55)
	check(a.hp==152 and b.hp==200 and s.missiles[0].kind=="cinder","fire leaves a hazard at the impact point")
	a.pos=Vector2(44,120)
	b.pos=Vector2(40,120)
	advance(3.1)
	check(a.hp==152 and b.hp==172 and s.missiles.is_empty(),"four ground pulses punish a late entrant, not a target who left")
	arena()
	master("bolt")
	a=place(0,39)
	b=place(1,45)
	g.spell("bolt")
	a.pos.x=43
	b.pos.x=39
	advance(0.74)
	check(a.hp==157 and b.hp==200,"delayed lightning telegraphs before resolving")
	advance(0.2)
	check(a.hp==157 and b.hp==178 and s.missiles.is_empty(),"second lightning strikes the original location")
	arena()
	master("gale")
	a=place(0,40)
	g.spell("gale")
	advance(0.56)
	check(a.hp==169 and s.missiles[0].returning,"wind reverses after first pass")
	s.shots.append({"pos":Vector2(42,120),"v":Vector2.LEFT,"life":1.0})
	advance(0.6)
	check(a.hp==152 and s.shots.is_empty() and s.missiles.is_empty(),"return path parries a late projectile and hits again")
	arena()
	a=place(0,40)
	b=place(1,44,122)
	g.spell("fire")
	advance(1.1)
	b.pos=Vector2(40,122)
	g.spell("gale")
	advance(0.4)
	check(a.hp==107 and a.burn==0 and b.hp==200 and b.burn==3,"wind consumes embers to spread fire off the blade path")
	arena()
	s.shots.append({"pos":Vector2(41,120),"v":Vector2.LEFT,"life":1.0})
	g.spell("gale")
	advance(0.6)
	check(s.study.xp.gale==1,"a real parry is practice too")

func equipment():
	arena()
	var a=place(0,38)
	var b=place(1,42)
	g.study.equip(g,"player","arc")
	g.study.equip(g,"player","lens")
	g.study.equip(g,"player","shell")
	check(g.combat.cost(g,"spike")==19 and g.combat.cost(g,"quake")==25,"lens retains its slot alongside weapon and armour")
	for i in 3:
		s.p.cd=0
		g.slash(s.p,true)
		s.clock+=0.5
	check(a.hp==124 and b.hp==200 and s.missiles.size()==1,"third slash launches one separate sword wave")
	advance(0.46)
	check(a.hp==104 and b.hp==180,"wave reaches through a second enemy")
	var hero=s.p
	g.combat.harm(g,hero,13,true,"shot")
	check(hero.hp==100 and hero.shell_ready>s.clock+9.9,"one projectile blocked by armour")
	g.harm(hero,19)
	check(hero.hp==81,"next heavy hit during cooldown still lands")
	s.clock+=10
	hero.hurt=0
	g.harm(hero,19)
	check(hero.hp==81,"heavy hit blocked once cooldown expires")
	arena()
	g.study.equip(g,"player","shell")
	a=place(0,38)
	a.thorn=false
	a.rush=0.6
	a.aim=Vector2.LEFT
	for i in 6: g.tick(0.02,Vector2.ZERO,false)
	check(a.rush==0 and s.p.hp==100 and s.p.shell_ready>s.clock,"a parried rush cannot immediately hit the same traveller again")
	arena()
	g.study.equip(g,"player","shell")
	s.shots=[{"pos":s.p.pos,"v":Vector2.LEFT,"life":1.0,"damage":9}]
	g.tick(0.02,Vector2.ZERO,false)
	check(s.shots.is_empty() and s.p.hp==100 and s.p.shell_ready>s.clock,"world tick identifies and blocks weak projectiles too")
	arena()
	a=place(0,38)
	a.breed="prism"
	g.combat.harm(g,a,20,true,"bolt")
	g.combat.harm(g,a,20,true,"bolt")
	check(a.hp==176 and a.resist=="bolt","prism adapts to a repeated element")
	g.combat.harm(g,a,20,true,"spike")
	check(a.hp==146 and a.resist=="spike","element switch breaks the previous facet")
	g.combat.harm(g,a,20,true,"melee")
	check(a.hp==120 and a.resist=="","melee breaks the prism's resistance")

func companions():
	arena()
	var a=place(0,40)
	var b=place(1,41)
	b.elite=true
	var c=place(2,41)
	c.starter=true
	var actor=g.guild.actor(s,"tao")
	actor.pos=s.p.pos
	a.hp=53
	check(not g.combat.npc_cast(g,"tao","fire",b) and not g.combat.npc_cast(g,"tao","fire",c),"solo NPC cannot target boss or gate")
	check(g.combat.npc_cast(g,"tao","fire",a),"guild caster launches a real missile")
	advance(0.16)
	restore()
	a=s.monsters[0]
	advance(0.44)
	check(a.hp==5 and s.monsters[1].hp==200 and s.monsters[2].hp==200,"blast cannot tag protected neighbours")
	check(s.folk.tao.study.xp.fire==1 and s.study.xp.is_empty(),"practice belongs to original caster")
	g.combat.hostile(g,a,0.56)
	check(a.hp==0 and a.id in s.folk.tao.bag and not s.loot.has(a.id) and g.fighter=="","delayed solo burn credits the caster and restores fighter")
	arena()
	a=place(0,40)
	b=place(1,42,121.7)
	actor=g.guild.actor(s,"mi")
	actor.pos=s.p.pos
	s.market.team="mi"
	master("spike","mi")
	a.hp=28
	check(g.combat.npc_cast(g,"mi","spike",a),"team caster uses learned advanced ice")
	advance(0.5)
	check(a.id in s.loot and not a.id in s.folk.mi.bag and b.frozen>0 and s.energy==100,"team kill grants shared loot and fan freezes the flank")
	g.spell("gale")
	advance(0.5)
	check(b.hp==105 and b.frozen==0,"traveller can shatter the ally's ice")
	arena()
	a=place(0,38)
	actor=g.guild.actor(s,"shi")
	g.study.equip(g,"shi","blade")
	g.study.equip(g,"shi","guard")
	actor.focus31=20.0
	for i in 3: g.combat.npc_strike(g,"shi",a,24)
	g.harm(actor,10)
	check(actor.focus31==26 and a.hp==114 and actor.hp==102,"NPC three-hit bonus, focus and armour are personal")

func _init():
	g=Game.new("user://elements31-"+Crypto.new().generate_random_bytes(6).hex_encode())
	for m in g.s.monsters: m.hp=0
	g.s.p.pos=Vector2(37,120)
	for skill in g.study.NAMES: g.study.learn(g,"player",skill)
	baseline=g.s.duplicate(true)
	ice()
	earth()
	refinements()
	equipment()
	companions()
	print("ELEMENTS31 pass=",passed," fail=",failed)
	quit(1 if failed else 0)
