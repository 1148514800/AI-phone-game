extends RefCounted
# Attack timers and openings live on the same monster as the hit points. Missing
# fields in an older journey represent an inactive ability.
const ROAR=1.4
const SPREAD=3.0
const RIM=4.65
const SAFE=1.7
const ECHO=1.18
const COUNTER=2.0
const STOMP=0.92
const ROOT=1.32

# Carry forward old health as a fraction. Only the three shipped boss
# families are migrated, never ordinary monsters, training dummies or loot.
func prepare(m):
	if not m.get("elite",false) or m.hp<=0 or m.get("duel22",false): return
	var cap=0
	if m.id=="watcher": cap=650
	elif m.id=="briar": cap=588
	elif m.id.begins_with("chief"): cap=(565 if m.thorn else 594)+mini(5,int(m.id.substr(5)))*12
	if not cap: return
	var old=maxi(1,m.get("max_hp",m.hp))
	var second=furious(m)
	m.max_hp=cap
	m.hp=clampi(roundi(float(m.hp)*cap/old),1,cap)
	if second: m.hp=mini(m.hp,cap/2)
	m.duel22=true

func nearby(g):
	var best=100.0
	var foe=null
	for m in g.s.monsters:
		if m.hp<=0 or not m.get("elite",false): continue
		var d=m.pos.distance_squared_to(g.s.p.pos)
		if d<best and (g.clear(g.s.p.pos,m.pos) or m.get("roar",0)>0 or m.get("echo",0)>0 or m.get("opening",0)>0 or m.get("root_warn",0)>0 or m.get("stomp",0)>0):
			best=d
			foe=m
	return foe

func title(m):
	if m.id=="deep_bell": return "守钟兽"
	if m.id=="briar": return "霜冠藤"
	if m.id=="watcher": return "霜羽守卫"
	return "荆棘之王" if m.thorn else "岩背兽王"

func furious(m):
	return m.hp*2<=m.get("max_hp",145)

func open(m):
	return m.get("roar",0.0)<=0 and (m.get("opening",0.0)>0 or m.frozen>0)

func expose(g,m,seconds):
	if m.get("roar",0.0)>0: return
	if not open(m): g.combat._effect(g.s,"shatter",m.pos,0.35)
	m.opening=maxf(seconds,m.get("opening",0.0))
	m.counter_span=maxf(m.opening,m.frozen)

func conductive(g,m):
	return not m.thorn and m.get("roar",0)<=0 and m.get("charged_until",0.0)<=g.s.clock

func _rage(g,m):
	m.roar=ROAR
	m.warn=0.0
	m.rush=0.0
	m.stomp=0.0
	m.root_warn=0.0
	m.echo=0.0
	m.opening=0.0
	m.stagger=0.0
	m.frozen=0.0
	m.guard=maxf(m.guard,ROAR)
	m.burn=0
	m.cd=0.37
	m.charged_until=g.s.clock+4.2
	if g.near(m.pos,10): g.sound.emit("alert")

func scale_hit(g,m,n,kind):
	# Every route has a melee answer. Broken armour and frozen targets
	# reward burst damage even when the chosen element normally glances.
	if open(m):
		n=ceili(n*(1.1 if kind=="finish" else 1.0))
	else:
		var factor=0.24 if furious(m) else 0.30
		if kind=="finish": factor=0.42 if furious(m) else 0.52
		elif kind=="fire": factor=0.44 if m.thorn else 0.15
		elif kind=="bolt": factor=0.15 if m.thorn else 0.35
		elif kind=="ember": factor=0.35 if m.thorn else 0.2
		elif kind=="ally": factor=0.55
		if m.get("roar",0.0)>0: factor=0.08
		if factor<0.3 and n>6:
			g.combat._effect(g.s,"block",m.pos,0.33,m.look)
			g.fx.append([m.pos+Vector2(0,0.46),0.40,"抵抗"])
		n=maxi(1,roundi(n*factor))
	var half=floori(m.get("max_hp",145)*0.5)
	if m.hp>half and m.hp-n<=half:
		n=m.hp-half
		_rage(g,m)
	return n

