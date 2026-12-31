extends RefCounted
const Coast=preload("res://coast.gd")
const Folk=preload("res://tidefolk.gd")
const UI=preload("res://sea_book.gd")
const FOES={"reef_crab":[163,116,88],"reef_manta":[168,99,76],"reef_mother":[179,92,246],"reef_eel":[182,115,102]}
var folk=Folk.new()
var ring=-1.0
var center=Vector2.ZERO
var index=0
var history=0
var arrived=false

func setup(g):
	var s=g.s
	if not s.has("sea"):
		s.sea=folk.seed(s)
		s.sea.merge({"stage":0,"ending":"","salt":0,"harvest":0.0,"tide":0.0,"lamp":0.0,"cape":false,"wear":false,
			"archive":false,"spawn":false,"pin":"","sales":0,"rest":0.0,"arrived":false,"pupils":0})
		folk.news(s,"三艘空船漂回白帆渡，帆上结了雪。")
	if s.sea.stage>=3: g.study.learn(g,"player","tide")
	s.sea.merge({"patrol":"","patrol_at":s.clock+145.0,"defenses":0})
	folk.progress=s.clock

func goal(g):
	var s=g.s
	var c=s.sea
	var k=c.pin
	if k=="":
		k=["loom","pool","loom","first","second","sail","loom","cache"][c.stage]
		if c.patrol!="": k=PATROLS[c.patrol]
		elif c.stage==7 and c.archive and not s.done.has("sea_mail"): k="pool"
		elif c.stage==7 and c.archive: k="trade" if c.salt>0 else "pool"
		if c.stage==7 and not s.done.has("rune_sail") and (s.done.has("rune_first") or s.done.has("rune_second")):
			if not s.done.has("rune_second"): k="second"
			elif not s.done.has("rune_first"): k="first"
			elif g.by_id("reef_mother").hp>0: return ["退潮破甲",g.by_id("reef_mother").pos]
			else: k="sail"
		if c.stage==5 and g.by_id("reef_mother")!=null and g.by_id("reef_mother").hp>0: return ["用退潮破甲",g.by_id("reef_mother").pos]
	if k!="trade" and s.p.pos.x<77 and k!="ship": return ["到南渡船乘船",Coast.at("ship")]
	return [Coast.SITES[k][1],Coast.at(k)]

func hint(g):
	var s=g.s
	var c=s.sea
	var ally=g.party.id(g)
	if ally in c.crew and c.pin!="" and s.folk[ally].mind.trail==c.pin:
		return "与"+g.guild.tag(ally)+"去"+Coast.SITES[c.pin][1]+"查对拓印，击退附近魔物"
	if c.patrol!="" and c.pin=="": return Coast.SITES[PATROLS[c.patrol]][1]+"有魔物阻航 · 可去支援"
	if c.pin!="": return "海图可随时改回追踪织潮人的委托"
	if s.p.pos.x<77: return "折枝驿向南 · 乘白帆船渡海"
	if c.stage==7 and not s.done.has("rune_sail") and (s.done.has("rune_first") or s.done.has("rune_second")):
		if not s.done.has("rune_second"): return "沿栈桥向北 · 拓北灯纹"
		if not s.done.has("rune_first"): return "沿栈桥向南 · 拓南灯纹"
		return "接近螯母，用退潮破甲再挥剑" if g.by_id("reef_mother").hp>0 else "沿北灯东桥前往天仪，校准双环"
	if c.stage==7 and c.archive and not s.done.has("sea_mail"): return "回月盐田寄船员的信 · 带上一包月盐"
	if c.stage==7 and c.archive and c.salt>0: return "带月盐去灯河盐栈 · 雪园主线可在海图行装里切回"
	if s.p.pos.x<132: return "灯河盐栈往东 · 沿栈桥上岛"
	if c.stage==4: return "北行到灯龛再施退潮 · 还剩 %d 秒"%ceili(c.lamp-s.clock)
	if c.stage==5 and g.by_id("reef_mother").hp<=0: return "进入天仪 · 决定织机往何处送水"
	if c.stage==7 and c.archive: return "运盐到灯河盐栈换灯铢 · 海图可追踪渡口"
	return ["到祭织屋看空船留下的帆","到东边盐田取月盐 · 注意锈爪蟹","带月盐回祭织屋染帆","靠近南灯龛 · 点右侧「退潮」","", "退潮震碎螯母的盐甲，再用火球和剑","到祭织屋告诉大家你的决定","去沉书礁寻找失踪水手的信"][c.stage]

