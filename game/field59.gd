extends RefCounted
# A hypothesis needs both observation and application. Only an actual hit
# or a completed experiment at a field site can supply an application.
const R=preload("res://registry.gd")
const KEYS=["dew","echo","wake"]
const PAIR={"dew":["fire","spike"],"echo":["gale","quake"],"wake":["bolt","fire"]}
const NAME={"dew":"雾衣","echo":"回风阵","wake":"引航焰"}
const EFFECT={"dew":"护身挡击","echo":"截断身边飞刺","wake":"补充施法精力"}
const LORE={"dew":"rill","echo":"chime","wake":"foam"}
const FX={"dew":"mantle59","echo":"vortex59","wake":"beacon59"}
const PROBLEM={"dew":"支渠再次结冰","echo":"护墙被矿车震松","wake":"潮雾吞没灯光"}
const FIX={"dew":"水道稳住，药圃得水","echo":"复核风眼，拦截飞刺","wake":"稳住航标，近处可避险"}
var page=0
var active=""
var hits={}
var clock=0.0

func setup(s):
	s.currents.merge({"lab":{},"strain":{"dew":0,"echo":0,"wake":0},"used59":0,"checks59":0,"repairs59":0})
	clock=s.clock
	hits.clear()
	page=0
	active=""

static func valid(c):
	if not c.has("lab"):
		return not c.has("strain") and not c.after.values().any(func(f):return f.has("audit"))
	if not c.lab is Dictionary or not c.get("strain") is Dictionary: return false
	for key in ["used59","checks59","repairs59"]:
		if not c.get(key) is int or c[key]<0: return false
	for k in KEYS:
		if c.strain.get(k) not in [0,1,2,3]: return false
		var field=c.after.get(k,{})
		if field.has("audit"):
			if not field.audit is float or not is_finite(field.audit) or not field.get("strength") is int or field.strength not in [1,2,3,4] or not field.get("serial") is int: return false
		if field.has("forecast512"):
			if not field.has("audit") or not field.forecast512 is int or field.forecast512 not in [1,2,3]: return false
			if not c.book.any(func(row):return row is Dictionary and row.get("n")==field.serial and row.get("k")==k and row.get("method")=="trace"): return false
	for id in c.lab:
		if id not in R.OWNERS or not c.lab[id] is Dictionary: return false
		for k in c.lab[id]:
			var a=c.lab[id][k]
			if k not in KEYS or not a is Dictionary: return false
			for key in ["seen","proof","miss","used","lesson"]:
				if not a.get(key) is int or a[key]<0: return false
			if not a.get("why") is String or a.why.length()>80: return false
	for row in c.book:
		if not row is Dictionary or not row.get("actors",[]) is Array or not row.get("player",false) is bool: return false
		for id in row.get("actors",[]):
			if id not in R.IDS or row.actors.count(id)!=1: return false
		if not row.get("trials",[]) is Array or row.get("trials",[]).size()>2: return false
		var authors=[]
		for trial in row.get("trials",[]):
			if not trial is Dictionary or row.get("k") not in KEYS or trial.get("spells")!=PAIR[row.k] or trial.get("spent")!=26: return false
			if not row.get("t") is float or not trial.get("at") is float or not is_finite(trial.at) or trial.at<row.get("t",0): return false
			var who=trial.get("who")
			if who in authors or (who!="player" and (who not in row.get("actors",[]) or row.get("method")!="experiment")): return false
			authors.append(who)
		if row.get("method")=="experiment" and (row.get("actors",[]).size()!=1 or row.actors[0] not in authors): return false
		if row.has("lesson512"):
			var note512=row.lesson512
			if row.get("k") not in KEYS or row.get("method")!="pair" or not row.get("player") or row.get("actors",[]).size()!=1 or not note512 is Dictionary: return false
			if note512.size()!=2 or note512.get("teacher") not in ["player",row.actors[0]] or note512.get("spell") not in PAIR[row.k]: return false
		if not row.get("follow","") is String or row.get("follow","").length()>100: return false
	return true

func note(s,id,k):
	var lab=s.currents.lab
	if not lab.has(id): lab[id]={}
	if not lab[id].has(k):
		lab[id][k]={"seen":0,"proof":0,"miss":0,"used":0,"lesson":0,"why":""}
	return lab[id][k]