func targets(g):
	var party=[g.s.p]
	var member=g.party.member(g)
	if member!=null and member.hp>0: party.append(member)
	var t=g.s.get("saga",{}).get("team",{})
	if t.get("player",false):
		for who in t.ids:
			var a=g.guild.actor(g.s,who)
			if a.hp>0 and a.pos.distance_squared_to(g.s.p.pos)<=64: party.append(a)
	return party

# A telegraph commits to a point. Resolve the new target only when an
# attack is ready. An ally in guard stance can take a little more heat.
func pick(g,m):
	var s=g.s
	# With only the traveller there is no ranking or sight penalty to apply.
	# The actual attack still checks line of sight in combat.hostile.
	if not s.joined and s.market.team=="" and not s.saga.team.get("player",false): return s.p
	var chosen=s.p
	var best=INF
	for a in targets(g):
		if a.hp<=0: continue
		var d=a.pos.distance_to(m.pos)
		var ally=not is_same(a,s.p)
		if ally:
			if a.pos.distance_squared_to(s.p.pos)>64.0: continue
			var id=g.combat._wearer(g,a)
			if s.folk[id].get("stance","")=="screen": d-=0.9
		if d>=best: continue
		if d<10 and not g.clear(m.pos,a.pos): d+=12
		if d<best:
			chosen=a
			best=d
	return chosen

func lock_target(g,m,a):
	m.focus=g.combat._wearer(g,a)

func area(g,m,radius,inner,damage):
	for a in targets(g):
		var d=a.pos.distance_to(m.pos)
		if d>=inner and d<=radius and g.clear(m.pos,a.pos):
			var hp=a.hp
			g.combat.harm(g,a,damage)
			if hp>a.hp and radius==SPREAD:
				# The half-health roar knocks back only actors it actually damaged.
				var out=m.pos.direction_to(a.pos)
				if out.is_zero_approx(): out=-a.look
				for i in 8:
					if not g.move(a,out,0.26): break

func update(g,m,dt):
	m.opening=maxf(0.0,m.get("opening",0.0)-dt)
	if m.get("roar",0.0)>0:
		m.roar-=dt
		if m.roar<=0:
			area(g,m,SPREAD,0,18)
			g.combat._effect(g.s,"howl",m.pos,0.4)
			if g.near(m.pos,10): g.sound.emit("spell_burst")
		return true
	if m.frozen>0:
		m.echo=0.0
		m.stomp=0.0
		return true
	if m.get("echo",0.0)>0:
		m.echo-=dt
		if m.echo<=0:
			if m.thorn:
				for angle in [-1.5,-0.5,0.5,1.5]:
					g.combat.bolt_shot(g,m,angle*g.combat.FAN,true)
			else:
				area(g,m,RIM,SAFE,17)
				g.combat._effect(g.s,"rim",m.pos,0.32)
				if g.near(m.pos,10): g.sound.emit("spell_burst")
			# Stepping into the undamaged eye of the second wave earns time
			# to finish a sword chain. Remaining outside still avoids damage.
			var read_ring=not m.thorn and g.s.p.hp>0 and g.in_reach(m.pos,SAFE-.15)
			var window=COUNTER+(.7 if read_ring else 0.0)
			if m.id!="briar": expose(g,m,window)
			if read_ring: g.combat._label(g,m,"踏入阵眼")
			m.cd=window+0.42
		return true
	if m.warn<=0 and m.rush<=0 and m.get("root_warn",0.0)<=0 and m.get("stomp",0.0)<=0:
		m.focus=""
	return false

func recover(g,m):
	if furious(m):
		m.echo=ECHO
		if g.near(m.pos,9): g.sound.emit("alert")
	else:
		if m.id!="briar": expose(g,m,COUNTER)
		m.cd=COUNTER+0.42

