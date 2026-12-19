extends "res://travel.gd"
const Valley=preload("res://valley.gd")
var map=Valley.new()
var checkpoint=0.0
var fx=[]
signal panel(id)
signal sound(id)
signal decision(prompt)

func _init(path="user://journey"):
	super(path)
	map.refresh(s)
	if s.monsters.is_empty():
		for spec in Valley.ENEMIES:
			var mob=body(Vector2(spec[0],spec[1]),52 if spec[2] else 70)
			mob.merge({"thorn":bool(spec[2]),"home":mob.pos,"wet":0.0,"frozen":0.0,"guard":0.0,
			"warn":0.0,"rush":0.0,"aim":Vector2.DOWN,"id":"ore%d"%s.monsters.size()})
			s.monsters.append(mob)

func target():
	if s.paid: return ["远征已归档",DESK]
	if s.sample: return ["回折枝驿交接",DESK]
	if s.p.pos.y>106 and not s.joined and s.expedition==0 and not s.get("solo"):
		return ["与夏芒商量出发",s.x.pos]
	if not (s.done.has("pipe") or s.done.has("note")):
		if s.p.pos.y<75: return ["查阅旧维护簿",Valley.POINTS.note[0]]
		return ["查看回水铜管",Valley.POINTS.pipe[0]]
	if s.get("vent_time",0.0)<=0 and near(Valley.POINTS.vent[0],6) and not pressure_safe():
		return ["引水霜结或清场",Valley.POINTS.vent[0]]
	return ["到北面水尺取霜晶",Valley.POINTS.frost[0]]

func near(pos,d):
	return s.p.pos.distance_to(pos)<=d

func local_answer(message):
	if "跟" in message: order("follow")
	elif "守" in message: order("hold")
	elif ("开" in message or "机关" in message) and "assist" in allowed(): order("assist")
	elif "撤" in message: order("retreat")
	else:
		if s.conflict!="": return "上次署名的事，我还在意。下次请把我的名字也写上。"
		if s.x.hp<30: return "我快撑不住了，回驿再整备吧。"
		if s.done.has("valve") and s.events.any(func(e):return e.id=="valve" and e.xia):
			return "我记得绞盘已经转过，东侧的桥可以走。"
		return "我想先看铜管磨痕，再去雪线查水尺。"
	return "就这么办。"

func can_assist():
	return not s.done.has("valve") and near(Valley.POINTS.valve[0],8.5) and together(8)

func allowed():
	var actions=["decline"]
	if s.joined and s.x.hp>0:
		actions.append_array(["hold","follow","retreat"])
		if can_assist(): actions.append("assist")
		if s.p.hp<=0 and s.food>0 and together(5): actions.append("rescue")
	return actions

func order(action):
	if action=="decline" or not action in allowed(): return
	s.plan+=1
	s.mode=action
	if s.lever!="p" or action=="assist":
		s.channel=0.0
		s.lever=""
	notice.emit({"assist":"夏芒正赶往绞盘，掩护她！","hold":"夏芒就地守卫","follow":"夏芒前来会合","retreat":"夏芒先行返驿，可在手记中全队撤回","rescue":"夏芒正赶来救援"}[action],"click")

func leave():
	if s.sample and not s.paid: return
	if not at_desk() or not together(4): return
	var prev=s.duplicate(true)
	s.joined=false
	s.mode="home"
	s.plan+=1
	s.expedition+=1
	commit(prev,"leave%d"%s.expedition,"夏芒留在折枝驿",true)

func nearby():
	var list=[]
	for k in Valley.POINTS:
		if near(Valley.POINTS[k][0],2.4): list.append([k,Valley.POINTS[k][1],Valley.POINTS[k][0]])
	if (not s.joined or s.x.hp<=0) and near(s.x.pos,2.4):
		list.append(["xia","救援夏芒" if s.x.hp<=0 else "夏芒",s.x.pos])
	for k in s.loot:
		if near(s.loot[k],1.8): list.append([k,"找回矿石",s.loot[k]])
	list.sort_custom(func(a,b):return a[2].distance_to(s.p.pos)<b[2].distance_to(s.p.pos))
	return list

