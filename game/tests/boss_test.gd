extends SceneTree
const Game=preload("res://expedition.gd")
var g
var passed=0
var failed=0
var nonce=Crypto.new().generate_random_bytes(10).hex_encode()

func check(ok,label):
	if ok: passed+=1
	else: failed+=1
	print("PASS " if ok else "FAIL ",label)

func arena(id):
	g=Game.new("user://duels/"+nonce+str(passed))
	var s=g.s
	s.p.pos=Vector2(39,119)
	s.skills=["fire","bolt","gale"]
	for other in s.monsters:
		if other.id!=id: other.hp=0
	var m=g.by_id(id)
	m.home=Vector2(39,116)
	m.pos=m.home
	return m

func stage():
	var m=arena("watcher")
	var s=g.s
	var v=g.combat.boss
	check(m.max_hp==650 and g.by_id("briar").max_hp==588,"new life totals apply at spawn")
	g.combat.harm(g,m,48,true,"fire")
	check(m.hp==643,"armoured watcher resists fire")
	m.wet=3.0
	m.warn=1.0
	check(g.spell("bolt") and v.open(m) and m.hp==578 and m.warn==0,"wet lightning interrupts charge, breaks armour and spends wet status")
	g.combat.harm(g,m,500,true,"finish")
	check(m.hp==325 and m.roar>0 and m.warn==0 and not v.open(m),"massive followup cannot skip the second phase")
	check(g.save(),"save during lethal transition")
	g=Game.new(g.vault.folder)
	s=g.s
	m=g.by_id("watcher")
	check(m.roar==v.ROAR and m.hp==325,"roar resumes from snapshot")
	m.roar=0.1
	v.update(g,m,0.11)
	check(s.p.hp==82 and s.p.pos.distance_to(m.pos)>4.8,"unguarded roar damages and displaces")
	m=arena("watcher")
	s=g.s
	m.roar=0.08
	m.hp=71
	s.roll=0.1
	v.update(g,m,0.1)
	check(s.p.hp==100 and s.p.pos==Vector2(39,119),"dodging negates both damage and knockback")
	s.roll=0.0
	m.stomp=0.05
	g.combat.hostile(g,m,0.1)
	check(m.echo>0 and s.p.hp==100,"second phase adds an announced outer wave after stomp")
	m.echo=0.05
	check(g.save(),"outer wave saved")
	g=Game.new(g.vault.folder)
	m=g.by_id("watcher")
	s=g.s
	g.combat.hostile(g,m,0.1)
	check(s.p.hp==83 and v.open(m),"outer band punishes lingering and opens counter after reload")
	s.p.pos=m.pos+Vector2.RIGHT
	s.p.hurt=0
	m.echo=0.05
	g.combat.hostile(g,m,0.1)
	check(s.p.hp==83,"inside the green ring is safe")
	var hp=m.hp
	g.combat.harm(g,m,48,true,"fire")
	check(hp-m.hp==48,"a resisted element deals full damage during an opening")
	m.opening=0.2
	v.update(g,m,0.21)
	check(not v.open(m),"counter window shuts")

func thorns():
	var m=arena("briar")
	var s=g.s
	var v=g.combat.boss
	m.warn=0.75
	var hp=m.hp
	g.spell("bolt")
	check(m.hp==hp-6 and m.warn>0,"briar resists dry lightning without losing its attack")
	m.hp=56
	m.aim=Vector2.DOWN
	m.warn=0.04
	m.fan=true
	g.combat.hostile(g,m,0.05)
	check(m.echo>0 and s.shots.size()==3,"initial three-spike fan telegraphs an echo")
	g.combat.hostile(g,m,v.ECHO+0.01)
	check(s.shots.size()==7 and s.shots[1].v!=s.shots[4].v,"delayed four-spike volley interleaves trajectories")
	m.root_cd=0.1
	g.chapter._briar(g,m,0.12)
	var sites=g.chapter.patches(m)
	check(sites.size()==3 and sites[0]==s.p.pos,"second-stage root tracks three locations once")
	s.p.pos=sites[1]
	g.chapter._briar(g,m,v.ROOT+0.01)
	check(s.p.hp==83 and not v.open(m),"standing on a flanking circle takes damage, no free opening")
	s.p.pos=m.pos+Vector2.DOWN*3
	m.root_cd=0.05
	g.chapter._briar(g,m,0.06)
	s.p.pos=m.pos+Vector2.DOWN*0.75
	s.p.hurt=0
	g.chapter._briar(g,m,v.ROOT+0.01)
	check(s.p.hp==83 and v.open(m),"avoid all three marks to open the core")
	m.echo=0.4
	m.frozen=0.5
	g.combat.hostile(g,m,0.1)
	check(m.echo==0 and s.shots.size()==7,"freeze cancels pending fan echo")