const PATROLS={"reef_manta":"second","reef_crab":"pool","reef_eel":"cache"}
func patrol(g):
	var s=g.s
	var c=s.sea
	if not s.done.has("rune_sail") or not s.done.has("sea_mail") or not c.spawn: return
	if c.patrol!="":
		if g.by_id(c.patrol).hp<=0:
			var ally=g.party.id(g)
			c.defenses+=1
			c.patrol_at=s.clock+104.0
			c.stock=mini(24,c.stock+2)
			var report="航路重开 · 盐栈收回两包盐"
			if g.near(g.by_id(c.patrol).pos,10):
				s.food+=1
				report+="，船员送来干粮"
				if ally!="" and g.party.together(g,6):
					s.folk[ally].xp+=1
					g.guild.remember(g,ally,"patrol","与旅人护送盐船归港","player",1)
			folk.news(s,report,true)
			c.patrol=""
			g.save_next=true
		return
	if s.clock<c.patrol_at or s.p.pos.x<125: return
	var id=PATROLS.keys()[c.defenses%PATROLS.size()]
	var m=g.by_id(id)
	if not m or g.near(m.home,7): return
	if m.hp<=0:
		var hp=FOES[id][2]+mini(60,8*c.defenses)
		m.clear()
		m.merge(g.make_enemy(id,Vector2(FOES[id][0],FOES[id][1]),id!="reef_crab",hp))
	c.patrol=id
	folk.news(s,Coast.SITES[PATROLS[id]][1]+"有"+g.guild.enemy_name(m)+"阻航，盐船求援",true)
	g.save_next=true

func tick(g):
	var s=g.s
	var c=s.sea
	folk.tick(g)
	patrol(g)
	if c.stage==4 and s.clock>=c.lamp:
		c.stage=3
		g.notice.emit("潮水回来了，到南灯龛重试","droplet")
	if s.p.pos.x<132:
		arrived=false
		return
	if not c.spawn:
		for id in FOES:
			var f=FOES[id]
			s.monsters.append(g.make_enemy(id,Vector2(f[0],f[1]),id in ["reef_manta","reef_eel"],f[2]))
		c.spawn=true
		g.save_next=true
	if not arrived:
		arrived=true
		if not c.arrived:
			c.arrived=true
			folk.news(s,"旅人的船靠岸。祭织屋的白帆亮了。")
		if s.navigation in ["auto","east"] and not s.get("first",{}).get("active",false): s.navigation="sea"
		g.notice.emit("潮绫群岛  ·  "+Coast.name_of(s.p.pos),"droplet")
	var m=g.by_id("reef_mother")
	if m and m.hp>0 and m.frozen<=0 and g.near(m.pos,8):
		if s.clock>=m.get("wave",0.0):
			m.wave=s.clock+6.0
			m.foam=s.clock+1.8
		if m.get("foam",0)>0 and m.foam<=s.clock:
			m.foam=0.0
			if g.near(m.pos,4.2): g.combat.harm(g,s.p,20,true,"shot")
			g.sound.emit("spell_burst")

func nearby(g,rows):
	var s=g.s
	if s.get("first",{}).get("active",false) and s.p.pos.x<120: return
	for k in Coast.SITES:
		var p=Coast.at(k)
		if g.in_reach(p,2.4): rows.append(["sea_"+k,Coast.SITES[k][1],p])
	for i in 4:
		var person=s.sea.crew[i]
		if not g.People.on_duty(g,person): continue
		var p=s.folk[person].actor.pos
		if g.Agent.invitation(g,person): rows.push_front(["sea_talk"+str(i),Folk.CREW[i][0]+"的邀请",p])
		elif g.in_reach(p,2.0): rows.append(["sea_talk"+str(i),Folk.CREW[i][0],p])