func interact(key):
	if not nearby().any(func(a):return a[0]==key): return
	if key in s.loot:
		var before=s.duplicate(true)
		s.pack.append(key)
		s.loot.erase(key)
		record("recover","拾得矿石",together())
		commit(before,"","矿石 +1")
		return
	match key:
		"xia":
			if s.x.hp>0: panel.emit("invite")
			elif s.food>0:
				var prev=s.duplicate(true)
				s.food-=1
				s.x.hp=50
				s.mode="follow"
				s.plan+=1
				record("aid","我用干粮救起夏芒",true)
				commit(prev,"","救起夏芒 · 干粮 -1")
			else: notice.emit("没有干粮，打开手记可以全队撤回","")
		"desk": panel.emit("desk")
		"well","camp","spring","leak":
			s.water=3
			s.energy=100.0
			if key in ["well","camp"]:
				s.p.hp=100
				if together(): s.x.hp=82
				s.food=maxi(s.food,3 if key=="well" else 1)
			notice.emit("已休整，水囊装满" if key in ["well","camp"] else "水囊装满","heal")
			save()
		"cache","berry","pipe","note","view":
			if not s.done.has(key):
				var before=s.duplicate(true)
				if key in ["cache","berry"]: s.food+=2
				if key in ["pipe","note"] and together(): s.trust+=1
				if not commit(before,key,{"pipe":"铜管锈痕朝下，回水却停了","note":"维护簿记着制冷取水与回水闸故障","view":"从高台看见白雪只落在育种庭一带","cache":"拾得两份干粮","berry":"采到两份山莓"}[key],together()): return
			panel.emit(key)
		"valve":
			if s.done.has(key): notice.emit("东边的浮桥已升起","")
			else: panel.emit("valve")
		"frost":
			if s.sample: panel.emit("result")
			elif not (s.done.has("pipe") or s.done.has("note")): panel.emit("missing")
			elif not pressure_safe(): panel.emit("pressure")
			else: panel.emit("frost")
		_: panel.emit(key)

func pressure_safe():
	if s.get("vent_time",0.0)>0: return true
	if s.done.has("pipe") and s.done.has("note"): return true
	for m in s.monsters:
		if m.hp>0 and m.home.distance_to(Valley.POINTS.frost[0])<10: return false
	return true

func sample():
	if s.sample or not pressure_safe() or not near(Valley.POINTS.frost[0],2.5) or not (s.done.has("pipe") or s.done.has("note")): return
	var before=s.duplicate(true)
	s.sample=true
	s.pack.append("frost")
	s.plan+=1
	s.route="霜结泄压" if s.get("vent_time",0.0)>0 else ("对照刻度" if s.done.has("pipe") and s.done.has("note") else "清场取样")
	s.vent_time=0.0
	if s.done.has("pipe") and s.done.has("note"):
		s.food+=1
		if together(): s.trust+=1
	if commit(before,"sample",s.route+"，取下霜晶，证实回水停滞",together()): panel.emit("result")

func retreat(dead):
	var origin=s.p.pos
	if dead:
		for k in s.pack.duplicate():
			if k!="frost":
				s.loot[k]=map.safe(s.p.pos)
				s.pack.erase(k)
	var msg="全队失利，普通矿石留在原地" if dead else "撤回驿站，保留随身物品"
	if s.joined and s.warned and not s.get("answered",false):
		s.answered=true
		s.trust+=-1 if dead else 1
		if dead: s.conflict="没能及时撤回"
	s.p=body(HOME,100)
	if s.joined:
		s.x=body(CAMP,82)
		s.mode="follow"
	s.plan+=1
	s.roll=0.0
	s.shots.clear()
	s.food=maxi(s.food,3)
	s.water=3
	s.energy=100.0
	s.lever=""
	s.channel=0.0
	s.warned=false
	record("return",msg,s.joined,origin)
	# Respawn must stay available even on storage failure.
	if not save():
		notice.emit("已回驿，写入失败。请检查存储空间并重试。","")
	else: notice.emit(msg,"heal")
	if dead: panel.emit("lost")

