extends RefCounted
# Positions and speeds are in map cells. All live attacks belong to the world
# snapshot; no timers or delayed callbacks may damage a later journey.

var boss=preload("res://boss.gd").new()
const COST = {"fire":26, "bolt":32, "gale":20, "spike":24, "quake":30}
const COOL = {"fire":1.05, "bolt":1.45, "gale":0.80, "spike":1.08, "quake":1.60}
const REACH = {"fire":8.0, "bolt":7.5, "gale":8.6, "spike":8.0, "quake":6.5}
const FIRE_RADIUS = 2.4
const LAVA_RADIUS = 3.25
const SPREAD_RADIUS = 2.25
const CINDER_RADIUS = 1.9
const QUAKE_RADIUS = 2.55
const ECHO_RADIUS = 1.65
const ECHO_DELAY = 0.82
const FIELD_TIME = 3.0
const STOMP_RADIUS = 2.5
const FAN = 0.285

func _effect(s, kind, pos, span, ray=Vector2.ZERO):
	if s.effects.size() >= 32:
		s.effects.pop_front()
	s.effects.append({"kind":kind, "pos":pos, "span":span, "ttl":span, "ray":ray})

# NPCs on their own may fight ordinary enemies, never finish a bounty or
# steal the first encounter. Apply the same filter to every collateral hit.
func _eligible(m,solo):
	return m.hp>0 and not (solo and (m.get("elite",false) or m.has("wild") or m.get("starter",false) or m.id in ["briar","spectrum","nightglass"]))

func _target(g, at, reach, skip=[], favor_wet=false, solo=false):
	var pick=null
	var best=INF
	for m in g.s.monsters:
		if not _eligible(m,solo) or m.id in skip: continue
		var d=at.distance_to(m.pos)
		if d>reach: continue
		# Prefer a charging enemy within reach; lightning seeks wet conductors.
		var score=d-(1.0 if m.warn>0 else 0.0)-(2.0 if favor_wet and m.wet>0 else 0.0)
		if score<best and g.clear(at,m.pos):
			pick=m
			best=score
	return pick

func cost(g,id,who="player"):
	var price=COST[id]-(5 if g.study.equipped(g,who,"lens") else 0)
	if id=="bolt" and g.s.has("voyages") and g.voyages.done(g.s,"post",who)=="beacon":
		var caster=g.s.p if who=="player" else g.guild.actor(g.s,who)
		if caster.pos.x>=132: price-=4
	return price

# Transient cast feedback only. No delayed effect, saved target or new cost.
var fire_guide={}

func _miss_fire(g):
	var origin=g.s.p.pos
	var nearest=null
	var distance=REACH.fire+4.0
	for m in g.s.monsters:
		if not _eligible(m,false): continue
		var d=origin.distance_to(m.pos)
		if d<distance:
			nearest=m
			distance=d
	var reach=int(REACH.fire)
	fire_guide={"at":origin,"end":origin,"kind":"empty","until":g.s.clock+0.94}
	if nearest==null: return "火球射程 %d 步 · 靠近敌人再试"%reach
	if distance>REACH.fire:
		fire_guide.kind="far"
		fire_guide.end=origin+origin.direction_to(nearest.pos)*REACH.fire
		return "火球射程 %d 步 · 再靠近约 %d 步"%[reach,ceili(distance-REACH.fire)]
	# Lock has already failed. Stop the guide at the first obstructed
	# sample rather than showing the exact location of a hidden enemy.
	fire_guide.kind="wall"
	var count=maxi(1,ceili(distance*5))
	for i in range(1,count+1):
		var point=origin.lerp(nearest.pos,float(i)/count)
		fire_guide.end=point
		if not g.clear(origin,point): break
	return "火球被挡住了 · 绕开障碍再施法"

