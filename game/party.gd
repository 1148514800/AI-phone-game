extends RefCounted
# The story pact and guild routes have different lifetimes, but only one
# companion can occupy the party slot. Never infer membership from proximity.
var rescue_start=-1.0

func id(g):
	return "xia" if g.s.joined else g.s.market.team

func member(g):
	var who=id(g)
	return null if who=="" else g.guild.actor(g.s,who)

func together(g,distance=5.0):
	var a=member(g)
	return a!=null and a.hp>0 and g.in_reach(a.pos,distance)

func max_hp(who):
	return 82 if who=="xia" else (108 if who=="shi" else 90)

func rest(g,camp=false):
	if not together(g): return
	var a=member(g)
	a.hp=maxi(a.hp,55) if camp else max_hp(id(g))

func down(g,a):
	if not is_same(a,member(g)): return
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
	if who!=id(g) or who=="" or s.p.hp<=0: return false
	var a=member(g)
	if a.hp>0 or not g.in_reach(a.pos,2.4): return false
	if s.food<1: return g.tell("没有干粮，打开手记可以全队撤回","")
	var prev=s.duplicate(true)
	s.food-=1
	a.hp=50
	a.hurt=3.0
	if s.joined: s.mode="follow"
	s.folk[who].agenda+=1
	s.plan+=1
	g.guild.remember(g,who,"aid","旅人用一份干粮救起了我","player")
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
	g.guild.remember(g,who,"rescue","用一份干粮救起旅人","player")
	g.record("rescue",g.guild.tag(who)+"赶来救起我",who=="xia")
	g.notice.emit(g.guild.tag(who)+"用一份干粮救起了你","heal")
	g.save_next=true

func _heal(g,who,a):
	var s=g.s
	var f=s.folk[who]
	if a.hp<=(62 if f.stance=="cautious" else 44) and f.rations>0:
		f.rations-=1
		g.guild.remember(g,who,"heal","用掉自己的行粮疗伤")
	elif a.hp<=26 and s.food>=2 and together(g) and s.clock>=s.get("ally_meal",0.0):
		s.food-=1
		s.ally_meal=s.clock+28
		g.record("ally_meal",g.guild.tag(who)+"用了干粮疗伤，留下一份应急",who=="xia",a.pos)
		g.notice.emit(g.guild.tag(who)+"疗伤 · 干粮 −1","heal")
	else: return
	a.hp=mini(max_hp(who),a.hp+36)
	g.save_next=true

func _evade(g,a,dt):
	var s=g.s
	if a.hurt<=0 and a.get("evade_cd",0.0)<s.clock:
		for m in s.monsters:
			if m.hp<=0 or m.warn<=0 or m.warn>0.28: continue
			var offset=a.pos-m.pos
			if offset.length()<6 and absf(offset.cross(m.aim))<1.05 and offset.dot(m.aim)>=0:
				a.evade_cd=s.clock+1.55
				a.evade_end=s.clock+0.24
				a.evade=m.aim.orthogonal()
				if not g.map.open(a.pos+1.7*a.evade): a.evade*=-1
				break
	if a.get("evade_end",0.0)<=s.clock: return false
	g.move(a,a.evade,8*dt)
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