func move(a,dir,dist):
	var old=a.pos
	var offset=dir.limit_length()*dist
	for d in [Vector2(offset.x,0),Vector2(0,offset.y)]:
		if d!=Vector2.ZERO and map.open(a.pos+d+d.normalized()*0.14):
			a.pos+=d
	a.walk=old.distance_to(a.pos)>0.0001
	if a.walk and a.swing<=0: a.look=dir
	return a.walk

func enemy(at,d,wet=false):
	var closest=null
	for m in s.monsters:
		if m.hp<=0 or (wet and (m.wet<=0 or m.guard>0)): continue
		var dist=m.pos.distance_to(at)
		if dist<d and clear(at,m.pos):
			closest=m
			d=dist
	return closest

func clear(a,b):
	for i in range(1,ceili(a.distance_to(b)*3)):
		if not map.open(a.move_toward(b,i/3.0)): return false
	return true

func slash(a,is_player):
	if a.cd>0 or a.hp<=0: return
	a.cd=0.48 if is_player else 0.83
	a.swing=0.24
	var hit=enemy(a.pos,2.05)
	if hit!=null: a.look=a.pos.direction_to(hit.pos)
	sound.emit("sword")
	for m in s.monsters:
		if m.hp<=0 or m.pos.distance_to(a.pos)>2.1 or not clear(a.pos,m.pos): continue
		if a.look.dot(a.pos.direction_to(m.pos))<0.15 and a.pos.distance_to(m.pos)>0.7: continue
		harm(m,24 if is_player else 14)
		if m.hp<=0:
			s.loot[m.id]=map.safe(m.pos)
			if not is_player:
				record("guard","夏芒击退了"+("棘藤" if m.thorn else "岩背兽"),true,a.pos)
			sound.emit("collect")

func harm(a,n):
	if a.hp<=0: return
	if not a.has("id"):
		if a.hurt>0 or (a==s.p and s.roll>0): return
		a.hurt=0.78
		sound.emit("hit")
	else: a.hurt=0.16
	a.hp=maxi(0,a.hp-n)
	fx.append([a.pos,0.45,"-"+str(n)])
	if a==s.x and a.hp==0:
		s.plan+=1
		s.mode="down"
		notice.emit("夏芒倒地！靠近救援，或在手记中撤回。","alert")

func ford_index():
	for i in 3:
		var d=(s.p.pos-Valley.FORDS[i]).abs()
		if d.x<=3.5 and d.y<=5.2: return i
	return -1

func tell(text,sfx):
	notice.emit(text,sfx)
	return false

func cast(ice):
	if s.p.hp<=0 or s.p.cast>0: return
	if s.energy<20: return tell("稍等，精力正在恢复","")
	var i=ford_index()
	var vent=near(Valley.POINTS.vent[0],3.5) and not s.sample and s.get("vent_time",0.0)<=0
	var source=i>=0 or vent
	for id in Valley.SPRINGS:
		if near(Valley.POINTS[id][0],4): source=true
	if not ice and s.water<1 and not source: return tell("水囊空了，靠近浅槽或泉眼引水","")
	var m=enemy(s.p.pos,7 if s.upgrade=="water" else 5,ice)
	var pos
	if vent and (not ice or s.get("primed",false) or m==null):
		pos=Valley.POINTS.vent[0]
		if ice:
			if not s.get("primed",false): return tell("先将泉水引入泄压槽","")
			s.vent_time=16.0
			s.primed=false
			notice.emit("泄压槽已冻住，快去东北的水尺！","")
		else:
			s.primed=true
			notice.emit("泄压槽蓄满了，点雪花霜结","")
	elif i>=0 and not s.ice.has(i) and (m==null or not s.trough.has(i)):
		if ice and not s.trough.has(i): return tell("浅槽还干着，先引水","")
		pos=Valley.FORDS[i]
		if ice:
			s.ice[i]=18.0 if s.upgrade=="ice" else 12.0
			map.refresh(s)
			notice.emit("冰桥成形 · 沿亮蓝冰面通过","")
		else:
			s.trough[i]=true
			notice.emit("浅槽蓄满，霜结可造冰桥","")
	elif m!=null:
		pos=m.pos
		if ice:
			m.frozen=2.4 if s.upgrade=="ice" else 1.6
			m.guard=m.frozen+3.0
			m.warn=0.0
			m.rush=0.0
			m.wet=0.0
		else: m.wet=6.0
	elif source and not ice:
		s.water=3
		return tell("已从水源装满水囊","collect")
	else: return tell("先湿润敌人或浅槽，解冻后有短暂保护" if ice else "靠近浅槽或敌人引水","")
	if not ice and not source: s.water-=1
	s.energy-=20.0
	s.p.cast=0.32
	s.p.look=s.p.pos.direction_to(pos)
	fx.append([pos,0.45,"ice" if ice else "water",s.p.pos])
	sound.emit("ice" if ice else "water")