func cast(g,id):
	var s=g.s
	var a=s.p
	if not COST.has(id) or id not in s.skills or a.hp<=0: return false
	if s.spell_cd>0 or a.cast>0 or s.roll>0: return false
	var price=cost(g,id)
	if s.energy<price:
		g.notice.emit("精力不足，歇一会儿。","")
		return false
	var target=_target(g,a.pos,REACH[id],[],id=="bolt")
	var aim=target.pos if target!=null else null
	# An incoming thorn remains a valid defensive target after its caster dies.
	if id=="gale" and aim==null:
		var best=REACH.gale
		for shot in s.shots:
			var d=shot.pos.distance_to(a.pos)
			if d<best and shot.v.dot(a.pos-shot.pos)>0 and g.clear(a.pos,shot.pos):
				aim=shot.pos
				best=d
	if aim==null:
		g.notice.emit(_miss_fire(g) if id=="fire" else "靠近看得见的敌人，再施法。","")
		return false
	fire_guide.clear()
	s.energy-=price
	s.recover_delay=1.35
	s.spell_cd=COOL[id]
	s.spell_total=COOL[id]
	_launch_spell(g,"player",a,id,target,aim,false)
	return true

func npc_cast(g,who,skill,foe):
	if who not in g.guild.IDS or skill not in COST or foe==null: return false
	if skill not in g.study.skills(g,who): return false
	var a=g.guild.actor(g.s,who)
	var solo=not g.party.allied(g,who) or not g.in_reach(a.pos,8)
	var price=cost(g,skill,who)
	if a.hp<=0 or not _eligible(foe,solo) or a.get("focus31",100.0)<price: return false
	if a.cast>0 or g.s.clock<a.get("spell_ready31",0.0) or g.s.clock<a.get("evade_end",0.0): return false
	if a.pos.distance_to(foe.pos)>REACH[skill] or not g.clear(a.pos,foe.pos): return false
	a.focus31=a.get("focus31",100.0)-price
	a.spell_ready31=g.s.clock+COOL[skill]
	a.recover32=g.s.clock+1.35
	_launch_spell(g,who,a,skill,foe,foe.pos,solo)
	return true

func _launch_spell(g,who,a,id,target,aim,solo):
	var s=g.s
	var dir=a.pos.direction_to(aim)
	if dir.is_zero_approx(): dir=Vector2.UP
	a.look=dir
	a.cast=0.31
	if g.near(a.pos,11):
		g.sound.emit("ice" if id=="spike" else "spell_burst" if id=="quake" else "spell_"+id)
	var orb={"kind":id, "who":who, "solo":solo, "advanced":g.study.advanced(g,who,id),
		"pos":a.pos, "dir":dir, "target":target.id if target!=null else "", "passed":[],
		"age":0.0, "range":REACH[id]+0.5, "power":s.power if who=="player" else 0}
	match id:
		"bolt":
			_lightning(g,target,orb)
			if orb.advanced:
				# The second strike is anchored to the first impact. A moving
				# enemy can leave it, or another one can cross the mark.
				orb.kind="echo"
				orb.pos=aim
				s.missiles.append(orb)
		"quake":
			orb.pos=aim
			_effect(s,"fault",aim,0.48,dir)
			_quake(g,orb,true)
			s.missiles.append(orb)
		"spike":
			# Share one hit list across all three paths even after a save.
			orb.rays=[{"pos":a.pos,"dir":dir}]
			if orb.advanced:
				for angle in [-0.32,0.32]: orb.rays.append({"pos":a.pos,"dir":dir.rotated(angle)})
			s.missiles.append(orb)
			_effect(s,"snow",a.pos,0.33,dir)
		_:
			s.missiles.append(orb)
			_effect(s,"spark" if id=="fire" else "gust",a.pos,0.24,dir)

func _practice(g,orb):
	if orb.get("practiced",false) or orb.get("kind","") not in COST: return
	orb.practiced=true
	g.currents.lab.hit(g,orb.get("who","player"),orb.kind)
	g.study.practice(g,orb.get("who","player"),orb.kind)

# A guild member can be doing something else by the time a missile lands.
# Restore the original attacker's kill attribution only around this damage.
func _deal(g,source,m,damage,kind):
	var who=source.get("who","player")
	var previous=g.fighter
	g.fighter=who if source.get("solo",false) else ""
	harm(g,m,damage,who=="player",kind,who)
	g.fighter=previous

func _label(g,m,line):
	# A combo and a prism reaction can both trigger on the same frame.
	var at=m.pos+Vector2(-0.34*(line.length()-1),-1.45)
	for e in g.fx:
		if e.size()==3 and e[1]>0.45 and absf(e[0].x-at.x)<2.5 and absf(e[0].y-at.y)<0.9:
			at.y-=1.0
	g.fx.append([at,0.64,line])