func _dodge(g,m,a,dt):
	var dir=Vector2.ZERO
	var d=a.pos.distance_to(m.pos)
	if m.get("roar",0)>0 and d<SPREAD+0.2: dir=m.pos.direction_to(a.pos)
	elif m.get("stomp",0)>0 and d<g.combat.STOMP_RADIUS+0.15: dir=m.pos.direction_to(a.pos)
	elif m.get("root_warn",0)>0 and d<10:
		for v in g.chapter.patches(m):
			if a.pos.distance_to(v)<g.chapter.ROOT_RADIUS+0.15:
				dir=v.direction_to(a.pos)
				break
	elif m.get("echo",0)>0 and not m.thorn and d<RIM and d>SAFE-0.15:
		dir=a.pos.direction_to(m.pos)
	elif m.warn>0 and absf((a.pos-m.pos).cross(m.aim))<1.0:
		dir=m.aim.orthogonal()
		if not g.clear(a.pos,a.pos+dir*1.2): dir=-dir
	if dir==Vector2.ZERO:
		if a.pos.distance_to(m.pos)<=0.1 and (m.get("stomp",0)>0 or m.get("roar",0)>0): dir=Vector2.UP
		elif m.get("root_warn",0)>0 and a.pos.distance_to(m.patch)<0.1: dir=m.pos.direction_to(a.pos)
		else: return false
	return g.move(a,dir,dt*4.9)

func _record(g,m,id,what):
	var row=g.s.folk[id]
	if row.get("last_boss","")==m.id: return
	row.last_boss=m.id
	g.guild.remember(g,id,"boss",what+" · "+title(m),"player")

func support(g,id,dt):
	var s=g.s
	if s.p.hp<=0 or not id in g.guild.IDS: return false
	if not g.party.allied(g,id): return false
	var a=g.guild.actor(s,id)
	if a.hp<=0 or a.pos.distance_squared_to(s.p.pos)>36: return false
	var m=nearby(g)
	if not g.clear(a.pos,s.p.pos): return false
	var stance=s.folk[id].get("stance","")
	# Shielding is deliberately a choice against attacking. Only consume
	# a counter on a real incoming shot or an announced area attack.
	if stance=="screen" and a.pos.distance_to(s.p.pos)<3 and a.cd<=0:
		for shot in s.shots:
			if shot.pos.distance_to(s.p.pos)<2.8 and g.clear(a.pos,shot.pos) and shot.v.dot(s.p.pos-shot.pos)>0:
				g.combat._effect(s,"block",shot.pos,0.4,shot.v)
				s.shots.erase(shot)
				a.cast=0.32
				a.cd=0.95
				g.currents.road.record(g,id,"aid","screen")
				if m!=null: _record(g,m,id,"替旅人挡住飞刺")
				return true
	if m==null or not g.near(m.pos,7.0): return false
	if stance=="screen" and a.pos.distance_to(s.p.pos)<3 and a.cd<=0:
		var d=s.p.pos.distance_to(m.pos)
		var incoming=(m.get("roar",0)>0 and m.roar<0.5 and d<SPREAD) or (m.get("stomp",0)>0 and m.stomp<0.5 and d<=g.combat.STOMP_RADIUS)
		if m.get("echo",0)>0 and m.echo<0.5 and not m.thorn and d>=SAFE and d<=RIM:
			incoming=true
		if m.id=="briar" and m.root_warn>0 and m.root_warn<0.5:
			incoming=g.chapter.patches(m).any(func(point):return s.p.pos.distance_to(point)<=g.chapter.ROOT_RADIUS)
		if incoming or (m.rush>0 and d<5 and absf((s.p.pos-m.pos).cross(m.aim))<1.0 and m.aim.dot(s.p.pos-m.pos)>=0):
			s.p.protected_until=s.clock+0.65
			a.cast=0.4
			a.cd=1.5
			g.combat._effect(s,"block",s.p.pos,0.62,s.p.pos.direction_to(m.pos))
			_record(g,m,id,"在冲击前架起护盾")
			return true
	if _dodge(g,m,a,dt): return true
	if m.get("roar",0)>0: return true
	if stance=="screen" and a.pos.distance_to(s.p.pos)>2.3:
		g.move(a,g.map.step_to(a.pos,s.p.pos),dt*4.8)
		return true
	if stance!="screen" and (open(m) or s.clock<a.get("fracture",0.0)) and g.guild.apprentice.cast(g,id,m): return true
	var range_=4.7 if id in ["mi","wu"] or stance=="screen" else 2.0
	if not g.clear(a.pos,m.pos) or a.pos.distance_to(m.pos)>range_:
		if g.near(m.pos,5.2) and stance!="screen":
			return g.move(a,g.map.step_to(a.pos,m.pos),4.1*dt)
		return false
	if a.cd>0: return true
	a.look=a.pos.direction_to(m.pos)
	if range_>2:
		a.cast=0.3
		g.combat._effect(s,"gust",m.pos,0.30,a.look)
		g.fx.append([m.pos,0.31,"ice" if id=="mi" else "arrow",a.pos])
	else: a.swing=0.24
	a.cd=1.0 if stance!="screen" else 1.4
	var breaking=not open(m) and s.clock>=a.get("fracture",0.0) and stance!="screen"
	if m.id=="briar" and stance!="break" and m.root_warn<=0: breaking=false
	if breaking:
		a.fracture=s.clock+(4.5 if stance=="break" else 6.0)
		expose(g,m,1.85 if stance=="break" else 1.0)
		g.fx.append([m.pos+Vector2(0,0.5),0.62,g.guild.tag(id)+"破甲"])
	_record(g,m,id,"击碎护甲" if breaking else "协力迎战")
	# Expedition handles the kill and drop as a team action. The guild
	# member's solo kill ledger must never swallow a bounty reward.
	g.combat.harm(g,m,12 if stance!="screen" else 6,false,"ally",id)
	return true