func ally_tide(g,id,m):
	var a=g.guild.actor(g.s,id)
	if "tide" not in g.study.skills(g,id) or a.hp<=0 or a.cast>0 or a.cd>0 or a.get("tide_until",0)>g.s.clock: return false
	if not m or m.hp<=0 or m.wet>0 or a.pos.distance_to(m.pos)>5.5 or not g.clear(a.pos,m.pos) or a.get("focus31",100)<18: return false
	a.focus31=a.get("focus31",100.0)-18
	a.tide_until=g.s.clock+6
	a.cd=.65
	a.cast=.32
	m.wet=4.0
	if not m.elite:
		m.frozen=maxf(m.frozen,1.3)
		m.warn=0.0
		m.rush=0.0
	if m.id=="reef_mother":
		m.crack=g.s.clock+6.5
		m.foam=0.0
	center=a.pos
	ring=g.s.clock+.75
	if g.near(a.pos,12): g.sound.emit("spell_gale")
	var f=g.s.folk[id]
	if f.has("shore"): f.shore.uses+=1
	g.study.practice(g,id,"tide")
	g.guild.remember(g,id,"cast_tide","对"+g.guild.enemy_name(m)+"施展退潮，浸湿了目标")
	g.save_next=true
	return true

func cast(g):
	var s=g.s
	var c=s.sea
	if (c.stage<3 and "tide" not in s.skills) or s.p.hp<=0: return
	if c.tide>s.clock or s.energy<18:
		g.notice.emit("退潮需要 18 精力，歇一会再施法","")
		return
	g.study.practice(g,"player","tide")
	c.tide=s.clock+(3 if s.done.has("sea_codex") else 4)
	s.energy-=18
	ring=s.clock+0.75
	center=s.p.pos
	s.p.cast=0.34
	g.sound.emit("spell_gale")
	for m in s.monsters:
		if m.hp<=0 or not g.near(m.pos,5.5) or not g.map.visible(s.p.pos,m.pos): continue
		m.wet=4.0
		if not m.elite:
			m.frozen=maxf(m.frozen,1.3)
			m.warn=0.0
			m.rush=0.0
		if m.id=="reef_mother":
			m.crack=s.clock+6.5
			m.foam=0.0
			g.notice.emit("盐甲碎了！趁现在进攻","ice")
	if c.stage==3 and g.in_reach(Coast.at("first"),3):
		c.stage=4
		c.lamp=s.clock+22
		g.notice.emit("南灯亮了 · 去北灯再施一次退潮","seal")
		g.save_next=true
	elif c.stage==4 and g.in_reach(Coast.at("second"),3):
		c.stage=5
		folk.news(s,"双灯照出天仪。它连着雪园的回水管。",true)
		g.notice.emit("双灯共鸣 · 小心东边螯母的环浪","seal")
		g.save_next=true

func price(g):
	var c=g.s.sea
	return 2+int(Folk.weather(g.s)==3)+int(c.stock<6)+int(g.s.reach.flow!="")+int(c.ending=="fleet")