func _lightning(g,target,orb):
	var s=g.s
	var hit=[]
	var start=target.pos+Vector2(-0.7,-8.5)
	var jumps=3
	while target!=null and hit.size()<jumps:
		var wet=target.wet>0
		if wet: jumps=4
		var end=target.pos
		_effect(s,"bolt",end,0.41,start-end)
		hit.append(target.id)
		if not target.get("elite",false) or boss.open(target) or (wet and boss.conductive(g,target)):
			_interrupt(target,0.65 if wet else 0.24)
		if target.get("elite",false) and wet and boss.conductive(g,target):
			target.charged_until=s.clock+5.0
			boss.expose(g,target,1.65)
		if wet:
			if orb.get("who")=="player": g.currents.use(g,"wake")
			if orb.get("who")=="player" and g.study.Margins.active(s,"foam"):
				for i in range(s.shots.size()-1,-1,-1):
					var at=s.shots[i].pos
					if at.distance_squared_to(end)<=12.25 and g.clear(end,at):
						s.shots.remove_at(i)
						_effect(s,"shell",at,.24)
			target.wet=0.0
			_label(g,target,"导电")
		_practice(g,orb)
		_deal(g,orb,target,43+4*orb.power-6*(hit.size()-1)+(22 if wet else 0),"bolt")
		start=end
		if hit.size()>=jumps: break
		target=_target(g,end,6.2 if wet else 4.5,hit,true,orb.solo)

func _ignite(m,source):
	m.burn=3
	m.ember=0.53
	m.ember_who=source.get("who","player")
	m.ember_solo=source.get("solo",false)

func _inside(g,orb,m,radius):
	return _eligible(m,orb.get("solo",false)) and m.pos.distance_squared_to(orb.pos)<=radius*radius and g.clear(orb.pos,m.pos)

func _burst(g,orb):
	var s=g.s
	var center=orb.pos
	var lava=false
	for zone in s.missiles:
		if zone.kind=="quake" and not zone.get("spent",false) and center.distance_to(zone.pos)<=QUAKE_RADIUS and g.clear(center,zone.pos):
			zone.spent=true
			lava=true
			_label(g,orb,"熔爆")
			break
	_effect(s,"lava" if lava else "burst",center,0.52)
	if g.near(center,12): g.sound.emit("spell_burst")
	var echo=orb.get("who","player")=="player" and s.get("reach",{}).get("book",false)
	for m in s.monsters:
		if not _inside(g,orb,m,LAVA_RADIUS if lava else FIRE_RADIUS): continue
		var close=m.pos.distance_to(center)<=1.2
		_ignite(m,orb)
		m.wet=0.0
		if echo and close:
			s.energy=minf(100.0,s.energy+8.0)
			echo=false
		_practice(g,orb)
		_deal(g,orb,m,(48 if close else 27)+5*orb.power+(18 if lava else 0),"fire")
	if orb.get("advanced",false):
		orb.kind="cinder"
		orb.age=0.0
		orb.next_pulse=0.75
		s.missiles.append(orb)

func _spread(g,blade,origin):
	origin.burn=0
	_label(g,origin,"燎原")
	_effect(g.s,"spread",origin.pos,0.44,blade.dir)
	for m in g.s.monsters:
		if m.id==origin.id or m.wet>0 or m.frozen>0 or not _eligible(m,blade.get("solo",false)): continue
		if m.pos.distance_to(origin.pos)<=SPREAD_RADIUS and g.clear(origin.pos,m.pos):
			_ignite(m,blade)

