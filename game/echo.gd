extends RefCounted

# A field journal. Only actual discoveries are durable. A return point is
# temporary and never survives quitting, retreating or taking a coach.
const SITES={
	"lamp":[Vector2(49,116),"归灯台","驿站东路有盏不肯熄灭的灯。","月芯 · 落印时震退近敌"],
	"mirror":[Vector2(24,97),"逆水镜","西桥北面，水里多了一个影子。","镜鳞 · 折返时打散飞弹"],
	"tree":[Vector2(95,72),"风弦树","鸣铃林荧穗滩东北，树下没有风。","松弦 · 回程根缚沿线的普通魔物"],
	"choir":[Vector2(113,30),"沉钟合唱席","地宫双室之间，有人还在唱和。","归曲 · 折返时庇护落点附近同伴"]}
const TEXT={
	"lamp":["冻住的灯罩上刻着一行小字。","“若我误了归期，替我留一盏灯。”","用火融霜，或请同行者替你扶住倾斜的灯架。"],
	"mirror":["信使的倒影在镜中警告你，别站在旧足迹上。","唤醒镜魇，躲开迟来的镜爆，再回来取走鳞片。","也可在岸边引水洗去倒影，保留水底的旧信。"],
	"tree":["信使将一封未寄出的信系在树梢。","用镜鳞反射月色，或让风刃拨响枝条。","也可付两枚灯铢，托采穗人攀树解下琴弦。"],
	"choir":["石席间回荡着信使的终曲。归乡人还在路上。","用两件遗物合奏，也可请附近队友唱第二声部。","独行者也能用地脉叩响钟座。"]}
const MEANS={"lamp":["熔霜","扶灯"],"mirror":["破魇","引水"],"tree":["折光","拨弦","托采"],"choir":["合奏","和声","叩钟"]}
var pos={}
var next_check=0.0
var origin=Vector2.ZERO
var until=0.0
var ready=0.0
var last=Vector2.ZERO
var trace=[]
var trace_until=0.0

func setup(g):
	if not g.s.has("echo"): g.s.echo={"seen":[],"solved":{},"pin":"","ending":"","friends":[],"cooldown":0.0}
	ready=g.s.echo.cooldown
	for k in SITES: pos[k]=g.map.safe(SITES[k][0])

func at(_g,k): return pos[k]

func goal(g):
	var k=g.s.echo.pin
	return [SITES[k][1],pos[k]]

func nearby(g,list):
	for k in pos:
		if g.in_reach(pos[k],2.35): list.append(["echo_"+k,SITES[k][1],pos[k]])

func tick(g):
	var s=g.s
	if until>0:
		if s.clock>=until or s.p.hp<=0 or s.p.pos.distance_squared_to(last)>2.25: until=0.0
		last=s.p.pos
	if preload("res://first_path.gd").focus(g) and not s.first.has("sign"): return
	if next_check>s.clock: return
	next_check=s.clock+0.32
	if s.p.hp<=0 or g.guild.watch!="": return
	for k in pos:
		if k in s.echo.seen or not g.in_reach(pos[k],6.8): continue
		s.echo.seen.append(k)
		g.record("sight_"+k,"听见了"+SITES[k][1]+"的回响",false,pos[k])
		g.save_next=true
		if not g.enemy(s.p.pos,6): g.notice.emit("听见铃声 · "+SITES[k][1]+"就在附近","moon")
		break

func ally(g):
	for id in g.guild.IDS:
		if not g.party.allied(g,id): continue
		var a=g.guild.actor(g.s,id)
		if a.hp>0 and g.in_reach(a.pos,4.5): return id
	return ""

func meeting(g,id):
	if id not in g.guild.IDS or id in g.s.echo.friends or g.s.p.hp<=0: return false
	var a=g.guild.actor(g.s,id)
	if a.hp<=0 or not g.in_reach(a.pos,3.2) or g.s.folk[id].rations>=3: return false
	return g.society.assignment(g,id).get("stage")=="carry"