func dodge(dir):
	if s.dodge>0 or s.energy<12 or s.p.hp<=0: return
	s.dodge=1.2
	s.roll=0.26
	s.dash=dir.normalized() if dir.length()>0.15 else s.p.look
	s.energy-=12.0
	sound.emit("dodge")

func eat():
	if s.food<1 or s.p.hp>=100 or s.p.hp<=0: return
	s.food-=1
	s.p.hp=mini(100,s.p.hp+42)
	notice.emit("干粮 -1 · 体力恢复","heal")

func turn_handle(who):
	if not s.done.has("valve") and near(Valley.POINTS.valve[0],2.5):
		s.plan+=1
		s.lever=who
		s.channel=0.0

func handle(dt):
	if s.lever=="": return
	var partner=s.lever=="x"
	var a=s.x if partner else s.p
	if a.hp<=0 or a.pos.distance_to(Valley.POINTS.valve[0])>2.5:
		s.lever=""
		return
	if a.hurt>0: return
	s.channel+=dt
	a.cast=0.12
	if s.channel<3.0: return
	var before=s.duplicate(true)
	s.lever=""
	s.plan+=1
	if partner:
		s.mode="follow"
		s.trust+=1
	if commit(before,"valve",("夏芒" if partner else "我")+"转动绞盘，东侧浮桥升起",partner or together(),a.pos):
		map.refresh(s)
	else:
		s.lever=""
		s.mode="follow" if s.joined else s.mode

func companion(dt):
	var a=s.x
	a.walk=false
	if a.hp<=0: return
	var dest=s.p.pos
	var radius=1.4
	if s.mode=="follow" and a.hurt<=0 and a.get("evade_cd",0.0)<s.clock:
		for m in s.monsters:
			if m.hp<=0 or m.warn<=0 or m.warn>0.28: continue
			var offset=a.pos-m.pos
			if offset.length()<6 and absf(offset.cross(m.aim))<1.05 and offset.dot(m.aim)>=0:
				a.evade_cd=s.clock+1.55
				a.evade_end=s.clock+0.24
				a.evade=m.aim.orthogonal()
				if not map.open(a.pos+1.7*a.evade): a.evade*=-1
				break
	if s.mode=="follow" and a.get("evade_end",0.0)>s.clock:
		move(a,a.evade,8*dt)
		a.cast=0.09
		return
	match s.mode:
		"idle": return
		"home","retreat":
			dest=CAMP
			if dest.distance_to(a.pos)<0.7:
				if s.mode=="home": s.mode="idle"
				return
			radius=0.5
		"assist":
			dest=Valley.POINTS.valve[0]+Vector2(-0.89,0.0)
			radius=0.13
			if a.pos.distance_to(dest)<0.2:
				a.look=Vector2.RIGHT
				if s.lever!="x": turn_handle("x")
				if s.lever=="":
					s.lever="x"
					s.channel=0.0
				return
		"rescue": radius=0.9
		_:
			var foe=enemy(a.pos,4.6)
			if foe!=null and a.pos.distance_to(foe.pos)<1.9 and (s.mode=="hold" or together(3.3)):
				slash(a,false)
				return
			if s.mode=="hold": return
			if foe!=null and together(2.6) and (not s.p.walk or near(foe.pos,3.5)):
				dest=foe.pos
				radius=1.35
			elif can_assist() and not s.get("suggested") and s.lever=="":
				s.suggested=true
				notice.emit("夏芒：我去转绞盘。帮我挡一下！","click")
				s.mode="assist"
				s.plan+=1
				return
	if a.pos.distance_to(dest)>radius:
		var dir=map.step_to(a.pos,dest)
		move(a,dir,dt*(5.75 if s.mode=="follow" and not together(3) else 4.5))