func ally():
	for id in ["xia","shi","mi","wu"]:
		var m=arena("watcher")
		var s=g.s
		var a=g.guild.actor(s,id)
		var v=g.combat.boss
		a.pos=m.pos+Vector2.DOWN*1.5
		check(not v.support(g,id,0.02) and m.hp==m.max_hp,"solo traveller cannot steal an elite "+id)
		s.market.team=id
		s.folk[id].stance="break"
		check(v.support(g,id,0.02) and m.hp==m.max_hp-12 and m.opening>1.8,"coordinated strike opens armour "+id)
		check(s.folk[id].mem.any(func(e):return e.key=="boss" and e.peer=="player"),"real shared action recorded "+id)
		s.folk[id].stance="screen"
		s.shots.append({"pos":s.p.pos+Vector2.UP,"v":Vector2.DOWN*6.5,"damage":17,"life":1.0})
		a.cd=0.0
		var hp=m.hp
		check(v.support(g,id,0.02) and s.shots.is_empty() and m.hp==hp,"protect interrupts an incoming spike instead of attacking "+id)
		a.cd=0.0
		s.p.pos=m.pos+Vector2.DOWN*2
		m.stomp=0.35
		v.support(g,id,0.02)
		g.combat.hostile(g,m,0.36)
		check(s.p.hp==100 and s.p.hurt==0,"protect shields without faking an injury "+id)
		a.cd=0.0
		s.p.pos=m.pos+Vector2.DOWN*2
		s.folk[id].stance="break"
		m.hp=1
		s.hunt_state="active"
		s.hunt_target=m.id
		s.hunt=1
		v.support(g,id,0.02)
		check(m.hp==0 and s.loot.has(m.id) and not m.id in s.folk[id].bag and s.hunt_state=="won","ally kill preserves bounty and player loot "+id)

func upgrade():
	var m=arena("watcher")
	var v=g.combat.boss
	m.erase("duel22")
	m.max_hp=145
	m.hp=72
	m.roar=0.31
	m.focus="player"
	var dead=g.by_id("briar")
	dead.max_hp=128
	dead.erase("duel22")
	check(g.save(),"legacy wounded guardian and defeated briar can be loaded together")
	g=Game.new(g.vault.folder)
	m=g.by_id("watcher")
	check(m.max_hp==650 and m.hp==323 and v.furious(m) and m.roar==0.31,"old damage ratio and telegraph survive health migration")
	check(g.by_id("briar").hp==0,"no resurrection after migration")
	v.prepare(m)
	check(m.hp==323,"upgraded life never multiplies twice")
	var next=g.make_enemy("chief4",Vector2(39,118),true,185,true)
	check(next.hp==613 and next.max_hp==613,"new bounty scales before entering map")
	check(g.by_id("gate").max_hp==48,"starter keeps one fireball difficulty")

func targeting():
	for id in ["xia","shi","mi","wu"]:
		var m=arena("watcher")
		var v=g.combat.boss
		var s=g.s
		var a=g.guild.actor(s,id)
		a.pos=m.pos+Vector2(1,0)
		check(is_same(v.pick(g,m),s.p),"off-party traveller excluded "+id)
		if id=="xia": s.joined=true
		else: s.market.team=id
		g.combat.hostile(g,m,0.02)
		check(m.focus==id and m.warn>0 and m.aim==Vector2.RIGHT,"windup selects actual nearby teammate "+id)
		a.pos=m.pos+Vector2(0,-4)
		g.combat.hostile(g,m,0.1)
		check(m.focus==id and m.aim==Vector2.RIGHT,"windup cannot retarget mid-cue "+id)
		a.pos=m.pos+Vector2(1,0)
		a.hp=0
		check(is_same(v.pick(g,m),s.p) and v.targets(g).size()==1,"no dead target or body blocking "+id)
		a.hp=50
		s.p.pos=m.pos+Vector2.DOWN*1.5
		a.pos=m.pos+Vector2.RIGHT*2
		check(is_same(v.pick(g,m),s.p),"closer player selected without shield "+id)
		s.folk[id].stance="screen"
		check(is_same(v.pick(g,m),a),"stance permits ally to draw aggro "+id)
	var briar=arena("briar")
	var s=g.s
	s.market.team="mi"
	var mi=g.guild.actor(s,"mi")
	mi.pos=briar.pos+Vector2.DOWN
	briar.root_cd=0.08
	g.chapter._briar(g,briar,0.1)
	check(briar.focus=="mi" and briar.patch==mi.pos,"briar commits roots to a guild ally")
	s.p.pos=briar.pos+Vector2.DOWN*4
	g.chapter._briar(g,briar,1.5)
	check(mi.hp==73 and s.p.hp==100,"ally actually takes predicted root damage")
	var outside=g.guild.actor(s,"wu")
	outside.pos=mi.pos
	var hp=outside.hp
	mi.hurt=0
	s.monsters.clear()
	var projectile={"pos":mi.pos,"v":Vector2.ZERO,"elite":true,"life":1.0,"damage":13}
	s.shots.append(projectile)
	g.tick(0.02,Vector2.ZERO,false)
	check(mi.hp==60 and outside.hp==hp and s.shots.is_empty(),"elite projectile strikes once and ignores spectator")

func _init():
	stage()
	thorns()
	ally()
	upgrade()
	targeting()
	print("BOSS pass=",passed," fail=",failed)
	quit(0 if failed==0 else 1)