func _gust(g,blade):
	var s=g.s
	var wave=blade.kind=="arc"
	if not wave:
		for i in range(s.shots.size()-1,-1,-1):
			var shot=s.shots[i]
			if blade.pos.distance_to(shot.pos)<1.38 and g.clear(blade.pos,shot.pos):
				_effect(s,"gust",shot.pos,0.2,blade.dir)
				s.shots.remove_at(i)
				if blade.get("who")=="player": g.currents.use(g,"echo")
				if blade.get("who")=="player" and g.study.Margins.active(s,"chime") and s.dodge>0:
					s.dodge=0.0
					_label(g,s.p,"听风")
				_practice(g,blade)
	for m in s.monsters:
		if not _eligible(m,blade.get("solo",false)) or m.id in blade.passed: continue
		var delta=m.pos-blade.pos
		if absf(blade.dir.dot(delta))>0.65 or absf(blade.dir.cross(delta))>1.25: continue
		if not g.clear(blade.pos,m.pos): continue
		blade.passed.append(m.id)
		if wave:
			_deal(g,blade,m,20+2*blade.power,"melee")
			continue
		var bonus=0
		if m.frozen>0:
			m.frozen=0.0
			bonus=36
			_label(g,m,"碎冰")
			_effect(s,"shatter",m.pos,0.40)
			if m.get("elite",false): boss.expose(g,m,1.65)
		elif m.get("burn",0)>0 and m.wet<=0:
			bonus=14
			_spread(g,blade,m)
		if not m.get("elite",false) or boss.open(m): _interrupt(m,0.24)
		if not m.thorn and not m.get("elite",false):
			# Sweep in small increments so a shove never bypasses a barrier.
			for j in 5:
				if not g.move(m,blade.dir,0.27): break
		_practice(g,blade)
		_deal(g,blade,m,(17 if blade.get("returning",false) else 31)+4*blade.power+bonus,"gale")

func _spike(g,orb,distance):
	for i in range(orb.rays.size()-1,-1,-1):
		var ray=orb.rays[i]
		var point=ray.pos+ray.dir*distance
		if not g.clear(ray.pos,point):
			_effect(g.s,"shatter",ray.pos,0.26)
			orb.rays.remove_at(i)
			continue
		ray.pos=point
		for m in g.s.monsters:
			if not _eligible(m,orb.solo) or m.id in orb.passed or m.pos.distance_squared_to(point)>0.50: continue
			if not g.clear(point,m.pos): continue
			orb.passed.append(m.id)
			var wet=m.wet>0
			if m.guard<=0 and m.get("roar",0)<=0 and (not m.elite or wet or boss.open(m)):
				m.frozen=2.1 if wet else 1.6
				m.guard=m.frozen+3.0
				m.wet=0.0
				m.burn=0
				m.warn=0.0
				m.rush=0.0
				if wet:
					_label(g,m,"深冻")
					if orb.get("who","player")=="player": g.currents.use(g,"dew")
			_effect(g.s,"snow",m.pos,0.37,ray.dir)
			_practice(g,orb)
			_deal(g,orb,m,28+3*orb.power,"spike")

# Fractured ground stops new charges crossing it as well as the first one.
# Never interrupt a closed boss. Upgrading the field also blocks thorns.
func _quake(g,orb,initial):
	for m in g.s.monsters:
		if not initial and m.rush<=0 and m.warn<=0: continue
		if not _inside(g,orb,m,QUAKE_RADIUS): continue
		if (initial or not m.thorn) and (not m.elite or boss.open(m)):
			if m.rush>0 or m.warn>0:
				g.currents.road.record(g,orb.get("who","player"),"guard","interrupt")
				_label(g,m,"震断")
				_effect(g.s,"fault_stop",m.pos,0.33,m.aim)
			_interrupt(m,0.48)
		if initial:
			_practice(g,orb)
			_deal(g,orb,m,35+4*orb.power,"quake")
	if orb.advanced:
		var shots=g.s.shots
		for i in range(shots.size()-1,-1,-1):
			var pos=shots[i].pos
			if pos.distance_squared_to(orb.pos)>QUAKE_RADIUS*QUAKE_RADIUS or not g.clear(orb.pos,pos): continue
			_effect(g.s,"fault_stop",pos,0.34,-shots[i].v.normalized())
			shots.remove_at(i)
			_practice(g,orb)