func share(g,id):
	var s=g.s
	if not meeting(g,id) or s.food<1: return false
	var before=s.duplicate(true)
	s.food-=1
	s.folk[id].rations+=1
	s.echo.friends.append(id)
	g.guild.remember(g,id,"road_meal","在送货路上与旅人分食，约好帮忙接应","player",1)
	return g.commit(before,"road_meal_"+id,"分粮给"+g.guild.tag(id)+" · 日后在附近接应，月返快两秒",id=="xia")

func copy(g,id):
	var s=g.s
	var d=s.echo
	if id=="rumors":
		var lines=[]
		var buttons=[]
		for k in SITES:
			if k in d.solved:
				lines.append(SITES[k][1]+"   /   "+d.solved[k]+"    "+SITES[k][3])
			else:
				lines.append(("见过" if k in d.seen else "传闻")+"   /   "+SITES[k][2])
				buttons.append(["去"+SITES[k][1],"trail_"+k])
		if d.solved: lines.append("月返   ·   点一次留印，五秒内再点折返，沿途伤敌。")
		else: lines.append("任取一件遗物，便能学会失传的月返术。")
		if d.solved.size()==4 and d.ending=="":
			lines.append("信上写着“请替路上的人留一盏灯”。你想把它交给谁？")
			buttons=[["行商 · 四处可补水","letter_road",1],["同行者 · 月返疗伤","letter_song"]]
		elif d.ending!="": lines.append("终章   /   "+("灯下歇脚能补满水囊" if d.ending=="road" else "月返也能治疗落点附近的队友"))
		if s.navigation=="echo": buttons.append(["取消追踪","trail_stop"])
		return ["月弦遗歌     %d / 4"%d.solved.size(),lines,buttons]
	var k=id.trim_prefix("echo_")
	if k not in pos: return ["旧迹",[],[]]
	var title=SITES[k][1]
	if k in d.solved:
		var choices=[["翻看传闻","rumors",1]]
		if d.ending=="road": choices.append(["灯下补水","refill_"+k])
		return [title+"   /   "+d.solved[k],[SITES[k][3],"“钟响时，循着月亮留下的路回来。”"],choices]
	var options=[]
	var lines=TEXT[k].duplicate()
	match k:
		"lamp": options=[["点火 · 18 精力","song_lamp",1],["一起扶灯","pair_lamp"]]
		"mirror":
			var m=g.by_id("nightglass")
			if not m: options=[["唤醒镜魇","song_mirror",1],["引水 · 一份水","wash_mirror"]]
			elif m.hp>0:
				lines=["镜魇正守着鳞片。红圈锁定后，离开原地！"]
				options=[["迎战","close",1]]
			else: options=[["拾取镜鳞","song_mirror",1]]
		"tree": options=[["镜鳞 / 风刃","song_tree",1],["托采 · 2 灯铢","hire_tree"]]
		"choir": options=[["合奏 / 地脉","song_choir",1],["邀请和声","pair_choir"]]
	lines.append("遗物    "+SITES[k][3])
	return [title,lines,options]

func action(app,id):
	var g=app.g
	var s=g.s
	var d=s.echo
	if id=="rumors":
		app.show_page(id)
		return true
	if id=="echo_cast":
		if app.page=="": cast(g)
		return true
	var pair=id.split("_",true,1)
	if pair.size()!=2: return false
	var verb=pair[0]
	var k=pair[1]
	if verb=="provisions" and app.page=="folk_"+k:
		if share(g,k): app.show_page("")
		return true
	if verb=="trail" and app.page=="rumors" and (k=="stop" or k in pos):
		var before=s.duplicate(true)
		d.pin="" if k=="stop" else k
		s.navigation="auto" if not d.pin else "echo"
		app.hud.route_time=-1.0
		app.show_page("")
		g.commit(before,"","已恢复自动指引" if not d.pin else "循铃寻找 · "+SITES[k][1])
		return true
	if verb=="letter" and app.page=="rumors" and k in ["road","song"] and d.solved.size()==4 and d.ending=="":
		var before=s.duplicate(true)
		d.ending=k
		app.show_page("")
		g.commit(before,"moon_letter","四盏灯成为补水点" if k=="road" else "信成了歌 · 月返可治疗同行者")
		return true
	if verb not in ["song","pair","wash","hire","refill"] or k not in pos or app.page!="echo_"+k: return false
	app.show_page("")
	solve(g,k,verb)
	return true