func level(a):
	if a.seen+a.lesson==0 or a.proof<2: return 0
	return 2 if a.proof>=5 and a.seen+a.lesson>=2 else 1

func ready(g,id,k):
	var skills=g.study.skills(g,id)
	return PAIR[k].all(func(v): return v in skills)

func idea(g,k):
	return g.study.NAMES[PAIR[k][0]]+" → "+g.study.NAMES[PAIR[k][1]]

func prove(g,id,k,why):
	var a=note(g.s,id,k)
	var old=level(a)
	a.proof+=1
	a.why=why
	if level(a)>old:
		var text=("掌握" if old==0 else "精研")+NAME[k]+" · "+EFFECT[k]
		if id=="player": g.notice.emit(text,"success")
		else: g.guild.remember(g,id,"experiment59",text+" · "+why)
	g.world_dirty=true

func observe(g,id,k,why):
	var a=note(g.s,id,k)
	a.seen+=1
	a.why=why
	g.world_dirty=true

func hit(g,id,spell):
	var s=g.s
	if not s.has("currents") or not s.currents.has("lab") or id not in R.OWNERS: return
	var prev=hits.get(id,[])
	hits[id]=[spell,s.clock]
	if not prev or prev[0]==spell: return
	for k in KEYS:
		if PAIR[k]!=[prev[0],spell] or not ready(g,id,k): continue
		var a=note(s,id,k)
		var limit=6 if g.currents.road.style(s,id)=="weave" and g.currents.road.trained(s,id,"weave") else 5
		if s.clock-prev[1]>limit:
			a.miss+=1
			a.why="间隔太长，前一击的余势已散"
			if id=="player": g.notice.emit(NAME[k]+" · 需在%d秒内接续命中"%limit,"")
			return
		if not a.seen and not a.lesson:
			observe(g,id,k,"战斗中发现两术共鸣")
			if id=="player": g.notice.emit("发现"+NAME[k]+" · 寻迹中查看研习","collect")
			return
		prove(g,id,k,"两术先后命中")
		var rank=level(a)
		if not rank: return
		var body=s.p if id=="player" else g.guild.actor(s,id)
		if body.hp<=0: return
		a.used+=1
		g.currents.road.resonance(g,id,body,k)
		match k:
			"dew": body.protected_until=maxf(body.get("protected_until",0.0),s.clock+1.0+.6*rank)
			"echo":
				for i in range(s.shots.size()-1,-1,-1):
					if s.shots[i].pos.distance_to(body.pos)<3+rank: s.shots.remove_at(i)
			"wake":
				if id=="player": s.energy=minf(100,s.energy+8+4*rank)
				else: body.focus31=minf(100,body.get("focus31",0)+8+4*rank)
		if g.near(body.pos,14):
			g.combat._effect(s,FX[k],body.pos,.65,body.look)
			g.fx.append([body.pos+Vector2(-1,-1),.85,NAME[k]])
		return

func share(g,teacher,pupil,k):
	var a=note(g.s,teacher,k)
	var b=note(g.s,pupil,k)
	if teacher==pupil or not level(a) or b.lesson or level(b): return false
	b.lesson=1
	g.currents.road.record(g,teacher,"aid","teach_"+k)
	g.currents.road.tutor(g,teacher,pupil,k)
	g.world_dirty=true
	b.why=g.guild.tag(teacher)+"示范"+NAME[k]
	for id in [teacher,pupil]:
		if id!="player":
			g.guild.remember(g,id,"experiment59",g.guild.tag(teacher)+"向"+g.guild.tag(pupil)+"示范"+NAME[k],pupil if id==teacher else teacher,1)
	return true

# A field trial channels two known spells into the same surveyed site.
# The caller has checked the site, time, work, health and available focus.
func channel(g,row,id,k,pos):
	var s=g.s
	if id=="player":
		s.energy-=26
		s.recover_delay=1.6
		s.spell_cd=1.2
	else:
		var actor=g.guild.actor(s,id)
		actor.focus31=actor.get("focus31",100.0)-26
		actor.recover32=s.clock+1.5
		actor.cast=.45
	for key in PAIR[k]:
		g.study.practice(g,id,key)
	if g.near(pos,14): g.combat._effect(s,FX[k],pos,.8)
	if not row.has("trials"): row.trials=[]
	g.currents.road.record(g,id,"weave","test_"+k)
	row.trials.append({"who":id,"spells":PAIR[k].duplicate(),"spent":26,"at":s.clock})
	prove(g,id,k,"第%d次异象 · 现场验证"%row.n+idea(g,k))