func _field(g,orb):
	match orb.kind:
		"quake":
			if orb.get("spent",false) or orb.age>=FIELD_TIME: return true
			_quake(g,orb,false)
		"echo":
			if orb.age<ECHO_DELAY: return false
			_effect(g.s,"bolt",orb.pos,0.36,Vector2(0.7,-6.5))
			if g.near(orb.pos,10): g.sound.emit("spell_bolt")
			for m in g.s.monsters:
				if not _inside(g,orb,m,ECHO_RADIUS): continue
				if not m.elite or boss.open(m): _interrupt(m,0.38)
				_deal(g,orb,m,22+2*orb.power,"bolt")
			return true
		"cinder":
			while orb.age>=orb.next_pulse and orb.next_pulse<=FIELD_TIME:
				orb.next_pulse+=0.75
				for m in g.s.monsters:
					if m.wet>0 or m.frozen>0 or not _inside(g,orb,m,CINDER_RADIUS): continue
					_deal(g,orb,m,7+orb.power,"ember")
			return orb.age>=FIELD_TIME
	return false

func _finish_flight(g,orb):
	if orb.kind=="fire": _burst(g,orb)
	elif orb.kind=="gale" and orb.get("advanced",false) and not orb.get("returning",false):
		# Retrace this exact flight, including a turn at a wall.
		orb.returning=true
		orb.range=REACH.gale+0.5-orb.range
		orb.dir=-orb.dir
		orb.passed.clear()
		_effect(g.s,"gust",orb.pos,0.31,orb.dir)
		return false
	return true

func _advance(g,orb,dt):
	orb.age+=dt
	if orb.kind in ["quake","echo","cinder"]: return _field(g,orb)
	var fire=orb.kind=="fire"
	if fire and orb.age<=0.15: return false
	if fire:
		# Track modest lateral motion, without bending around obstacles.
		for m in g.s.monsters:
			if m.id!=orb.target or m.hp<=0: continue
			var aim=orb.pos.direction_to(m.pos)
			if aim.dot(orb.dir)>0.5:
				orb.dir=orb.dir.lerp(aim,minf(1,dt*9)).normalized()
			break
	var left=minf(orb.range,dt*(13.5 if fire else 17.5))
	while left>0:
		var step=minf(0.32,left)
		left-=step
		if orb.kind=="spike":
			_spike(g,orb,step)
			if orb.rays.is_empty(): return true
			orb.range-=step
			continue
		var next=orb.pos+step*orb.dir
		if not g.clear(orb.pos,next): return _finish_flight(g,orb)
		orb.range-=step
		orb.pos=next
		if fire:
			for m in g.s.monsters:
				if _eligible(m,orb.get("solo",false)) and orb.pos.distance_squared_to(m.pos)<0.64 and g.clear(orb.pos,m.pos):
					_burst(g,orb)
					return true
		else:
			_gust(g,orb)
	if orb.range>0.001: return false
	return _finish_flight(g,orb)

func tick(g,dt):
	var s=g.s
	s.spell_cd=maxf(0,s.spell_cd-dt)
	for i in range(s.effects.size()-1,-1,-1):
		s.effects[i].ttl-=dt
		if s.effects[i].ttl<=0: s.effects.remove_at(i)
	for i in range(s.missiles.size()-1,-1,-1):
		if _advance(g,s.missiles[i],dt):
			s.missiles.remove_at(i)

func _interrupt(m,duration):
	m.warn=0.0
	m.rush=0.0
	m.cd=maxf(m.cd,0.65)
	m.stagger=duration*(0.45 if m.get("elite",false) else 1.0)

static func armored(m):
	return not m.thorn and not m.get("starter",false) and m.frozen<=0 and (m.warn>0 or m.rush>0)

func _sword_wave(g,who,a,solo):
	var dir=Vector2.UP if a.look.is_zero_approx() else a.look.normalized()
	g.s.missiles.append({"kind":"arc", "who":who, "solo":solo, "pos":a.pos, "dir":dir,
		"target":"", "passed":[], "age":0.0, "range":6.0, "power":g.s.power if who=="player" else 0})

func npc_strike(g,who,m,damage):
	var a=g.guild.actor(g.s,who)
	var combo=(a.get("combo",0)+1)%3 if g.s.clock<a.get("next_cut",0.0) else 0
	a.combo=combo
	a.next_cut=g.s.clock+3.0
	if combo==2:
		g.currents.road.sweep(g,who,a)
		if g.study.equipped(g,who,"blade"):
			damage+=14
			a.focus31=minf(100.0,a.get("focus31",100.0)+6.0)
			_effect(g.s,"sweep",a.pos,0.31,a.look)
		if g.study.equipped(g,who,"arc"):
			_sword_wave(g,who,a,not g.party.allied(g,who) or not g.in_reach(a.pos,8))
	harm(g,m,damage,false,"melee",who)