func solve(g,k,verb):
	var s=g.s
	if k not in pos or s.p.hp<=0 or not g.in_reach(pos[k],2.35): return false
	var d=s.echo
	var before=s.duplicate(true)
	if k in d.solved:
		if verb!="refill" or d.ending!="road" or s.water>=3: return false
		s.water=3
		return g.commit(before,"","月灯下，水囊已满")
	var method=""
	var who="player"
	match verb+"_"+k:
		"pair_choir","pair_lamp":
			who=ally(g)
			if not who: return g.tell("需要一位在身旁的同行者","")
			method="和声" if k=="choir" else "扶灯"
		"song_lamp":
			if s.energy<18 or "fire" not in s.skills: return g.tell("先歇一歇，点火需要 18 精力","")
			s.energy-=18
			method="熔霜"
		"song_mirror":
			var m=g.by_id("nightglass")
			if not m:
				m=g.make_enemy("nightglass",pos[k],true,142)
				m.merge({"glass_at":Vector2.ZERO,"glass_warn":0.0,"glass_cd":1.0,"cd":1.7},true)
				s.monsters.append(m)
				return g.commit(before,"","镜魇苏醒 · 离开红圈，别站着不动")
			if m.hp>0: return false
			method="破魇"
		"wash_mirror":
			if g.by_id("nightglass"): return false
			if s.water<1: return g.tell("去井边或泉边补水","")
			s.water-=1
			method="引水"
		"song_tree":
			if d.solved.has("mirror"): method="折光"
			elif "gale" in s.skills and s.energy>=20:
				method="拨弦"
				s.energy-=20
			else: return g.tell("需要镜鳞，或风刃和 20 精力","")
		"hire_tree":
			if s.reach.credit<2 or not g.supply.dues(g,2): return g.tell("未能支付，带两枚灯铢或试试别的办法","")
			s.reach.credit-=2
			method="托采"
		"song_choir":
			if d.solved.size()>=2: method="合奏"
			elif "quake" in s.skills and s.energy>=25:
				s.energy-=25
				method="叩钟"
			else: return g.tell("需要两件遗物，或地脉和 25 精力","")
		_: return false
	if k not in d.seen: d.seen.append(k)
	d.solved[k]=method
	if d.pin==k:
		d.pin=""
		if s.navigation=="echo": s.navigation="auto"
	g.society.life.discover(g,who,k)
	var msg=SITES[k][3]
	if d.solved.size()==1: msg="学会月返 · 点一次留印，五秒内再点折返伤敌"
	if d.solved.size()==4: msg="四件遗物集齐 · 翻开传闻，决定信的去向"
	g.record("song_"+k,SITES[k][1]+" · "+method+"，获得"+SITES[k][3].split(" · ")[0],who=="xia",pos[k])
	if not g.commit(before,"",msg): return false
	g.sound.emit("moon")
	return true