# Only an active specialist can convert a second source of knowledge into a
# field advantage. A borrowed seal alone lacks the underlying experience.
func solo_bonus(g,id,k,method):
	var road=g.currents.road
	if method=="trace":
		return int(road.style(g.s,id)=="scout")+int(g.currents.relief.explored(g,id,k))
	if method=="spell" and road.deployed(g.s,id,"weave") and ready(g,id,k):
		var d=g.s.currents.expertise[id].skills.weave.deeds
		return int("duo_"+k in d and ("test_"+k in d or "venture" in d))
	return 0

func finish(g,e,group,method):
	var s=g.s
	var c=s.currents
	var k=e.k
	var f=c.after[k]
	var relief=g.currents.relief
	if e.has("load511"):
		f.load511=e.load511
		f.serial=c.n
	if not f.won:
		c.strain[k]=mini(3,c.strain[k]+1)
		c.book.back().follow=PROBLEM[k]+" · 未及补勘"
		if f.has("load511"): f.need511=relief.assessment(g,k,f).need
		return
	var strength=1
	var mastered=false
	var prepared=method=="trace" and g.currents.road.deployed(s,group[0],"scout")
	for id in group:
		observe(g,id,k,g.currents.site(e,true)[0]+"处置异象")
		strength+=solo_bonus(g,id,k,method)
		if method=="trace":
			g.currents.road.record(g,id,"scout","trace_"+k)
		var a=note(s,id,k)
		if method=="experiment":
			channel(g,c.book.back(),id,k,g.currents.site(e,true)[1])
		if level(a) and not mastered:
			mastered=true
			strength+=1
		if group.size()>1:
			g.currents.road.record(g,id,"aid","pair_"+k)
			for other in group:
				if other!=id: share(g,id,other,k)
	if method in ["gear","spell","pair","experiment"]: strength+=1
	# Independent bearings and spell practice help with different parts of the repair.
	if method=="pair" and group.size()==2:
		if relief.complements(g,k,group[0],group[1]):
			strength+=1
			if c.strain[k] and group.all(func(id):return g.currents.spell(g,id,k)!=""): strength+=1
	if method=="experiment":
		if relief.explored(g,group[0],k): strength+=1
		var station=relief.prior_station(g,k,e.v)
		if station!="":
			strength+=1
			g.guild.remember(g,group[0],"experiment59","对照"+station+"的旧读数，在"+g.currents.site(e,true)[0]+"实测"+NAME[k])
	if method=="gear" and s.wild.worn==LORE[k]: strength+=1
	var need=relief.assessment(g,k,f).need
	if prepared and need<4:
		f.forecast512=need
	for id in group:
		if strength+int(c.stones.get(k)=="local")>=need: break
		if id=="player" or not "tide" in s.folk[id].bag: continue
		s.folk[id].bag.erase("tide")
		c.used59+=1
		strength+=1
		g.guild.remember(g,id,"experiment59","用夜潮矿加固"+g.currents.site(e,true)[0])
	f.strength=mini(strength,4)
	f.audit=float(s.clock+64)
	f.serial=c.n
	c.book.back().follow="暂时平息 · 64秒后复查，强度%d／预计需%d"%[f.strength,need]

func reinforce(g,k):
	var s=g.s
	var f=s.currents.after.get(k,{})
	if not f.has("audit") or not f.won or s.spell_cd>0 or s.p.cast>0 or s.roll>0 or f.strength>=4 or s.clock>=f.audit or s.energy<26 or s.p.hp<=0: return false
	if not g.in_reach(g.currents.SITES[k][2+f.v][1],3) or not ready(g,"player",k): return false
	var index=s.currents.book.find_custom(func(r):return r.n==f.serial and r.k==k and r.get("v",0)==f.v)
	if index<0: return false
	var row=s.currents.book[index]
	if row.get("trials",[]).any(func(r):return r.who=="player"): return false
	f.strength=4
	observe(g,"player",k,"现场加固")
	channel(g,row,"player",k,g.currents.SITES[k][2+f.v][1])
	row.follow="旅人已加固，等待复查"
	return true

