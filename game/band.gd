extends RefCounted
# Event parties use the existing actor bodies, fields, attacks and food.
# Nobody receives loot from marching or arriving. Tales settles the event.
const DESK=Vector2(35,118)
const WELL=Vector2(46,120)
const LOCAL_SQ=26.0*26
var elapsed=0.0
var down_at={}
var rescue_at=-1.0
var last_id=-1

static func valid(t):
	if not t is Dictionary: return false
	if t.is_empty(): return true
	if not t.get("present",false) is bool or not t.get("hits") is Dictionary: return false
	if t.has("started32") and (typeof(t.started32) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(t.started32) or t.started32<0): return false
	for who in t.hits:
		if who not in preload("res://registry.gd").IDS+["player"] or not t.hits[who] is int or t.hits[who]<0: return false
	return true

func hit(g,m,who):
	var story=g.s.saga
	var t=story.team
	if not t or m.id not in story.event.foes: return
	if who not in t.ids and not (who=="player" and t.player): return
	t.hits[who]=t.hits.get(who,0)+1
	if who=="player": t.present=true

func _close(g,a,loc,d):
	return a.pos.distance_squared_to(loc)<=d*d and g.clear(a.pos,loc)

func _go(g,a,loc,pace,dt):
	# The combined off-screen update must remain visible from the previous
	# tile even on a bend. Each path sample still goes through world physics.
	var origin=a.pos
	var left=minf(1.0,pace*dt)
	while left>0.001:
		var step=minf(0.28,left)
		var prev=a.pos
		if not g.move(a,g.map.step_to(a.pos,loc),step): break
		if prev!=origin and not g.clear(origin,a.pos):
			a.pos=prev
			break
		if a.pos.distance_squared_to(loc)<0.4: break
		left-=step

func _prepare(g,id,a,dt):
	var f=g.s.folk[id]
	# Reuse the single-traveller recipe. Both stops and the water in the
	# backpack survive interruption, and cooking removes the actual water.
	if f.rations<1 and "water" not in f.bag:
		if _close(g,a,WELL,1.0):
			f.bag.append("water")
			a.cast=0.3
			g.save_next=true
		else: _go(g,a,WELL,3.5,dt)
		return false
	if not _close(g,a,DESK,2.1):
		_go(g,a,DESK,3.5,dt)
		return false
	if f.rations<1:
		f.bag.erase("water")
		var n=4 if id=="tao" else 2
		f.rations+=n
		g.guild.remember(g,id,"cook","出发前用井水备了%d份行粮"%n)
		a.cast=0.3
		g.save_next=true
	return true

func _medic(g,t,patient,horizon):
	var best=""
	var dist=horizon*horizon
	for id in t.ids:
		var a=g.guild.actor(g.s,id)
		if a.hp<=0 or g.s.folk[id].rations<1: continue
		var d=a.pos.distance_squared_to(patient.pos)
		if d<dist and g.clear(a.pos,patient.pos):
			dist=d
			best=id
	return best

func _help(g,who,patient,peer,dt):
	var a=g.guild.actor(g.s,who)
	if not _close(g,a,patient.pos,1.35):
		_go(g,a,patient.pos,4.8,dt)
		return
	g.s.folk[who].rations-=1
	a.cast=0.3
	patient.hp=45 if peer=="player" else 50
	patient.hurt=3.0
	var name_=g.guild.tag(peer)
	var medic=g.guild.tag(who)
	g.guild.remember(g,who,"rescue","用自己的行粮救起"+name_,peer,1)
	if peer!="player": g.guild.remember(g,peer,"aid",medic+"用行粮救了我",who,2)
	g.tales.log_event(g,medic+"消耗一份行粮，救起"+name_,"现场",who)
	if peer=="player":
		g.record("rescue",medic+"救起了我",who=="xia")
		g.notice.emit(medic+"用自己的行粮救起了你","heal")
	g.save_next=true

# Invoked from the same post-damage point as the pact rescue. Only the
# nearest available ally approaches, only a completed rescue spends food.
func rescue(g,dt):
	var s=g.s
	var t=s.saga.team
	if s.p.hp>0 or not t.get("player",false):
		rescue_at=-1.0
		return false
	if rescue_at<0: rescue_at=s.clock
	var who=_medic(g,t,s.p,6.0)
	if who=="" or s.clock-rescue_at>3.0:
		rescue_at=-1.0
		# Ordinary retreat handles inventory, save and departure from the band.
		g.retreat(true)
	else:
		s.p.walk=false
		_help(g,who,s.p,"player",dt)
		if s.p.hp>0: rescue_at=-1.0
	return true

func _start(g,t,phase,label):
	t.phase=phase
	t.started32=g.s.clock
	g.tales.log_event(g,label,"现场",t.lead)
	g.save_next=true