func cast(g):
	var s=g.s
	var d=s.echo.solved
	if not d or s.p.hp<=0 or s.roll>0 or s.p.cast>0: return false
	if until<=s.clock:
		if ready>s.clock: return false
		if s.energy<24: return g.tell("留印需要 24 精力","")
		s.energy-=24
		s.recover_delay=maxf(s.recover_delay,1.2)
		origin=s.p.pos
		last=origin
		until=s.clock+5
		ready=s.clock+10
		for id in s.echo.friends:
			var a=g.guild.actor(s,id)
			if a.hp>0 and g.in_reach(a.pos,5):
				ready-=2
				break
		s.echo.cooldown=ready
		s.p.cast=0.2
		g.sound.emit("moon")
		if "lamp" in d:
			for m in s.monsters:
				if m.hp>0 and not m.get("elite",false) and m.id!="nightglass" and g.in_reach(m.pos,2.5):
					for i in 5:
						if not g.move(m,origin.direction_to(m.pos),0.24): break
		return true
	if not g.map.open(origin) or not g.in_reach(origin,8): return g.tell("落印太远或有障碍 · 走近再试","")
	trace=[s.p.pos,origin]
	trace_until=s.clock+0.42
	s.p.pos=origin
	s.p.cast=0.26
	until=0.0
	g.sound.emit("reprise")
	for m in s.monsters:
		if m.hp<=0: continue
		var q=origin if trace[0]==origin else Geometry2D.get_closest_point_to_segment(m.pos,trace[0],origin)
		if q.distance_to(m.pos)>1.65 or not g.clear(q,m.pos): continue
		g.combat.harm(g,m,36,true,"arc")
		if "tree" in d and not m.get("elite",false): m.stagger=maxf(1.35,m.get("stagger",0.0))
	if "mirror" in d:
		for shot in s.shots.duplicate():
			if g.in_reach(shot.pos,4): s.shots.erase(shot)
	if "choir" in d:
		for id in g.guild.IDS:
			var a=g.guild.actor(s,id)
			if not g.party.allied(g,id) or a.hp<=0 or not g.in_reach(a.pos,4): continue
			a.hurt=maxf(a.hurt,1.4)
			if s.echo.ending=="song": a.hp=mini(82 if id=="xia" else 108 if id=="shi" else 90,a.hp+12)
	return true

func mirror_beast(g,m,dt):
	if m.hp<=0 or m.frozen>0 or m.get("stagger",0)>0: return
	if m.glass_warn>0:
		m.glass_warn=maxf(0,m.glass_warn-dt)
		if m.glass_warn>0: return
		for a in g.combat.boss.targets(g):
			if a.hp>0 and m.glass_at.distance_to(a.pos)<1.85 and g.clear(m.glass_at,a.pos):
				g.combat.harm(g,a,19,true,"shot")
		g.combat._effect(g.s,"quake",m.glass_at,0.4)
		if g.near(m.pos,10): g.sound.emit("reprise")
	elif g.in_reach(m.pos,8):
		m.glass_cd-=dt
		if m.glass_cd<=0:
			m.glass_at=g.s.p.pos
			m.glass_warn=1.15
			m.glass_cd=2.8
			if g.near(m.pos,10): g.sound.emit("alert")

static func valid(s):
	var foes=s.monsters.filter(func(m):return m.id=="nightglass")
	if not s.has("echo"): return not foes and s.get("navigation")!="echo"
	var d=s.echo
	if not d is Dictionary or not d.get("seen") is Array or not d.get("solved") is Dictionary: return false
	if not d.get("cooldown") is float or not is_finite(d.cooldown) or d.cooldown<0 or d.cooldown>s.clock+10.01: return false
	if not d.get("friends") is Array or d.friends.size()>preload("res://registry.gd").IDS.size(): return false
	for id in d.friends:
		if id not in preload("res://registry.gd").IDS or d.friends.count(id)!=1 or not s.done.has("road_meal_"+id): return false
	if d.get("ending") not in ["","road","song"] or (d.ending!="" and d.solved.size()!=4): return false
	if d.get("pin") not in SITES and (d.get("pin")!="" or s.get("navigation")=="echo"): return false
	if d.seen.size()>4: return false
	for k in d.seen:
		if k not in SITES or d.seen.count(k)!=1: return false
	for k in d.solved:
		if k not in d.seen or d.solved[k] not in MEANS[k]: return false
	if not foes: return d.solved.get("mirror")!="破魇"
	var m=foes[0]
	if foes.size()!=1 or not m.get("glass_at") is Vector2 or not m.glass_at.is_finite(): return false
	for k in ["glass_warn","glass_cd"]:
		if not m.get(k) is float or not is_finite(m[k]): return false
	return "mirror" not in d.solved or (d.solved.mirror=="破魇" and m.hp==0)
