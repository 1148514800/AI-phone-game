extends RefCounted
# A story pact / guild escort has one dedicated slot. An event band may have
# several allies without taking that slot or changing the expedition pact.
var rescue_start=-1.0

func id(g):
	return "xia" if g.s.joined else g.s.market.team

func allied(g,who):
	if who=="": return false
	if id(g)==who: return true
	var t=g.s.get("saga",{}).get("team",{})
	return t.get("player",false) and who in t.ids

func member(g):
	var who=id(g)
	return null if who=="" else g.guild.actor(g.s,who)

func together(g,distance=5.0):
	var a=member(g)
	return a!=null and a.hp>0 and g.in_reach(a.pos,distance)

func max_hp(who):
	return 82 if who=="xia" else (108 if who=="shi" else 90)

func rest(g,camp=false):
	for who in g.guild.IDS:
		if not allied(g,who): continue
		var a=g.guild.actor(g.s,who)
		if a.hp<=0 or not g.in_reach(a.pos,5.0): continue
		a.hp=maxi(a.hp,55) if camp else max_hp(who)
		a.focus31=100.0
		a.recover32=0.0
		if not camp: a.meal32=0.0

func down(g,a):
	if not is_same(a,member(g)):
		var who=g.combat._wearer(g,a)
		if who!="" and allied(g,who):
			a.walk=false
			g.notice.emit(g.guild.tag(who)+"倒地 · 靠近用干粮救援","alert")
			g.save_next=true
		return
	var s=g.s
	var who=id(g)
	a.walk=false
	s.folk[who].agenda+=1
	s.plan+=1
	if s.joined:
		s.mode="down"
		s.readings.clear()
		s.task_id=""
		if s.lever=="x": s.lever=""
	g.notice.emit(g.guild.tag(who)+"倒地！靠近救援，或在手记中撤回。","alert")
	g.save_next=true

func aid(g,who):
	var s=g.s
	if not allied(g,who) or s.p.hp<=0: return false
	var a=g.guild.actor(s,who)
	if a.hp>0 or not g.in_reach(a.pos,2.4): return false
	if s.food<1: return g.tell("没有干粮，打开手记可以全队撤回","")
	var prev=s.duplicate(true)
	s.food-=1
	if g.tales.member(g,who) and g.s.saga.team.phase=="out": g.s.saga.team.present=true
	a.hp=50
	a.hurt=3.0
	if s.joined: s.mode="follow"
	s.folk[who].agenda+=1
	s.plan+=1
	g.guild.remember(g,who,"aid","旅人用一份干粮救起了我","player")
	g.currents.road.record(g,"player","aid","rescue")
	g.record("aid","我用干粮救起"+g.guild.tag(who),who=="xia")
	return g.commit(prev,"","救起"+g.guild.tag(who)+" · 干粮 -1")

# Called once after all damage, including projectiles. An interrupted rescue
# costs nothing. Work on a guild route pauses without losing its destination.
func rescue(g,dt):
	var s=g.s
	if s.food<1 or not together(g,6) or (rescue_start>=0 and s.clock-rescue_start>3):
		g.retreat(true)
		return
	var who=id(g)
	var a=member(g)
	if rescue_start<0:
		rescue_start=s.clock
		s.folk[who].agenda+=1
		s.plan+=1
		s.lever=""
		s.p.walk=false
		if s.joined:
			s.readings.clear()
			s.task_id=""
			s.mode="rescue"
	if not g.near(a.pos,1.1):
		g.move(a,g.map.step_to(a.pos,s.p.pos),dt*4.5)
		return
	rescue_start=-1.0
	s.food-=1
	s.p.hp=45
	s.p.hurt=3.0
	if s.joined: s.mode="follow"
	s.plan+=1
	s.folk[who].agenda+=1
	g.currents.road.record(g,who,"aid","rescue")
	g.guild.remember(g,who,"rescue","用一份干粮救起旅人","player")
	g.record("rescue",g.guild.tag(who)+"赶来救起我",who=="xia")
	g.notice.emit(g.guild.tag(who)+"用一份干粮救起了你","heal")
	g.save_next=true

# NPCs use the traveller's 100 point pool, spell cost, post-action delay
# and rates. Stagger the danger probe instead of testing visibility per frame.
var threats={}