func tick(g):
	var s=g.s
	var c=s.currents
	for k in c.after:
		var f=c.after[k]
		if not f.has("audit") or s.clock<f.audit: continue
		var pressure=g.currents.relief.assessment(g,k,f)
		var need=pressure.need
		var forecast=need>f.get("forecast512",4) and f.strength<need
		f.erase("forecast512")
		if forecast: f.strength+=1
		if f.has("load511"): f.need511=need
		var ward=c.stones.get(k)=="local" and f.strength<4
		if ward: f.strength+=1
		var success=f.strength>=need
		c.checks59+=1
		if success:
			if c.strain[k]: c.repairs59+=1
			c.strain[k]=0
			if k=="dew": s.market.patch=mini(3,s.market.patch+1)
			if k=="wake" and s.sea.fund>=5 and s.sea.stock<=21:
				s.sea.fund-=5
				s.sea.shell_bank+=5
				s.sea.stock+=3
				g.sea.folk.news(s,"归灯复明，船社花5贝运回3包盐",true)
		else:
			c.strain[k]=mini(3,c.strain[k]+1)
			f.won=false
			if k=="echo" and s.reach.flow=="" and s.reach.alarm==1:
				s.reach.matures=minf(s.reach.matures,s.clock+12)
			f.until=minf(f.until,f.audit+(160 if f.has("load511") else 60))
			if k not in c.missed: c.missed.append(k)
		var line=pressure.cause+" · "+("辨迹留备 · " if forecast else "")+(g.currents.road.NAME[k]+"镇守 · " if ward else "")+(FIX[k] if success else PROBLEM[k]+" · 只暂缓")+"（强度%d／需%d）"%[f.strength,need]
		for row in c.book:
			if row.n==f.serial:
				# A delayed outcome is evidence, never an extra practice round.
				if success and need>=2 and row.get("method")=="trace" and not row.get("trials",[]) and not ward:
					for who in row.get("actors",[])+(["player"] if row.get("player",false) else []):
						var deeds=c.get("expertise",{}).get(who,{}).get("skills",{}).get("scout",{}).get("deeds",[])
						if "trace_"+k in deeds and "verify_"+k not in deeds:
							g.currents.road.record(g,who,"scout","verify_"+k,false)
				row.follow=("旅人加固 · " if row.get("follow","").begins_with("旅人已加固") else "")+line
				if row.get("player",false): g.notice.emit(line,"collect")
				for who in row.get("actors",[]): g.guild.remember(g,who,"experiment59",g.currents.TITLE[k]+"复查 · "+line)
		f.erase("audit")
		g.save_next=true
	# A strip of night moth ore is expended to bind a real wound.
	if s.clock<clock: return
	clock=s.clock+4
	for id in R.IDS:
		var f=s.folk[id]
		var a=g.guild.actor(s,id)
		if not g.currents.held(g,id) and a.hp>0 and a.hp<=g.party.max_hp(id)-12 and a.hurt<=0:
			if "tide" not in f.bag and not g.supply.buy_for_wound(g,id): continue
			f.bag.erase("tide")
			a.hp+=12
			c.used59+=1
			g.guild.remember(g,id,"experiment59","将夜潮矿磨成止血粉，恢复12生命")
			g.save_next=true

func journal(g):
	var rows=g.s.currents.book
	if not rows: return ["异象手记",["这里记录会随天气、商路变化的异象。","遗迹和信物另记在「山海寻迹」。"],[["回寻迹","trails56"]]]
	var idx=clampi(rows.size()-1-page,0,rows.size()-1)
	var row=rows[idx]
	var lines=["第%d次 · %d分 · "%[row.n,int(row.t/60)]+row.cause.left(24),row.text.left(33)]
	if row.text.length()>33: lines.append(row.text.substr(33,33))
	var follow=row.get("follow","旧记录 · 未作复查")
	lines.append(follow.left(31))
	if follow.length()>31: lines.append(follow.substr(31))
	if g.s.currents.after.get(row.k,{}).get("serial")==row.n:
		var tip=g.currents.relief.hint(g,row.k)
		if tip!="": lines.append(tip)
	var options=[]
	if idx>0: options.append(["更早","older59"])
	if idx<rows.size()-1: options.append(["较新","newer59"])
	options.append(["回寻迹","trails56"])
	return ["异象手记   /   %d · %d"%[idx+1,rows.size()],lines,options]