func hud(ui):
	var m=nearby(ui.g)
	if m==null or ui.g.guild.watch!="": return
	var hint="躲冰刺后用火" if m.id=="briar" else "避开扇刺再打" if m.thorn else "引水接雷破甲" if conductive(ui.g,m) and "bolt" in ui.s.skills else "震地后反击"
	var accent=ui.PALE
	if m.get("roar",0)>0: hint="变招   退出红圈"
	elif m.get("echo",0)>0:
		hint="第二轮   侧身避开" if m.thorn else "外环震波   贴近它"
	elif m.get("stomp",0)>0: hint="震地   退出红圈"
	elif m.get("root_warn",0)>0: hint="冰刺   躲过再烧"
	elif m.warn>0 or m.rush>0: hint="侧移躲开扇刺" if m.thorn else "冲撞   向侧面躲"
	elif open(m):
		hint="反击   %.1f 秒"%maxf(m.frozen,m.get("opening",0.0))
		accent=ui.JADE
	if m.get("roar",0)>0 or m.get("echo",0)>0 or m.get("stomp",0)>0 or m.get("root_warn",0)>0 or m.warn>0 or m.rush>0:
		accent=Color("ffae8a")
	var start=Vector2(ui.center.x-234,106)
	ui.box(Rect2(start,Vector2(468,62)),ui.PANEL,15,Color("f8c56e88"))
	var label=title(m)+(" · 二阶" if furious(m) else " · 一阶")
	if (m.warn>0 or m.get("root_warn",0)>0 or m.rush>0 or (m.thorn and m.get("echo",0)>0)) and m.get("focus","")!="":
		hint=("你" if m.focus=="player" else ui.g.guild.tag(m.focus))+" · "+hint
	ui.text(start+Vector2(18,21),label,20,ui.GOLD)
	ui.text(start+Vector2(317,21),hint,20,accent,true,false,258)
	ui.box(Rect2(start+Vector2(18,40),Vector2(432,10)),Color("091824"),4)
	ui.box(Rect2(start+Vector2(18,40),Vector2(432.0*m.hp/m.get("max_hp",145),10)),ui.JADE if open(m) else ui.RUST,4)
	ui.draw_line(start+Vector2(234,39),start+Vector2(234,51),ui.PAPER,2)