func recover(g,who,a,dt):
	if a.hp<=0 or a.get("focus31",100.0)>=100 or a.get("recover32",0.0)>g.s.clock: return
	if not threats.has(who) or threats[who].until<=g.s.clock:
		threats[who]={"until":g.s.clock+0.22,"danger":g.enemy(a.pos,8.5)!=null}
	var rate=2.4 if threats[who].danger else (5.0 if a.walk else 7.0)
	a.focus31=minf(100.0,a.focus31+dt*rate)

func meal(g,a):
	a.focus31=minf(100.0,a.get("focus31",100.0)+42.0)
	a.meal32=g.s.clock+5.0

func can_eat(g,a):
	return g.s.clock>=a.get("meal32",0.0)

func _heal(g,who,a):
	var s=g.s
	var f=s.folk[who]
	if not can_eat(g,a): return
	if a.hp<=(62 if f.stance=="cautious" else 44) and f.rations>0:
		f.rations-=1
		g.guild.remember(g,who,"heal","用掉自己的行粮疗伤")
	elif a.hp<=26 and s.food>=2 and together(g) and s.clock>=s.get("ally_meal",0.0):
		s.food-=1
		s.ally_meal=s.clock+28
		g.record("ally_meal",g.guild.tag(who)+"用了干粮疗伤，留下一份应急",who=="xia",a.pos)
		g.notice.emit(g.guild.tag(who)+"疗伤 · 干粮 −1","heal")
	else: return
	meal(g,a)
	a.hp=mini(max_hp(who),a.hp+36)
	g.save_next=true

func dodge(g,a,dir):
	if dir.is_zero_approx() or g.s.clock<a.get("evade_cd",0.0) or a.get("focus31",100.0)<16 or a.hp<=0: return false
	if not g.map.open(a.pos+dir*1.7): dir*=-1
	if not g.map.open(a.pos+dir*1.7): return false
	a.evade_cd=g.s.clock+1.2
	a.evade_end=g.s.clock+0.26
	a.recover32=maxf(g.s.clock+0.90,a.get("recover32",0.0))
	a.evade=dir
	a.focus31=a.get("focus31",100.0)-16.0
	return true

func _evade(g,a,dt):
	var s=g.s
	if a.hurt<=0 and a.get("evade_cd",0.0)<s.clock:
		for m in s.monsters:
			if m.hp<=0 or m.warn<=0 or m.warn>0.28: continue
			var offset=a.pos-m.pos
			if offset.length()<6 and absf(offset.cross(m.aim))<1.05 and offset.dot(m.aim)>=0:
				if dodge(g,a,m.aim.orthogonal()):
					g.currents.road.record(g,g.combat._wearer(g,a),"guard","evade")
				break
	if a.get("evade_end",0.0)<=s.clock: return false
	# A distant party may be updating several physics frames together.
	# Keep the complete visible segment within one unobstructed tile.
	var origin=a.pos
	var left=minf(1.0,11.0*minf(dt,a.evade_end-s.clock))
	while left>0.001:
		var step=minf(0.25,left)
		var prev=a.pos
		if not g.move(a,a.evade,step): break
		if not g.clear(origin,a.pos):
			a.pos=prev
			break
		left-=step
	a.cast=0.09
	return true

func guard(g,who,dt):
	var s=g.s
	var f=s.folk[who]
	var a=g.guild.actor(s,who)
	if s.p.hp<=0 or a.hp<=0: return true
	_heal(g,who,a)
	if s.joined:
		if s.mode!="follow": return false
		g.scout.think(g)
		if s.mode!="follow": return false
	if g.combat.boss.support(g,who,dt) or _evade(g,a,dt): return true
	var follow=s.joined or f.jobs.is_empty()
	if (not follow or together(g,3.3)) and g.guild.battle(g,who,dt): return true
	if not follow: return false
	if f.stance=="wait" and f.until>s.clock: return true
	if a.pos.distance_to(s.p.pos)>1.4 or not g.clear(a.pos,s.p.pos):
		var pace=4.5 if together(g,3) else 5.75
		if g.study.equipped(g,who,"trail"): pace*=1.12
		g.move(a,g.map.step_to(a.pos,s.p.pos),dt*pace)
	return true