# One field lesson per actual joint case, charged to the traveller. A
# willing partner can explain the spell used together even if it isn't
# their starting spell. Never grant XP or a combo proof here.
func field_lesson(g,k):
	var s=g.s
	var peer=g.wild.peer(g)
	if peer=="" or s.p.hp<=0 or not g.currents.at(g,peer,s.p.pos,3): return {}
	if g.council.blocked(g,peer) or s.folk[peer].trust.get("player",0)<0 or g.enemy(s.p.pos,6)!=null: return {}
	var book=s.currents.book
	for i in range(book.size()-1,-1,-1):
		var row=book[i]
		if row.k!=k or not row.get("player",false) or row.get("actors",[])!=[peer] or row.get("method")!="pair": continue
		if row.has("lesson512"): return {}
		for teacher in [peer,"player"]:
			if not g.currents.road.deployed(s,teacher,"aid"): continue
			var student="player" if teacher==peer else peer
			for spell in PAIR[k]:
				if spell in g.study.skills(g,student) or spell not in g.study.skills(g,teacher): continue
				return {"row":row,"teacher":teacher,"student":student,"spell":spell,"peer":peer,
					"action":"lesson512_%d_%s_%s_%s"%[row.n,peer,teacher,spell]}
		return {}
	return {}

func exchange(app,id):
	var g=app.g
	var s=g.s
	if app.page!="research59" or active not in KEYS: return
	var lesson=field_lesson(g,active)
	if not lesson or lesson.action!=id:
		app.toast("需与合勘的同伴在安全处当面传习","")
		return
	if s.food<1:
		app.toast("结伴复习需一份干粮","")
		return
	var old=s.duplicate(true)
	var alternate=g.study.alternate
	if not g.study.learn(g,lesson.student,lesson.spell): return
	s.food-=1
	lesson.row.lesson512={"teacher":lesson.teacher,"spell":lesson.spell}
	g.tales.taught(g,lesson.teacher,lesson.student,lesson.spell)
	var msg=g.guild.tag(lesson.student)+"学会"+g.study.NAMES[lesson.spell]+" · 干粮−1"
	g.guild.remember(g,lesson.peer,"lesson","复习第%d次合勘 · "%lesson.row.n+msg,"player",1)
	var f=s.folk[lesson.peer]
	f.agenda+=1
	f.revision+=1
	if not g.save():
		g.s=old
		g.study.alternate=alternate
		g.guild.refresh(g)
		return
	app.toast(msg,"success")