func slash(g,a,is_player):
	var s=g.s
	if a.cd>0 or a.hp<=0: return
	if is_player and (s.roll>0 or a.cast>0 or s.lever=="p"): return
	var combo=0
	if is_player and s.clock<a.get("next_cut",0.0):
		combo=(a.get("combo",0)+1)%3
	var finisher=combo==2
	var gauntlet=finisher and g.study.equipped(g,"player","blade")
	a.cd=(0.66 if finisher else 0.40) if is_player else 0.82
	a.swing=0.24
	var reach=2.36 if finisher else 2.05
	var hit=_target(g,a.pos,reach)
	if hit!=null:
		var v=a.pos.direction_to(hit.pos)
		if not v.is_zero_approx(): a.look=v
		if is_player and finisher and s.wild.worn=="chime":
			s.dodge=maxf(0,s.dodge-.65)
			for shot in s.shots.duplicate():
				if g.in_reach(shot.pos,4): s.shots.erase(shot)
			_effect(s,"gust",a.pos,.48,a.look)
		if finisher and is_player: g.currents.road.sweep(g,"player",a)
		if gauntlet: s.energy=minf(100.0,s.energy+6.0)
		a.next_cut=s.clock+1.02
		a.combo=combo
	if finisher:
		_effect(s,"sweep",a.pos,0.31,a.look)
		if g.study.equipped(g,"player","arc"): _sword_wave(g,"player",a,false)
	g.sound.emit("sword")
	for m in s.monsters:
		if m.hp<=0 or m.pos.distance_to(a.pos)>reach or not g.clear(a.pos,m.pos): continue
		if not finisher and a.look.dot(a.pos.direction_to(m.pos))<0.15 and a.pos.distance_to(m.pos)>0.7: continue
		var damage=([19,23,34][combo]+s.power*2+(14 if gauntlet else 0)) if is_player else 14
		if not finisher and (armored(m) or m.get("breed","")=="warden" and m.wet<=0 and m.frozen<=0) and m.aim.dot(m.pos.direction_to(a.pos))>0.42:
			damage=ceili(damage*0.4)
			_effect(s,"block",m.pos,0.23,m.aim)
		if finisher and not m.get("elite",false):
			_interrupt(m,0.19)
		harm(g,m,damage,is_player,"finish" if finisher else "melee")

func _prism_hit(g,m,n,kind):
	var last=m.get("resist","")
	if kind in COST:
		m.resist=kind
		if last==kind:
			_label(g,m,"同系抵抗")
			_effect(g.s,"mirror",m.pos,0.41)
			return maxi(1,roundi(n*0.2))
		if last!="":
			_label(g,m,"换系击破")
			_effect(g.s,"shatter",m.pos,0.4)
			return roundi(n*1.5)
	elif kind in ["melee","finish","ally"]:
		if last!="":
			m.resist=""
			_label(g,m,"破棱")
			_effect(g.s,"shatter",m.pos,0.4)
		return roundi(n*1.3)
	return n

func _wearer(g,a):
	if is_same(a,g.s.p): return "player"
	if is_same(a,g.s.x): return "xia"
	for who in g.guild.IDS:
		if is_same(a,g.guild.actor(g.s,who)): return who
	return ""