func action(app,id):
	if not id.begins_with("sea_"): return false
	var g=app.g
	var s=g.s
	var c=s.sea
	var op=id.trim_prefix("sea_")
	if op.begins_with("yes") or op.begins_with("no"):
		var seat=op.right(1)
		if seat in ["0","1","2","3"] and app.page=="sea_talk"+seat and g.Agent.answer(g,c.crew[int(seat)],op.begins_with("yes")): app.show_page("")
		else: app.toast("邀约已过期或当前不能结伴","")
		return true
	if op=="cast":
		if app.page=="": cast(g)
		return true
	if op in ["book","log","crew","order","gear","codex"]:
		history=0
		app.show_page(id)
		return true
	if op in ["older","newer"]:
		history=clampi(history+(5 if op=="older" else -5),0,5*int((c.journal.size()-1)/5))
		return true
	if op=="next":
		index=(index+1)%4
		return true
	if op=="eat" and app.page=="sea_well": op="rest"
	if op in ["salt","read","sell","mail","rest","first","second","sail"]:
		var response=g.Actions.execute(g,op)
		if response.ok: app.show_page("")
		else: app.toast(response.message,"")
		return true
	var before=s.duplicate(true)
	var msg=""
	var event=""
	if op.begins_with("pin"):
		if op.substr(3)!="" and not op.substr(3) in Coast.SITES: return true
		c.pin=op.substr(3)
		s.navigation="sea"
		msg="追踪 · "+goal(g)[0]
	elif op=="off":
		s.navigation="story"
		c.pin=""
		msg="回到雪园主线"
	elif op=="wear" and c.cape:
		c.wear=not c.wear
		msg="穿上潮绫披肩" if c.wear else "收好潮绫披肩"
	elif op=="bind" and app.page=="sea_codex" and c.known.size()==3 and c.stage==7 and c.archive and not s.done.has("sea_codex"):
		event="sea_codex"
		msg="合订潮汐志 · 退潮冷却减为三秒"
		folk.news(s,msg,true)
	elif op=="friend":
		var i=int(app.page.right(1))
		var who=c.crew[i]
		var a=s.folk[who].shore
		if not g.People.on_duty(g,who) or not app.page.begins_with("sea_talk") or not g.in_reach(s.folk[who].actor.pos,2.1) or s.food<=0: return true
		s.food-=1
		a.shared+=1
		g.guild.remember(g,who,"share","旅人在路上分了我一份干粮","player",1)
		a.effort=5
		msg=Folk.CREW[i][0]+"记住了你。"+("送你一包月盐。" if a.shared==2 else "下次一起听潮吧。")
		if a.shared==2: c.salt+=1
	else:
		var k=app.page.trim_prefix("sea_")
		if k not in Coast.SITES or not g.in_reach(Coast.at(k),2.4): return true
		if op=="board" and k in ["ship","port"]:
			if g.enemy(s.p.pos,6)!=null or g.tales.member(g,"player") or g.society.busy(g,"player") or s.p.hp<=0:
				app.show_page("sea_busy")
				return true
			var ally=g.party.id(g)
			if ally!="" and (not g.in_reach(g.guild.actor(s,ally).pos,5) or g.guild.actor(s,ally).hp<=0):
				app.show_page("sea_busy")
				return true
			var out=k=="ship"
			s.p.pos=Coast.at("port" if out else "ship")
			if ally!="": g.guild.actor(s,ally).pos=s.p.pos+Vector2.RIGHT
			s.roll=0.0
			g.echo.until=0.0
			s.navigation="sea" if out else "story"
			c.pin=""
			msg="白帆靠岸 · 向东北去祭织屋" if out else "回到折枝驿"
		elif op=="begin" and k=="loom" and c.stage==0:
			c.stage=2 if c.salt else 1
			c.pin=""
			s.navigation="sea"
			event="sea_promise"
			msg="接下白帆委托 · "+("先取月盐" if c.stage==1 else "用月盐染帆")
		elif op=="learn" and k=="loom" and c.stage==2 and c.salt>0:
			c.stage=3
			g.study.learn(g,"player","tide")
			c.salt-=1
			event="sea_spell"
			msg="学会退潮 · 在南灯龛前施放"
		elif op in ["school","fleet"] and k=="sail" and c.stage==5 and g.by_id("reef_mother").hp<=0:
			c.ending=op
			c.stage=6
			event="sea_verdict"
			msg="天仪送水去盐田，船队增产" if op=="fleet" else "天仪送水去织校，公开退潮术"
			g.reach.news(g,msg)
		elif op=="award" and k=="loom" and c.stage==6:
			c.cape=true
			c.wear=true
			c.stage=7
			event="sea_cloak"
			msg="收到潮绫披肩 · 自动穿戴，抵御飞刺"
		else: return true
		if event!="": folk.news(s,msg,true)
	if msg!="" and g.commit(before,event,msg):
		app.show_page("")
	return true

