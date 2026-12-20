extends RefCounted
# Positions and speeds are in map cells. All live attacks belong to the world
# snapshot; no timers or delayed callbacks may damage a later journey.

var boss=preload("res://boss.gd").new()
const COST = {"fire":26, "bolt":32, "gale":20}
const COOL = {"fire":1.05, "bolt":1.45, "gale":0.80}
const REACH = {"fire":8.0, "bolt":7.5, "gale":8.6}
const FIRE_RADIUS = 2.4
const STOMP_RADIUS = 2.5
const FAN = 0.285

func _effect(s, kind, pos, span, ray=Vector2.ZERO):
	if s.effects.size() >= 32:
		s.effects.pop_front()
	s.effects.append({"kind":kind, "pos":pos, "span":span, "ttl":span, "ray":ray})

func _target(g, at, reach, skip=[], favor_wet=false):
	var pick=null
	var best=INF
	for m in g.s.monsters:
		if m.hp<=0 or m.id in skip: continue
		var d=at.distance_to(m.pos)
		if d>reach: continue
		# Prefer a charging enemy within reach; lightning seeks wet conductors.
		var score=d-(1.0 if m.warn>0 else 0.0)-(2.0 if favor_wet and m.wet>0 else 0.0)
		if score<best and g.clear(at,m.pos):
			pick=m
			best=score
	return pick

func cost(g,id):
	return COST[id]-(5 if g.s.get("reach",{}).get("worn","")=="lens" else 0)

func cast(g,id):
	var s=g.s
	var a=s.p
	if not COST.has(id) or id not in s.skills or a.hp<=0: return false
	if s.spell_cd>0 or a.cast>0 or s.roll>0: return false
	if s.energy<cost(g,id):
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
		g.notice.emit("靠近看得见的敌人，再施法。","")
		return false
	var dir=a.pos.direction_to(aim)
	if dir.is_zero_approx(): dir=Vector2.UP
	a.look=dir
	a.cast=0.31
	s.energy-=cost(g,id)
	s.recover_delay=1.35
	s.spell_cd=COOL[id]
	s.spell_total=COOL[id]
	g.sound.emit("spell_"+id)
	if id=="bolt":
		_lightning(g,target)
	else:
		s.missiles.append({"kind":id, "pos":a.pos, "dir":dir, "target":target.id if target!=null else "", "passed":[],
			"age":0.0, "range":REACH[id]+0.5, "power":s.power})
		_effect(s,"spark" if id=="fire" else "gust",a.pos,0.24,dir)
	return true

func _lightning(g,target):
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
		if wet: target.wet=0.0
		harm(g,target,43+4*s.power-6*(hit.size()-1)+(22 if wet else 0),true,"bolt")
		start=end
		if hit.size()>=jumps: break
		target=_target(g,end,6.2 if wet else 4.5,hit,true)

func _burst(g,orb):
	var s=g.s
	var center=orb.pos
	_effect(s,"burst",center,0.52)
	g.sound.emit("spell_burst")
	var echo=s.get("reach",{}).get("book",false)
	for m in s.monsters:
		if m.hp<=0 or m.pos.distance_to(center)>FIRE_RADIUS or not g.clear(center,m.pos): continue
		var close=m.pos.distance_to(center)<=1.2
		m.burn=3
		m.ember=0.53
		m.wet=0.0
		if echo and close:
			s.energy=minf(100.0,s.energy+8.0)
			echo=false
		harm(g,m,(48 if close else 27)+5*orb.power,true,"fire")

func _gust(g,blade):
	var s=g.s
	for i in range(s.shots.size()-1,-1,-1):
		var shot=s.shots[i]
		if blade.pos.distance_to(shot.pos)<1.38 and g.clear(blade.pos,shot.pos):
			_effect(s,"gust",shot.pos,0.2,blade.dir)
			s.shots.remove_at(i)
	for m in s.monsters:
		if m.hp<=0 or m.id in blade.passed: continue
		var delta=m.pos-blade.pos
		if absf(blade.dir.dot(delta))>0.65 or absf(blade.dir.cross(delta))>1.25: continue
		if not g.clear(blade.pos,m.pos): continue
		blade.passed.append(m.id)
		var frozen=m.frozen>0
		if frozen:
			m.frozen=0.0
			_effect(s,"shatter",m.pos,0.40)
			if m.get("elite",false): boss.expose(g,m,1.65)
		if not m.get("elite",false) or boss.open(m): _interrupt(m,0.24)
		if not m.thorn and not m.get("elite",false):
			# Sweep in small increments; a shove must never bypass a barrier.
			for j in 5:
				if not g.move(m,blade.dir,0.27): break
		harm(g,m,31+4*blade.power+(36 if frozen else 0),true,"gale")