func harm(g,a,n,is_player=true,kind="melee",caster=""):
	var s=g.s
	if a.hp<=0 or n<=0: return
	if not a.has("id"):
		if a.hurt>0 or a.get("evade_end",0.0)>s.clock or (is_same(a,s.p) and s.roll>0) or a.get("protected_until",0)>s.clock: return
		var who=_wearer(g,a)
		if who!="" and (kind=="shot" or n>=17) and s.clock>=a.get("shell_ready",0.0) and g.study.equipped(g,who,"shell"):
			a.shell_ready=s.clock+10.0
			g.currents.road.record(g,who,"guard","parry")
			_effect(s,"shell",a.pos,0.55,a.look)
			_label(g,a,"格挡")
			return "shell"
		if is_same(a,s.p) and kind=="shot" and s.get("sea",{}).get("wear",false): n=maxi(1,n-4)
		if who!="" and g.study.equipped(g,who,"guard"): n=maxi(1,n-4)
		a.hurt=0.78
		if g.near(a.pos,12): g.sound.emit("hit")
	else:
		if a.get("breed","")=="moth" and a.warn>0 and kind=="gale":
			_interrupt(a,.85)
			g.currents.road.record(g,"player" if is_player else caster,"guard","interrupt")
			_effect(s,"gust",a.pos,.4,a.aim)
			_label(g,a,"折翼")
		if a.has("wild"):
			n=g.wild.phase_hit(g,a,n,kind,caster)
			if n<=0: return
		if is_player and kind=="fire" and a.frozen>0 and s.wild.worn=="rill":
			a.frozen=0.0
			s.energy=minf(100,s.energy+15)
			if g.study.Margins.active(s,"rill") and s.water<3:
				s.water+=1
				_label(g,s.p,"凝露")
			_label(g,a,"汽爆")
			_effect(s,"shatter",a.pos,.46)
			for other in s.monsters:
				if other!=a and other.hp>0 and other.pos.distance_to(a.pos)<3.5 and g.clear(a.pos,other.pos): harm(g,other,18,true,"steam")
		if a.id=="reef_mother" and s.clock>=a.get("crack",0.0): n=maxi(1,n/4)
		if a.get("elite",false):
			n=boss.scale_hit(g,a,n,kind)
		elif a.get("breed","")=="prism":
			n=_prism_hit(g,a,n,kind)
		if s.get("saga",{}).get("team",{}):
			g.band.hit(g,a,"player" if is_player else caster)
		a.hurt=0.16
		if n>6: _effect(s,"strike",a.pos,0.22,a.look)
	a.hp=maxi(0,a.hp-n)
	if a.get("id","")=="ironjaw512" and n>0:
		g.voyages.strike(s,"player" if is_player else (caster if caster!="" else g.fighter),a.hp==0)
	g.fx.append([a.pos,0.45,"-"+str(n)])
	if a.hp!=0: return
	if a.has("id"):
		if a.get("elite",false) or a.has("wild"):
			g.currents.road.record(g,"player" if is_player else caster,"guard","champion")
		elif kind in ["melee","finish","ally"] and not a.get("starter",false):
			g.currents.road.record(g,"player" if is_player else caster,"guard","thorn" if a.get("thorn",false) else "duel")
		_effect(s,"fall",a.pos,0.41)
		g.on_kill(a,is_player,caster)
	elif not is_same(a,s.p):
		g.party.down(g,a)

func _stomp(g,m):
	_effect(g.s,"quake",m.pos,0.4)
	if g.near(m.pos,10): g.sound.emit("spell_burst")
	boss.area(g,m,STOMP_RADIUS,0,18)
	boss.recover(g,m)

func bolt_shot(g,m,angle,elite):
	g.s.shots.append({"pos":m.pos,"v":m.aim.rotated(angle)*(8.0 if elite else 6.7),
		"life":1.70,"elite":elite or m.has("wild"),"damage":13 if elite else (9 if m.get("starter",false) else 13)})

func _launch(g,m,elite):
	var fan=m.get("fan",false)
	for angle in ([-FAN,0.0,FAN] if fan else [0.0]):
		bolt_shot(g,m,angle,elite)
	if elite: boss.recover(g,m)