func panel(g):
	var s=g.s
	var k=active if active in KEYS else "dew"
	var a=s.currents.lab.get("player",{}).get(k,{"seen":0,"lesson":0,"proof":0,"why":""})
	var limit=6 if g.currents.road.style(s,"player")=="weave" and g.currents.road.trained(s,"player","weave") else 5
	var lines=[idea(g,k)+" · %d秒内先后命中 · "%limit+EFFECT[k]]
	var tips="先学会两术 · 术典可查书页" if not ready(g,"player",k) else "先观察共鸣，再完成两次验证"
	if level(a)==1: tips="再观察一次，累计验证五次可精研"
	if level(a)==2: tips="可教给在身边的同行者"
	lines.append(["假设","掌握","精研"][level(a)]+" · "+tips)
	lines.append("观察 %d　验证 %d　受教 %d　·　%s"%[a.seen,a.proof,a.lesson,a.why.left(15)])
	var f=s.currents.after.get(k,{})
	var opts=[]
	for other in KEYS: opts.append([NAME[other],"lab59_"+other,int(k==other)])
	if f.has("audit") and f.strength<4:
		lines.append("到%s加固 · 需两术与26精力 · %d秒"%[g.currents.SITES[k][2+f.v][0],maxi(0,ceili(f.audit-s.clock))])
		opts.append(["现场加固","bind59"])
	elif f.has("audit"): lines.append("已充分加固 · 等待现场复查")
	else: lines.append("合勘只记观察 · 连击或现场加固才算验证")
	if f.has("audit"):
		var pressure=g.currents.relief.assessment(g,k,f)
		lines.append(pressure.cause+" · 强度%d／预计需%d"%[f.strength,pressure.need]+("，镇守另加一" if s.currents.stones.get(k)=="local" and f.strength<4 else ""))
		if f.has("forecast512"): lines.append("辨迹留备 · 若需求升至%d层以上，可挡一次新增压力"%f.forecast512)
	elif g.currents.relief.active(g,k): lines.append(g.currents.relief.hint(g,k))
	var peer=g.wild.peer(g)
	var lesson=field_lesson(g,k)
	if lesson:
		var label=("学" if lesson.student=="player" else "教")+g.study.NAMES[lesson.spell]+" · 1粮"
		opts.append([label,lesson.action])
		lines[1]="第%d次合勘 · 可与%s复习一术，旅人出一粮"%[lesson.row.n,g.guild.tag(peer)]
	if peer!="": opts.append(["与"+g.guild.tag(peer)+"传习","teach59"])
	if opts.size()<6: opts.append(["异象手记","history58"])
	return ["术理研习   /   "+NAME[k],lines,opts]

func obstacle(g,k,transfer):
	var s=g.s
	if transfer:
		var peer=g.wild.peer(g)
		if peer=="" or not g.currents.at(g,peer,s.p.pos,3): return "走到同伴身边再传习"
		if g.council.blocked(g,peer) or s.folk[peer].trust.get("player",0)<0: return "同伴暂不愿传习"
		var left=s.currents.lab.get("player",{}).get(k,{})
		var right=s.currents.lab.get(peer,{}).get(k,{})
		var taught=left and level(left)>0
		var other=right and level(right)>0
		if not taught and not other: return "两人都还在摸索 · 先观察，再验证两次"
		return "已学过这门术理 · 试试亲手验证"
	var field=g.s.currents.after.get(k,{})
	if not field.has("audit") or s.clock>=field.audit: return "复查已结束 · 翻看手记里的余迹"
	if field.strength>=4:
		var done=s.currents.book.any(func(r):return r.n==field.serial and r.get("trials",[]).any(func(t):return t.who=="player"))
		return "本轮已验证过 · 等待复查" if done else "已充分加固 · 等待现场复查"
	if not g.in_reach(g.currents.SITES[k][2+field.v][1],3): return "回到"+g.currents.SITES[k][2+field.v][0]+"的光圈内"
	for key in PAIR[k]:
		if key not in g.study.skills(g,"player"): return "加固还缺"+g.study.NAMES[key]+" · 在术典查找学法"
	if s.energy<26: return "加固需要26精力"
	if s.spell_cd>0 or s.p.cast>0 or s.roll>0: return "等法术冷却后再试"
	return "本轮已验证过 · 等待复查"

func action(app,id):
	var g=app.g
	if id.begins_with("lesson512_"):
		exchange(app,id)
		return true
	if id=="history58": page=0
	if id in ["older59","newer59"] and app.page=="history58":
		page=maxi(0,page+(1 if id=="older59" else -1))
		app.show_page("history58")
		return true
	if id.begins_with("lab59_") and id.substr(6) in KEYS:
		active=id.substr(6)
		app.show_page("research59")
		return true
	if id not in ["teach59","bind59"] or app.page!="research59" or active not in KEYS: return false
	var before=g.s.duplicate(true)
	var ok=false
	if id=="bind59":
		ok=reinforce(g,active)
	else:
		var peer=g.wild.peer(g)
		if g.s.p.hp>0 and peer!="" and g.currents.at(g,peer,g.s.p.pos,3) and g.s.folk[peer].trust.get("player",0)>=0 and not g.council.blocked(g,peer):
			ok=share(g,"player",peer,active) or share(g,peer,"player",active)
	if not ok:
		g.s=before
		app.toast(obstacle(g,active,id=="teach59"),"")
	elif not g.save(): g.s=before
	else: app.toast("已记录 · "+NAME[active],"success")
	return true