static func valid(s):
	if not s.has("sea"): return s.get("navigation")!="sea"
	var c=s.sea
	if not c is Dictionary: return false
	if c.has("patrol") and (c.patrol not in PATROLS.keys()+[""] or not c.get("defenses") is int or c.defenses<0 or not c.get("patrol_at") is float or not is_finite(c.patrol_at)): return false
	for k in ["pupils","stage","salt","sales","stock","records","last","turns","fund","ships","lessons","fights","visits"]:
		if not c.get(k) is int or c[k]<0: return false
	for k in ["tide","lamp","harvest","shift","rest","news_at"]:
		if not c.get(k) is float or not is_finite(c[k]): return false
	for k in ["spawn","archive","wear","cape","arrived"]:
		if not c.get(k) is bool: return false
	if c.pupils>12 or c.stage>7 or c.get("pin","?") not in Coast.SITES.keys()+[""] or c.get("ending") not in ["","school","fleet"]: return false
	if (c.stage>=6)!=(c.ending!="") or c.cape!=(c.stage==7) or (c.wear and not c.cape): return false
	if not c.get("known") is Dictionary or not c.get("name") is String or not c.get("headline") is String: return false
	for key in c.known:
		if key not in ["空心灯芯","双潮刻度","盐封织谱"] or c.known[key] not in [0,1,2,3]: return false
	for k in ["homes","crew","club","journal"]:
		if not c.get(k) is Array: return false
	if c.crew.size()!=4 or c.homes.size()!=12 or c.journal.size()>32: return false
	for i in c.club:
		if i not in [0,1,2,3]: return false
	for h in c.homes:
		if h is Dictionary and h.has("pan60") and (not h.pan60 is bool or not h.pan60 or h.get("craft")==1): return false
		if not h is Dictionary or not h.has_all(["craft","store","port","work","trained"]) or not h.trained is bool or not h.work is int or not h.store is int or h.port not in [0,1,2,3,4] or h.craft not in [0,1,2]: return false
	if c.has("shell_total"):
		if c.crew!=preload("res://registry.gd").ISLAND or not c.get("shell_bank") is int or c.shell_bank<0 or not s.get("folk") is Dictionary: return false
		for who in c.crew:
			if not s.folk.get(who) is Dictionary: return false
			var f=s.folk[who]
			if not f.get("shells") is int or f.shells<0 or not f.get("shore") is Dictionary: return false
			var a=f.shore
			if a.get("dest") not in Coast.SITES or not a.get("steps") is Array or a.steps.size()>6 or not a.steps.all(func(x):return x in Coast.SITES): return false
			if not a.get("clues") is Array or not a.get("past") is Array or a.past.size()>6: return false
			if not a.past.all(func(row):return row is String): return false
			for k in ["aim","job","partner","offer","why"]:
				if not a.get(k) is String: return false
			if a.partner not in c.crew+[""] or a.offer not in c.crew+[""]: return false
			for k in ["shared","visits","salt","effort","fails","plans","offers","uses"]:
				if not a.get(k) is int: return false
			for k in ["review","ready","until","wait"]:
				if not a.get(k) is float or not is_finite(a[k]): return false
		if preload("res://people.gd").shell_total(s)!=c.shell_total: return false
	for i in c.crew.size():
		if c.has("shell_total"): break
		var a=c.crew[i]
		if not a is Dictionary or a.get("identity",preload("res://registry.gd").ISLAND[i])!=preload("res://registry.gd").ISLAND[i]: return false
		if not a is Dictionary or not a.has_all(["pos","dest","level","job","memory","clues","skill","coin","trust","bond","salt","effort","wait","visits","wins"]): return false
		if a.has("identity"):
			if not a.get("previous") is Array or a.previous.size()!=c.crew.size() or not a.get("last_note") is String: return false
			for v in a.previous:
				if not v is int: return false
		if not a.pos is Vector2 or not a.pos.is_finite() or a.dest not in Coast.SITES or not a.trust is Array or a.trust.size()!=4: return false
		if not a.job is String or not a.skill is bool or not a.wait is float: return false
		for v in a.trust:
			if not v is int: return false
		if not a.clues is Array or not a.memory is Array or a.memory.size()>6: return false
		for k in ["level","coin","bond","salt","effort","visits","wins"]:
			if not a[k] is int: return false
	for i in c.homes.size():
		var h=c.homes[i]
		if h.has("identity") and (h.identity!="home%02d"%i or not h.get("memory") is Array or h.memory.size()>3 or not h.get("relations") is Dictionary): return false
	if c.spawn:
		for id in FOES:
			if not s.monsters.any(func(m):return m.id==id): return false
	return true