func _advance(g,orb,dt):
	orb.age+=dt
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
		orb.range-=step
		var next=orb.pos+step*orb.dir
		if not g.clear(orb.pos,next):
			if fire: _burst(g,orb)
			return true
		orb.pos=next
		if fire:
			for m in g.s.monsters:
				if m.hp>0 and orb.pos.distance_squared_to(m.pos)<0.64 and g.clear(orb.pos,m.pos):
					_burst(g,orb)
					return true
		else:
			_gust(g,orb)
	if orb.range>0.001: return false
	if fire: _burst(g,orb)
	return true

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

func slash(g,a,is_player):
	var s=g.s
	if a.cd>0 or a.hp<=0: return
	if is_player and (s.roll>0 or a.cast>0 or s.lever=="p"): return
	var combo=0
	if is_player and s.clock<a.get("next_cut",0.0):
		combo=(a.get("combo",0)+1)%3
	var finisher=combo==2
	var gauntlet=finisher and s.get("reach",{}).get("worn","")=="blade"
	a.cd=(0.66 if finisher else 0.40) if is_player else 0.82
	a.swing=0.24
	var reach=2.36 if finisher else 2.05
	var hit=_target(g,a.pos,reach)
	if hit!=null:
		var v=a.pos.direction_to(hit.pos)
		if not v.is_zero_approx(): a.look=v
		if gauntlet: s.energy=minf(100.0,s.energy+6.0)
		a.next_cut=s.clock+1.02
		a.combo=combo
	if finisher: _effect(s,"sweep",a.pos,0.31,a.look)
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

func harm(g,a,n,is_player=true,kind="melee"):
	var s=g.s
	if a.hp<=0 or n<=0: return
	if not a.has("id"):
		if a.hurt>0 or (is_same(a,s.p) and (s.roll>0 or a.get("protected_until",0)>s.clock)): return
		if is_same(a,s.p) and s.get("reach",{}).get("worn","")=="guard": n=maxi(1,n-4)
		a.hurt=0.78
		if g.near(a.pos,12): g.sound.emit("hit")
	else:
		if a.get("elite",false):
			n=boss.scale_hit(g,a,n,kind)
		a.hurt=0.16
		if n>6: _effect(s,"strike",a.pos,0.22,a.look)
	a.hp=maxi(0,a.hp-n)
	g.fx.append([a.pos,0.45,"-"+str(n)])
	if a.hp!=0: return
	if a.has("id"):
		_effect(s,"fall",a.pos,0.41)
		g.on_kill(a,is_player)
	elif not is_same(a,s.p):
		g.party.down(g,a)

func _stomp(g,m):
	_effect(g.s,"quake",m.pos,0.4)
	if g.near(m.pos,10): g.sound.emit("spell_burst")
	boss.area(g,m,STOMP_RADIUS,0,18)
	boss.recover(g,m)

func bolt_shot(g,m,angle,elite):
	g.s.shots.append({"pos":m.pos,"v":m.aim.rotated(angle)*(8.0 if elite else 6.7),
		"life":1.70,"elite":elite,"damage":13 if elite else (9 if m.get("starter",false) else 13)})

func _launch(g,m,elite):
	var fan=m.get("fan",false)
	for angle in ([-FAN,0.0,FAN] if fan else [0.0]):
		bolt_shot(g,m,angle,elite)
	if elite: boss.recover(g,m)

func hostile(g,m,dt):
	m.walk=false
	if m.hp<=0: return
	for key in ["wet","guard","frozen"]: m[key]=maxf(0,m[key]-dt)
	if m.get("burn",0)>0:
		if m.frozen>0 or m.wet>0:
			m.burn=0
		else:
			m.ember-=dt
			if m.ember<=0:
				m.burn-=1
				m.ember=0.53
				harm(g,m,5,true,"ember")
				if m.hp<=0: return
	if m.get("elite",false) and boss.update(g,m,dt): return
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
	var a=boss.pick(g,m)
	if not elite and not starter and m.id!="briar":
		for person in g.guild.contacts(g):
			if person.hp<=0 or person.pos.y>106: continue
			if m.pos.distance_squared_to(person.pos)<minf(40.0,m.pos.distance_squared_to(a.pos)): a=person
	var dist=m.pos.distance_to(a.pos)
	if m.rush>0:
		m.rush-=dt
		if not g.move(m,m.aim,(12.0 if elite else 10.0)*dt): m.rush=0.0
		for who in boss.targets(g) if elite else g.guild.contacts(g):
			if m.pos.distance_to(who.pos)<0.95 and g.clear(m.pos,who.pos):
				harm(g,who,18 if elite else (11 if starter else 19))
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
		m.warn=m.tell
		m.volley=m.get("volley",0)+1
		m.fan=m.thorn and (m.get("breed","")=="moth" or elite or (not starter and m.volley%2==0))
		if g.near(m.pos,8): g.sound.emit("alert")
	elif not m.thorn and dist>1.5:
		var dir=m.look if g.clear(m.pos,a.pos) else g.map.step_to(m.pos,a.pos)
		g.move(m,dir,dt*(2.8 if elite else 1.85))
