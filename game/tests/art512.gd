extends SceneTree
# Offline checks of cast feedback and the six wearable effects. No renderer,
# player profile or input injection is required.
const Game=preload("res://expedition.gd")
const Hero=preload("res://traveler512.gd")
var failures=0
var g
var s
var last=""

func check(ok,what):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",what)

func reset():
	g=Game.new("")
	g.notice.connect(func(msg,_id): last=msg)
	s=g.s
	s.p.pos=Vector2(37,120)
	s.monsters.clear()

func enemy(at):
	var m=g.make_enemy("target",at,false,300)
	s.monsters.append(m)
	return m

func cues():
	reset()
	check(not g.spell("fire") and g.combat.fire_guide.kind=="empty" and last.contains("8 步"),"empty field states the actual lock range")
	var m=enemy(Vector2(46,120))
	check(not g.spell("fire") and g.combat.fire_guide.kind=="far" and last.contains("1 步"),"nine steps suggests closing by one")
	check(g.combat.fire_guide.end==Vector2(45,120) and g.combat.fire_guide.until-s.clock<1,"range marker stops at eight and expires")
	s.p.pos=Vector2(33,117)
	m.pos=Vector2(33,113)
	check(not g.spell("fire") and g.combat.fire_guide.kind=="wall" and last.contains("绕开"),"house distinguished from distance")
	check(g.combat.fire_guide.end!=m.pos and not g.clear(s.p.pos,g.combat.fire_guide.end),"guide ends at the obstruction")
	check(s.energy==100 and s.spell_cd==0 and s.missiles.is_empty() and s.effects.is_empty(),"all misses preserve resources, cooldown and flights")
	s.p.pos=Vector2(37,120)
	m.pos=Vector2(45,120)
	check(g.spell("fire") and g.combat.fire_guide.is_empty() and s.energy==74,"exact range lock clears prior miss")
	for i in 65: g.combat.tick(g,1.0/60)
	check(m.hp==252,"unmodified direct damage at the range limit")

func gear():
	reset()
	var m=enemy(Vector2(38,120))
	s.energy=50.0
	for item in ["blade","guard","trail"]: g.study.equip(g,"player",item)
	for i in 3:
		s.p.cd=0
		g.slash(s.p,true)
		s.clock+=0.42
	check(m.hp==210 and s.energy==56 and s.missiles.is_empty(),"gauntlet finisher adds 14 and restores 6")
	g.combat.harm(g,s.p,19)
	check(s.p.hp==85,"light armour reduces damage by four")
	check(s.study.slots.charm=="trail" and g.combat.cost(g,"fire")==26,"bell occupies its own slot")
	s.p.hurt=0.0
	for item in ["arc","shell","lens"]: g.study.equip(g,"player",item)
	check(Hero.weapon(s.study.slots)=="arc_sword" and g.combat.cost(g,"fire")==21,"moon sword and spell discount coexist")
	for i in 3:
		s.p.cd=0
		g.slash(s.p,true)
		s.clock+=0.42
	check(s.missiles.size()==1 and s.missiles[0].kind=="arc" and s.energy==56,"moon wave replaces gauntlet effect")
	g.combat.harm(g,s.p,13,true,"shot")
	check(s.p.hp==85 and s.p.shell_ready>s.clock,"solid shell starts recharge on parry")
	g.combat.harm(g,s.p,19)
	check(s.p.hp==66,"dark shell cannot block again")
	check(Hero.pose(s.p,0,0)==Hero.HURT,"recoil reads the hurt timer")
	check(Hero.pose(s.p,0.13,0)==Hero.DASH and Hero.pose(s.p,0.04,0)==Hero.LAND,"dash and landing differ from casting")
	s.p.hurt=0.0
	var seen=[]
	for t in [0.24,0.14,0.02]:
		s.p.swing=t
		seen.append(Hero.pose(s.p,0,0))
	check(seen==[Hero.CROUCH,Hero.LUNGE,Hero.CUT],"windup, lunge and recovery")
	s.p.swing=0.0
	s.p.cast=0.29
	check(Hero.pose(s.p,0,0)==Hero.CAST,"cast lift")
	s.p.cast=0.05
	check(Hero.pose(s.p,0,0)==Hero.RELEASE,"cast release")

func _init():
	cues()
	gear()
	print("art512 gameplay failures=",failures)
	quit(1 if failures else 0)