func _march(g,t,id,a,goal,dt,cleared):
	var clock=g.s.clock
	var f=g.s.folk[id]
	if g.party.can_eat(g,a) and f.rations>0 and (a.hp<=44 or (a.get("focus31",100)<20 and f.rations>1)):
		f.rations-=1
		a.hp=mini(g.party.max_hp(id),a.hp+36)
		g.party.meal(g,a)
		g.guild.remember(g,id,"heal","途中吃掉一份行粮，补充体力")
		g.save_next=true
	if t.player and g.combat.boss.support(g,id,dt): return
	if g.party._evade(g,a,dt): return
	if g.guild.battle(g,id,dt): return
	var leader=g.s.p if t.lead=="player" else g.guild.actor(g.s,t.lead)
	if t.lead=="player" and t.phase=="out" and not cleared and leader.pos.distance_to(goal)>5.0:
		if not _close(g,a,leader.pos,1.6+0.35*t.ids.find(id)):
			_go(g,a,leader.pos,5.7,dt)
		return
	# Keep track of the column instead of sending the quickest member ahead
	# alone. Followers fan out at the objective and prioritise visible enemies.
	var pace=g.guild.speed(g.s,id)
	if is_same(a,leader):
		for peer in t.ids:
			if a.pos.distance_squared_to(g.guild.actor(g.s,peer).pos)>36.0: return
	elif t.lead!="player" and leader.pos.distance_squared_to(goal)>64:
		# At a bend the shortest path may temporarily point away from the
		# objective. Follow the leader's actual tile, not distance to goal.
		var spacing=0.9+0.8*t.ids.find(id)
		if not _close(g,a,leader.pos,spacing):
			if a.pos.distance_squared_to(leader.pos)>10: pace=maxf(pace,4.25)
			_go(g,a,leader.pos,pace,dt)
		return
	if not _close(g,a,goal,1.5): _go(g,a,goal,pace,dt)
	elif t.phase=="out" and clock>=a.get("spell_ready31",0.0): a.look=a.pos.direction_to(goal)

func _target(g,t,e):
	if t.phase=="return": return DESK
	for key in e.foes:
		var foe=g.by_id(key)
		if foe!=null and foe.hp>0: return foe.pos
	return e.at

func _remote(g,t):
	for id in t.ids:
		var a=g.guild.actor(g.s,id)
		if a.pos.distance_squared_to(g.s.p.pos)<LOCAL_SQ or g.guild.watch==id: return false
	return true

func tick(g,dt):
	var s=g.s
	var t=s.saga.team
	if not t:
		elapsed=0.0
		down_at.clear()
		rescue_at=-1.0
		return
	var e=s.saga.event
	if last_id!=e.serial:
		last_id=e.serial
		elapsed=0.0
		down_at.clear()
		rescue_at=-1.0
	if t.player and s.p.hp<=0: return
	elapsed+=dt
	if elapsed<0.16 and _remote(g,t): return
	dt=elapsed
	elapsed=0.0
	var age=s.clock-t.get("started32",t.since)
	if age>(90 if t.phase=="prep" else 180 if t.lead=="player" and t.phase=="out" else 130):
		g.tales.finish(g,false)
		return
	if not t.ids: return
	var helpers={}
	var ready=true
	for id in t.ids:
		var a=g.guild.actor(s,id)
		if a.hp>0:
			down_at.erase(id)
			continue
		ready=false
		if not down_at.has(id): down_at[id]=s.clock
		if s.clock-down_at[id]>10.0:
			g.tales.finish(g,false)
			return
		var medic=_medic(g,t,a,9.0)
		if medic!="" and not helpers.has(medic): helpers[medic]=id
	var goal=_target(g,t,e)
	var cleared=t.phase=="out" and goal==e.at and g.tales.all_fallen(g)
	for id in t.ids:
		var a=g.guild.actor(s,id)
		if a.hp<=0: continue
		if id in helpers:
			var peer=helpers[id]
			_help(g,id,g.guild.actor(s,peer),peer,dt)
			continue
		if t.phase=="prep":
			if not _prepare(g,id,a,dt): ready=false
		else:
			_march(g,t,id,a,goal,dt,cleared)
			if not _close(g,a,goal,3.5): ready=false
	if not ready: return
	if t.phase=="prep":
		if (t.lead=="player" and t.get("requested",false) and g.society.prepared(g)) or (t.lead!="player" and age>=12.0):
			_start(g,t,"out","行粮备齐，出发前往"+e.title)
	elif cleared:
		for who in t.ids:
			g.guild.remember(g,who,"band_site","和队友一同抵达"+e.title+"现场")
		_start(g,t,"return","现场已安全，队伍返回折枝驿")
	elif t.phase=="return":
		g.tales.finish(g,true)