func hostile(m,dt):
	m.walk=false
	if m.hp<=0: return
	for key in ["wet","guard","frozen"]: m[key]=maxf(0,m[key]-dt)
	if m.frozen>0: return
	var a=s.p
	if s.joined and s.x.hp>0 and m.pos.distance_to(s.x.pos)<m.pos.distance_to(a.pos): a=s.x
	var dist=m.pos.distance_to(a.pos)
	if m.rush>0:
		m.rush-=dt
		if not move(m,m.aim,10.0*dt): m.rush=0.0
		for who in ([s.p,s.x] if s.joined else [s.p]):
			if m.pos.distance_to(who.pos)<0.95:
				harm(who,19)
		return
	if m.warn>0:
		m.warn-=dt
		if m.warn<=0:
			m.swing=0.25
			if m.thorn: s.shots.append({"pos":m.pos,"v":m.aim*6.7,"life":1.8})
			else: m.rush=0.60
			m.cd=1.8 if m.thorn else 2.0
		return
	if dist>8 or a.hp<=0:
		if not m.thorn and m.pos.distance_to(m.home)>0.45: move(m,map.step_to(m.pos,m.home),dt*1.7)
		return
	m.look=m.pos.direction_to(a.pos)
	if m.cd<=0 and dist<(7.7 if m.thorn else 5.0) and clear(m.pos,a.pos):
		m.aim=m.look
		m.warn=0.8
		if near(m.pos,8): sound.emit("alert")
	elif not m.thorn and dist>1.5 and m.pos.distance_to(m.home)<8:
		move(m,m.look,dt*1.55)

func tick(dt,dir,attack):
	s.clock+=dt
	if s.get("vent_time",0.0)>0:
		s.vent_time=maxf(0,s.vent_time-dt)
		if s.vent_time==0: notice.emit("泄压冰封融化了，西南的槽可以再次蓄水","")
	s.energy=minf(100,s.energy+dt*10.0)
	for key in ["roll","dodge"]: s[key]=maxf(0,s[key]-dt)
	for a in [s.p,s.x]+s.monsters:
		for k in ["cd","swing","cast","hurt"]: a[k]=maxf(0,a[k]-dt)
	for i in s.ice.keys():
		s.ice[i]-=dt
		if s.ice[i]<=0:
			s.ice.erase(i)
			s.trough.erase(i)
			map.refresh(s)
			for a in [s.p,s.x]+s.monsters:
				if not map.open(a.pos): a.pos=map.safe(a.pos)
	for e in fx.duplicate():
		e[1]-=dt
		if e[1]<0: fx.erase(e)
	if s.p.hp>0:
		move(s.p,s.dash if s.roll>0 else dir,dt*(11 if s.roll>0 else 3.65))
		if attack and s.roll<=0: slash(s.p,true)
	for m in s.monsters: hostile(m,dt)
	for shot in s.shots.duplicate():
		shot.pos+=shot.v*dt
		shot.life-=dt
		if not map.open(shot.pos): shot.life=0.0
		if shot.life>0:
			for who in ([s.p,s.x] if s.joined else [s.p]):
				if shot.pos.distance_to(who.pos)<0.59:
					harm(who,13)
					shot.life=0.0
		if shot.life<=0: s.shots.erase(shot)
	if s.p.hp<=0:
		if not together(6) or s.food==0:
			retreat(true)
			return
		s.mode="rescue"
		s.lever=""
		if together(1.1):
			s.food-=1
			s.p.hp=45
			s.p.hurt=3.0
			s.mode="follow"
			s.plan+=1
			record("rescue","夏芒赶来救起我",true)
			notice.emit("夏芒用一份干粮救起了你","heal")
			save()
	elif s.joined and not s.warned and (s.p.hp<=s.limit or s.x.hp<=s.limit):
		s.warned=true
		notice.emit("夏芒：到撤退线了，去火塘或回驿吧！","alert")
		decision.emit("队伍有人受伤，请根据约定建议下一步。")
	companion(dt)
	handle(dt)
	checkpoint+=dt
	if checkpoint>=10:
		checkpoint=0
		save()