func hostile(g,m,dt):
	m.walk=false
	if m.hp<=0: return
	if m.wet!=0: m.wet=maxf(0,m.wet-dt)
	if m.guard!=0: m.guard=maxf(0,m.guard-dt)
	if m.frozen!=0: m.frozen=maxf(0,m.frozen-dt)
	if m.get("burn",0)>0:
		if m.frozen>0 or m.wet>0:
			m.burn=0
		else:
			m.ember-=dt
			if m.ember<=0:
				m.burn-=1
				m.ember=0.53
				_deal(g,{"who":m.get("ember_who","player"),"solo":m.get("ember_solo",false)},m,5,"ember")
				if m.hp<=0: return
	if m.get("elite",false) and boss.update(g,m,dt): return
	if m.has("wild"):
		g.wild.wave(g,m,dt)
		if m.pulse>0 or m.get("shell57",0)>0: return
	if m.frozen>0: return
	if m.get("stagger",0.0)>0:
		m.stagger-=dt
		return
	var s=g.s
	var elite=m.get("elite",false)
	var starter=m.get("starter",false)
	var enraged=elite and m.hp*2<m.get("max_hp",145)
	if m.get("stomp",0.0)>0:
		m.stomp-=dt
		if m.stomp<=0: _stomp(g,m)
		return
	if m.rush>0:
		m.rush-=dt
		if not g.move(m,m.aim,(12.0 if elite else 10.0)*dt):
			m.rush=0.0
			if not elite and not starter:
				_interrupt(m,1.05)
				if g.near(m.pos,10):
					_effect(s,"shatter",m.pos,.48)
					_label(g,m,"撞晕")
					g.sound.emit("hit")
				return
		for who in boss.targets(g) if elite or m.has("wild") else g.guild.contacts(g):
			if m.pos.distance_to(who.pos)<0.95 and g.clear(m.pos,who.pos):
				# End this particular rush on a shell parry. Otherwise the same
				# charge would damage the wearer again on the very next tick.
				if harm(g,who,18 if elite else (11 if starter else 19))=="shell":
					m.rush=0.0
					break
		if m.rush<=0 and elite:
			m.stomp=boss.STOMP
			if g.near(m.pos,8): g.sound.emit("alert")
		return
	if m.warn>0:
		m.warn-=dt
		if m.warn<=0:
			m.swing=0.25
			if m.thorn:
				_launch(g,m,elite)
			else:
				m.rush=m.get("reach",6.0)/12.0 if elite else 0.6
			if not (elite and m.thorn):
				m.cd=1.08 if enraged else (1.45 if elite else (2.3 if starter else 1.85))
		return
	# Telegraph and rush already have a locked aim. Only free actors need
	# target selection, keeping the same party priority and contact order.
	# Eligible allies are within 8 tiles of the traveller. Beyond 19 even
	# the nearest cannot engage (10 tiles) or beat an eligible guild contact.
	var a=s.p if m.pos.distance_squared_to(s.p.pos)>19*19 else boss.pick(g,m)
	if not elite and not starter and not m.has("wild") and m.id not in ["briar","nightglass"]:
		var closest=minf(40.0,m.pos.distance_squared_to(a.pos))
		for person in g.guild.contacts(g):
			if person.hp<=0 or person.pos.y>106: continue
			var d=m.pos.distance_squared_to(person.pos)
			if d<closest:
				a=person
				closest=d
	var dist=m.pos.distance_to(a.pos)
	if dist>(10.0 if elite else 8.0) or a.hp<=0 or m.pos.distance_to(m.home)>10.5:
		if not m.thorn and m.pos.distance_to(m.home)>0.45:
			g.move(m,g.map.step_to(m.pos,m.home),dt*2.0)
		return
	m.look=m.pos.direction_to(a.pos)
	if m.look.is_zero_approx(): m.look=Vector2.UP
	var engage=(9.2 if elite else 7.7) if m.thorn else 5.7
	if m.cd<=0 and dist<engage and g.clear(m.pos,a.pos) and not (elite and m.get("root_warn",0)>0):
		m.aim=m.look
		if elite: boss.lock_target(g,m,a)
		# The king commits to this particular impact point during the warning.
		# Ordinary chargers overshoot; the king stops by its prey and stomps.
		m.reach=(13.6 if elite else 11.4) if m.thorn else (clampf(dist+0.42,1.0,6.0) if elite else 6.0)
		m.tell=(0.88 if enraged else 1.02) if elite else (0.94 if starter else 0.78)
		if starter and preload("res://first_path.gd").active(g): m.tell=1.55
		m.warn=m.tell
		m.volley=m.get("volley",0)+1
		m.fan=m.thorn and (m.get("breed","")=="moth" or elite or (not starter and m.volley%2==0))
		if g.near(m.pos,8): g.sound.emit("alert")
	elif not m.thorn and dist>1.5:
		var dir=m.look if g.clear(m.pos,a.pos) else g.map.step_to(m.pos,a.pos)
		g.move(m,dir,dt*(2.8 if elite else 1.85))
