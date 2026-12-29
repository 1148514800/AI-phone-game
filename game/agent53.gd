extends RefCounted
# Capabilities, never rewards or coordinates, cross the language boundary.
const Goals=preload("res://goals54.gd")
const R=preload("res://registry.gd")
const C=preload("res://coast.gd")
const SITE={"practice":"loom","labor":"port","north":"second","south":"first","copy":"cache","study":"loom","salt":"pool","sell":"trade","rest":"well","feed":"well","consult":"port","observe":"port"}
const TOOLS={"practice":"带两种拓印到祭织屋练退潮，需已掌握退潮且有1体力，熟练度加1","labor":"在码头搬货挣1贝，需1体力、库存及周转金，冷却90秒","north":"拓北灯刻度，耗1体力","south":"拓南灯灯芯，耗1体力","copy":"取书房织谱，耗1体力","study":"在祭织屋研究，需至少两种拓印","salt":"采月盐，需空手，耗1体力","sell":"去盐栈售盐，需持盐且有周转金","rest":"米汤摊恢复至4体力","feed":"在米汤摊为缺粮户送餐，需1盐贝","consult":"邀请另一位岛民共勘，仅限末步","observe":"去渡口调查盐栈库存与天气"}
const CLUES={"north":"双潮刻度","south":"空心灯芯","copy":"盐封织谱"}
const LABEL={"practice":"演练退潮","labor":"码头搬货","north":"拓北灯","south":"拓南灯","copy":"取织谱","study":"研潮纹","salt":"采盐","sell":"运盐","rest":"休息","feed":"助织户","consult":"约共勘","observe":"访渡口"}
const MAX_STEPS=5

static func init(g):
	for id in g.s.folk:
		var f=g.s.folk[id]
		Goals.init(f)
		if not f.has("mind"):
			f.mind={"version":0,"goal":"","mode":"","todo":[],"past":[],"failed":0,"completed":0,
				"blocked":0.0,"last":"","step_at":0.0,"offers":0,"invited":0.0,"outing":"","trail":"",
				"attempts":0,"lessons":{},"cloud_errors":0,"retry_at":0.0,"started":0,"source":"","confirmed":false,"heard":{}}

static func valid(f):
	if f.has("arc") and not Goals.valid(f.arc): return false
	if not f.has("mind"): return not f.has("arc")
	var m=f.mind
	if not m is Dictionary or m.get("mode") not in ["","shore","guild"]: return false
	for k in ["version","failed","completed","attempts","offers","cloud_errors","started"]:
		if not m.get(k) is int or m[k]<0: return false
	for k in ["step_at","blocked","retry_at","invited"]:
		if not m.get(k) is float or not is_finite(m[k]): return false
	for k in ["goal","last","outing","trail","source"]:
		if not m.get(k) is String or m[k].length()>120: return false
	if not m.get("confirmed") is bool or not m.get("heard") is Dictionary: return false
	for clue in m.heard:
		if not clue in CLUES.values() or not m.heard[clue] in R.ISLAND or not clue in f.get("shore",{}).get("clues",[]): return false
	if not m.get("todo") is Array or m.todo.size()>MAX_STEPS or not m.get("past") is Array or m.past.size()>6: return false
	if not m.get("lessons") is Dictionary or not m.past.all(func(x):return x is String and x.length()<=120): return false
	for k in m.lessons:
		if not k in TOOLS or not m.lessons[k] is int or m.lessons[k]<0: return false
	for k in m.todo:
		if not k is String or k.length()>32 or m.todo.count(k)>1: return false
	if m.outing not in ["","cache","first","second"] or m.trail not in ["","cache","first","second"]: return false
	if m.mode=="shore":
		if not f.get("shore") is Dictionary or f.shore.get("aim")!="compose" or not m.todo or not m.todo.all(func(k):return k in SITE): return false
		if SITE[m.todo[0]]!=f.shore.get("dest"): return false
	elif f.has("shore") and (not f.shore is Dictionary or f.shore.get("aim")=="compose" or m.mode=="guild"): return false
	if m.mode!="" and (m.goal.length()<2 or m.goal.length()>64 or m.version==0): return false
	return m.mode!="" or m.todo.is_empty()

static func recall(f,line=""):
	var memory=preload("res://memory575.gd")
	var rows=[]
	for i in f.mem.size():
		var e=f.mem[i]
		var topic=memory.score(e,line)
		var rank=e.weight+topic
		if i>=f.mem.size()-4: rank+=3
		if e.source=="传闻" or e.source=="未来计划": rank-=3
		rows.append([rank,e,topic])
	var result=[]
	for e in memory.select(rows,line,4):
		var peer=R.CAST.get(e.peer,"旅人" if e.peer=="player" else "")
		if peer!="" and peer not in e.result: peer="·"+peer
		else: peer=""
		result.append("%ds %s%s · %s"%[e.time,e.source,peer,e.result.left(58)])
	return result

static func tools(g,id):
	var out=TOOLS.duplicate()
	var f=g.s.folk[id]
	if g.s.clock<f.arc.wage or g.s.sea.stock<1 or g.s.sea.shell_bank<1: out.erase("labor")
	if "tide" in f.study.skills: out.erase("study")
	if not "tide" in f.study.skills or f.study.xp.get("tide",0)>=g.study.NEED: out.erase("practice")
	for k in CLUES:
		if CLUES[k] in f.shore.clues and not CLUES[k] in f.mind.heard: out.erase(k)
	if g.council.Intents.peer(g,id)=="" or g.s.folk[id].shore.until>g.s.clock: out.erase("consult")
	return out

static func context(g,id,kind,data,enhanced=false):
	if data.is_empty() or kind=="chat": return data
	var f=g.s.folk[id]
	var m=f.mind
	if g.s.clock<m.retry_at or m.mode!="": return data
	var actions={}
	var state={"agent53":true,"version":m.version,"经历复盘":m.past.slice(-3),"价值":R.VALUES[id],
		"关系":f.trust.duplicate(),"生命":g.guild.actor(g.s,id).hp,"长期方向":g.council.vocation.focus(g,id),
		"行粮":f.rations,"法术":f.study.skills.map(func(k):return g.study.NAMES[k])}
	if kind=="field" and data.status.get("shore",false) and f.shore.offer=="" and f.shore.partner=="":
		var a=f.shore
		var c=g.s.sea
		actions=tools(g,id) if enhanced else TOOLS.duplicate()
		if not enhanced:
			actions.erase("labor")
			actions.erase("practice")
			if not "consult" in tools(g,id): actions.erase("consult")
		state.merge({"shore":true,"所在":g.map.area(f.actor.pos),"体力":a.effort,"拓印":a.clues.duplicate(),"职业":a.job,
			"随身盐":a.salt,"盐贝":f.shells,"盐栈库存":c.stock,"周转金":c.shell_bank,
			"天气":g.sea.Folk.WEATHER[g.sea.Folk.weather(g.s)],"缺粮户":c.homes.filter(func(h):return h.store<3).size()})
		if m.heard: state["其中为转述，待实地核对"]=m.heard.duplicate()
		if g.s.clock-c.news_at<42: state["潮报（传闻）"]=c.headline
	elif kind=="plan" and not f.has("shore"):
		var opts=g.guild.options(g,id)
		for k in opts:
			if data.options.has(k) and actions.size()<10: actions[k]=opts[k]
		state.merge({"所在":g.map.area(g.guild.actor(g.s,id).pos),"铜钱":f.coin,"药草":g.s.market.herbs,"足迹":f.known.slice(-5)})
	else: return data
	if not actions: return data
	state.tools=actions
	if enhanced:
		Goals.sense(g,id,state)
		if not state.metrics: return data
	return {"name":R.CAST[id],"goal":R.PEOPLE[id][2],"traits":R.PEOPLE[id][3],"status":state,
		"options":{"compose":"自主规划"},"revision":data.revision,"memories":recall(f)}

static func feasible(g,id,steps):
	if not steps is Array or steps.is_empty() or steps.size()>MAX_STEPS: return false
	var f=g.s.folk[id]
	var a=f.shore
	var salt=a.salt
	var funds=f.shells
	var bank=g.s.sea.shell_bank
	var stamina=a.effort
	var clues=a.clues.duplicate()
	for k in steps:
		if not k is String or not k in TOOLS or steps.count(k)!=1: return false
		if k=="rest":
			stamina=4
			bank+=int(funds>0)
			funds=maxi(0,funds-1)
		if k=="labor":
			if g.s.clock<f.arc.wage or g.s.sea.stock<1 or bank<1 or stamina<=0: return false
			bank-=1
			funds+=1
			stamina-=1
		if k=="salt":
			if salt>0: return false
			salt=2 if g.s.reach.flow!="" or g.s.sea.ending=="fleet" or R.VALUES[id].trade>=8 else 1
		if k in CLUES or k=="salt":
			if stamina<=0: return false
			stamina-=1
		if k in CLUES and CLUES[k] not in clues: clues.append(CLUES[k])
		if k=="study" and clues.size()<2: return false
		if k=="practice":
			if not "tide" in f.study.skills or f.study.xp.get("tide",0)>=g.study.NEED or stamina<=0 or clues.size()<2: return false
			stamina-=1
		if k=="sell":
			var pay=salt+int(g.sea.Folk.weather(g.s)==3)
			if salt<=0 or bank<pay: return false
			funds+=pay
			bank-=pay
			if g.s.sea.crew.find(id) in g.s.sea.club and funds>12: funds-=4
			salt=0
		if k=="feed":
			if funds<=0 or not g.s.sea.homes.any(func(h):return h.store<6): return false
			funds-=1
			bank+=1
			stamina=4
		if k=="consult" and (a.until>g.s.clock or steps.back()!=k or g.council.Intents.peer(g,id)==""): return false
	return true

static func trace(f,line):
	var m=f.mind
	m.past.append(line.left(120))
	if m.past.size()>6: m.past.pop_front()

static func describe(g,id,steps):
	return " → ".join(steps.map(func(k):return LABEL.get(k,g.guild.ROUTES.get(k,k))))

static func begin(g,id,goal,steps,source,contract={}):
	var f=g.s.folk[id]
	var m=f.mind
	if m.mode!="" or g.s.clock<m.blocked or not goal is String or goal.strip_edges().length()<2 or goal.length()>64: return false
	if not steps is Array or (not steps and not contract) or steps.size()>MAX_STEPS: return false
	var island=f.has("shore")
	if island:
		if not g.People.on_duty(g,id,true) or g.s.clock>=f.at or f.shore.aim!="" or f.shore.offer!="" or f.shore.partner!="" or (steps and not feasible(g,id,steps)): return false
	else:
		var c=g.guild.context(g,id)
		if c.is_empty(): return false
		for k in steps:
			if not k is String or k not in c.options or steps.count(k)>1: return false
	var old=g.s.duplicate(true) if source!="本地" or not island else {}
	if island and contract:
		var available=tools(g,id)
		if not steps.all(func(k):return k in available): return false
	if not Goals.start(g,id,goal,steps,source,contract): return false
	if steps.is_empty():
		g.guild.pending.erase(id)
		m.version+=1
		f.revision+=1
		g.guild.remember(g,id,"review",f.arc.log.back())
		g.council.log_choice(g,id,"field" if island else "plan","compose",source,f.arc.log.back())
		if not g.save():
			g.s=old
			g.guild.refresh(g)
			return false
		g.council.broadcast(g,id,"field" if island else "plan","compose",source,f.arc.log.back())
		return true
	var line="我打算"+describe(g,id,steps)+"。"
	if contract and source=="云端" and f.arc.reason.length()+line.length()<=74:
		line+="考量 · "+f.arc.reason
	g.guild.pending.erase(id)
	m.version+=1
	m.todo=steps.duplicate()
	m.goal=goal
	m.source=source
	m.started+=1
	m.mode="shore" if island else "guild"
	m.step_at=g.s.clock
	m.confirmed=false
	m.cloud_errors=0
	if island:
		var a=f.shore
		a.dest=SITE[m.todo.front()]
		a.aim="compose"
		a.steps=[]
		a.why=goal
		a.wait=g.s.clock+.45
		a.plans+=1
		f.revision+=1
		f.agenda+=1
	else:
		var k=m.todo.pop_front()
		if not g.guild.accept(g,id,k,line,source,false):
			g.s=old
			g.guild.refresh(g)
			return false
		m.last=k
	g.guild.remember(g,id,"purpose",goal+" · "+line)
	if source!="本地":
		g.council.log_choice(g,id,"field" if island else "plan","compose",source,line)
		if not g.save():
			g.s=old
			g.guild.refresh(g)
			return false
		g.council.broadcast(g,id,"field" if island else "plan","compose",source,line)
	else: g.world_dirty=true
	return true

static func finish(g,id,error=""):
	var f=g.s.folk[id]
	var m=f.mind
	if m.mode=="": return
	if m.mode=="shore" and f.shore.aim=="compose":
		f.shore.aim=""
		f.shore.steps=[]
		f.shore.review=g.s.clock
		f.shore.wait=g.s.clock+2.2
	m.mode=""
	m.todo=[]
	m.version+=1
	f.revision+=1
	var line="心愿 "+m.goal.left(34)
	if error!="":
		m.failed+=1
		m.attempts=mini(3,m.attempts+1)
		m.blocked=g.s.clock+(55.0 if m.attempts>=2 else 1.0)
		line+=" · 改道，"+error
	else:
		m.completed+=1
		m.attempts=0
		line+=" · 行程结束"
	if f.arc.state=="active" or (f.arc.state in Goals.OPEN and Goals.value(g,id,f.arc.metric)>=f.arc.target):
		Goals.check(g,id,error)
		line+=" · "+Goals.summary(g,id)
	trace(f,line)
	g.guild.remember(g,id,"replan" if error!="" else "review",line)
	g.world_dirty=true

static func delivered(g,f):
	# A courier or team can replace f.mission during rest. Record the actual
	# successful handoff now while the corresponding job is still present.
	var m=f.mind
	if m.mode!="guild" or m.confirmed or f.mission!=m.last or not f.jobs: return
	var receipt={"remedy":"remedy","sleep":"sleep","supplies":"cook"}.get(m.last,"east_home" if m.last in g.guild.roam.MISSIONS else "report")
	if f.jobs[0]!=receipt: return
	m.confirmed=true
	trace(f,"已完成"+g.guild.LABEL.get(m.last,m.last)+" · "+str(f.trips)+"次返程")

static func resume_guild(g,id):
	var f=g.s.folk[id]
	var m=f.mind
	if m.mode!="guild": return false
	if not m.confirmed:
		finish(g,id,"上一站未能完成")
		return false
	if m.todo.is_empty():
		finish(g,id)
		return false
	var k=m.todo.front()
	if not g.guild.context(g,id).get("options",{}).has(k) or not g.guild.accept(g,id,k,m.goal,m.source,false):
		finish(g,id,"下一站条件已改变")
		return false
	m.last=m.todo.pop_front()
	m.confirmed=false
	m.step_at=g.s.clock
	m.version+=1
	return true

# Forward construction using current needs. A delivery can finance a meal or
# investigation. New information invalidates the suffix, never the receipts.
static func local(g,id):
	var s=g.s
	var f=s.folk[id]
	var a=f.shore
	var m=f.mind
	var v=R.VALUES[id]
	var seq=[]
	var clues=a.clues.duplicate()
	var energy=a.effort
	var income=f.shells
	var salt=a.salt
	var needs=s.sea.homes.any(func(h):return h.store<3)
	var aims={"salt":"给盐栈补货","sell":"把盐换成生活费","feed":"让缺粮的织户有饭吃","study":"复原退潮术","copy":"找回失落的织谱","north":"研究北灯","south":"研究南灯","rest":"补充体力","observe":"探听行情","consult":"找人一起查灯"}
	aims.labor="挣一贝渡船钱"
	aims.practice="练熟退潮术"
	var goal=""
	for i in 4:
		var scores={"observe":2}
		if energy<=0 or (i==0 and f.actor.hp<40): scores.rest=65
		if salt>0 and s.sea.shell_bank>=salt+1: scores.sell=52
		if energy>0:
			if salt==0 and not seq.has("sell") and s.sea.shell_bank>=3:
				scores.salt=v.trade*2+int(s.sea.stock<5)*7+int(income==0)*22
			for k in CLUES:
				if CLUES[k] in clues and not m.heard.has(CLUES[k]): continue
				scores[k]=(v.explore*2 if k=="copy" else v.study*2)+int(CLUES[k] not in clues)*13
				if CLUES[k] in clues: scores[k]-=8
				if m.heard.has(CLUES[k]): scores[k]+=10+int(v.explore>=8)*5
				if "tide" not in f.study.skills and energy<3 and g.sea.Folk.weather(s)==2: scores[k]-=26
		if income>0 and needs and (v.care>=8 or income>=3):
			scores.feed=v.care*2+int(v.care>=8)*9
		if income==0 and energy>0 and s.sea.stock>0 and s.sea.shell_bank>0 and s.clock>=f.arc.wage:
			scores.labor=v.care*3+int(energy==1)*15
		if clues.size()>=2 and not "tide" in f.study.skills: scores.study=v.study*2+int(not "tide" in f.study.skills)*16
		if energy>0 and clues.size()>=2 and "tide" in f.study.skills and f.study.xp.get("tide",0)<g.study.NEED:
			scores.practice=v.study*2+int("tide" in f.study.notes)*4
		if s.clock>=a.until and g.council.Intents.peer(g,id)!="": scores.consult=v.study+v.explore+f.trust.values().count(3)
		var goal_tools={"venture":["copy","north","south"],"mentor":["consult","practice","study"],"lead":["consult"],"care":["feed","labor"],"trade":["salt","sell"],"research":["north","south","practice","study"]}
		var intent=s.annals.people[id]
		for k in scores:
			if intent.epoch and k in goal_tools[intent.role]: scores[k]+=6
			scores[k]-=mini(9,m.lessons.get(k,0))
			if k==m.last: scores[k]-=7
			if m.attempts and k==m.last: scores[k]-=22
		for k in seq: scores.erase(k)
		if scores.is_empty(): break
		var key=str(g.council.Intents.favorite(scores))
		if i>0 and scores[key]<10: break
		if not feasible(g,id,seq+[key]): break
		seq.append(key)
		if goal=="" or goal==aims.rest or goal==aims.salt and key=="sell" or key=="feed" and v.care>=8 or key=="study" and v.study>=8: goal=aims[key]
		if key=="consult" or key=="observe": break
		if key=="rest":
			energy=4
			income=maxi(0,income-1)
		if key in CLUES or key in ["salt","practice"]: energy-=1
		if key in CLUES and CLUES[key] not in clues: clues.append(CLUES[key])
		if key=="labor":
			income+=1
			energy-=1
		if key=="salt": salt=1
		if key=="sell":
			income+=salt
			salt=0
		if key=="feed": income-=1
	return {"goal":goal,"steps":seq}

static func progress(g,id,elapsed):
	var s=g.s
	var f=s.folk[id]
	var m=f.mind
	var a=f.shore
	var k=m.todo.front()
	if s.clock-m.step_at>55 or (f.actor.hp<32 and k!="rest"):
		finish(g,id,"路线中断或负伤，先休整")
		return
	if k in CLUES and s.sea.spawn and f.actor.pos.y<=106 and g.guild.battle(g,id,elapsed): return
	if not g.sea.folk.step(g,f,elapsed): return
	if not feasible(g,id,[k]):
		m.last=k
		var cause={"feed":"需要一贝且织户有余位","sell":"须有货且盐栈付得起","salt":"须空手并留有体力","labor":"须有余力、货物和工钱，且未在轮休","consult":"同伴不再空闲"}.get(k,"条件已变化")
		finish(g,id,"%s受阻，%s。余%d贝、盐%d包、体力%d"%[LABEL[k],cause,f.shells,a.salt,a.effort])
		return
	var had=f.shells
	var stock=0
	if k=="feed":
		for h in s.sea.homes: stock+=h.store
	var detail=LABEL[k]
	if k=="observe":
		detail="渡口查到余盐%d包，%s"%[s.sea.stock,g.sea.Folk.WEATHER[g.sea.Folk.weather(s)]]
	if k=="consult":
		if f.arc.invitee!="" and f.arc.invitee!=g.council.Intents.peer(g,id):
			finish(g,id,"原来约的人已另有安排")
			return
		var sent=g.council.Intents.change(g,id,"tandem","找熟悉潮纹的同伴互校")
		if sent:
			m.last=k
			m.lessons[k]=m.lessons.get(k,0)+1
			trace(f,"已邀"+R.CAST[a.partner]+"，等候回应")
		finish(g,id,"" if sent else "没有找到空闲的同伴")
		return
	if k=="practice":
		var xp=f.study.xp.get("tide",0)
		g.study.practice(g,id,"tide")
		if f.study.xp.get("tide",0)<=xp:
			finish(g,id,"退潮演练没有新进展")
			return
		a.effort-=1
		detail="退潮熟练度 %d/%d"%[xp+1,g.study.NEED]
		g.guild.remember(g,id,"practice",detail)
	if k=="labor":
		s.sea.shell_bank-=1
		f.shells+=1
		a.effort-=1
		f.arc.wage=s.clock+90.0
		g.guild.remember(g,id,"wage","搬运月盐，码头支付一贝")
	g.sea.folk.arrive(g,id,k)
	if k=="observe": Goals.count(f,"survey")
	if m.mode!="shore": return
	if k=="feed":
		for h in s.sea.homes: stock-=h.store
		if stock>=0 or f.shells!=had-1:
			finish(g,id,"没有送达织户")
			return
	if k=="sell":
		if a.salt or f.shells<=had and s.sea.crew.find(id) not in s.sea.club:
			finish(g,id,"未收到货款")
			return
		detail="运盐后持有%d贝"%f.shells
	if k=="salt" and not a.salt or k=="study" and not "tide" in f.study.skills or k in CLUES and not CLUES[k] in a.clues:
		finish(g,id,"未能验证"+detail)
		return
	m.lessons[k]=m.lessons.get(k,0)+1
	m.last=m.todo.pop_front()
	m.step_at=s.clock
	m.version+=1
	f.revision+=1
	trace(f,detail+" · 体力%d，盐%d包，%d贝"%[a.effort,a.salt,f.shells])
	for peer in s.sea.crew:
		if peer!=id: g.sea.folk.meet(g,id,peer)
	if m.todo: a.dest=SITE[m.todo[0]]
	else: finish(g,id)
	if k in ["labor","sell","feed"]: g.save_next=true
	else: g.world_dirty=true

static func career(f,id):
	var v=R.VALUES[id]
	var n=f.mind.lessons
	# Supply runs repeat forever, while a rubbing can only be verified once.
	# Compare breadth, partners and skill mastery, cap routine practice.
	var p=f.arc.proof
	var field=f.shore.clues.size()-f.mind.heard.size()
	var scores={"领航员":v.explore+field+mini(5,p.get("expedition",0)*2+p.get("joint",0)),
		"盐栈掌柜":v.trade+mini(7,p.get("sale",0))+mini(3,n.get("labor",0)),
		"教习":v.study+mini(3,f.study.xp.get("tide",0))+mini(4,p.get("teach",0)*2+n.get("study",0)),
		"守灯师":v.care+mini(7,p.get("relief",0))+mini(2,p.get("joint",0))}
	if f.shells<=1: scores["盐栈掌柜"]+=2
	if "tide" in f.study.skills and "tide" in f.study.notes: scores["教习"]+=2
	var best=f.shore.job
	for role in scores:
		if scores[role]>scores.get(best,-1)+int(best in scores): best=role
	return best

static func invitation(g,id):
	var f=g.s.folk[id]
	var m=f.mind
	if not g.guild.can_join(g,id) or not g.People.on_duty(g,id): return false
	if f.trust.get("player",0)<0 or f.shore.partner!="" or f.shore.offer!="" or f.actor.hp<45: return false
	if m.outing!="" and m.invited>g.s.clock and m.outing==f.shore.dest: return true
	return false

static func encounter(g,id):
	var f=g.s.folk[id]
	var m=f.mind
	if m.trail!="":
		if g.party.id(g)!=id:
			if g.s.sea.pin==m.trail: g.s.sea.pin=""
			m.trail=""
		elif g.party.together(g,4) and g.in_reach(C.at(m.trail),2.5) and g.enemy(g.s.p.pos,4)==null:
			var clue=g.council.Intents.CLUE[m.trail]
			if m.heard.erase(clue):
				f.xp+=1
			if not clue in f.shore.clues:
				f.shore.clues.append(clue)
				f.xp+=1
			if not g.s.sea.known.has(clue): g.s.sea.known[clue]=g.s.sea.crew.find(id)
			g.guild.remember(g,id,"expedition","和旅人实地核对"+clue,"player",1)
			if f.arc.metric=="field" and f.arc.state in Goals.OPEN and Goals.value(g,id,"field")>=f.arc.target:
				Goals.check(g,id)
			g.sea.folk.news(g.s,g.guild.tag(id)+"与旅人补录"+clue,true)
			g.notice.emit("共同发现 · "+clue+"，已写入潮汐志","seal")
			if g.s.sea.pin==m.trail: g.s.sea.pin=""
			m.trail=""
			g.save_next=true
		return
	if g.s.clock<m.invited or not g.People.on_duty(g,id) or g.party.id(g)!="" or not g.in_reach(f.actor.pos,3.2): return
	if not g.guild.can_join(g,id) or f.shore.effort<=0 or f.shore.partner!="" or f.shore.offer!="" or f.trust.get("player",0)<0 or f.actor.hp<45: return
	var target=f.shore.dest
	if target not in ["cache","first","second"] or (g.council.Intents.CLUE[target] in f.shore.clues and not g.council.Intents.CLUE[target] in m.heard): return
	m.outing=target
	m.invited=g.s.clock+18
	m.offers+=1
	g.Social.start(g,"outing/"+id,"同行",[id,"player"],g.guild.tag(id)+"邀旅人一同查访"+C.SITES[target][1],18.0)
	f.shore.wait=maxf(f.shore.wait,g.s.clock+5)
	g.guild.announce(g,id,"我要去"+C.SITES[target][1]+"拓印，能和我同行吗？")
	g.notice.emit(g.guild.tag(id)+"邀你去"+C.SITES[target][1]+" · 靠近交谈","click")

static func answer(g,id,yes):
	if not invitation(g,id): return false
	var f=g.s.folk[id]
	var m=f.mind
	var before=g.s.duplicate(true)
	if yes:
		if not g.guild.join(g,id,0.0,true): return false
		m.trail=m.outing
		f.shore.ready=0.0
		g.s.sea.pin=m.trail
		g.s.navigation="sea"
	var thread=g.Social.page(g,"outing/"+id)
	if yes and thread:
		g.Social.add(g,thread,"旅人接受，按海图出发","pledged","player")
		thread.until=g.s.clock+300
	elif thread: g.Social.outcome(g,thread,"refused","旅人没有同行，自己去查访")
	g.guild.remember(g,id,"help","旅人答应一同查访"+C.SITES[m.outing][1] if yes else "旅人这次没空，改为独自调查","player")
	m.outing=""
	m.invited=g.s.clock+80
	f.shore.wait=g.s.clock+1.0
	if g.save():
		g.notice.emit("已结伴，沿海图标记前进" if yes else "我先走一步，路上见。","click")
		return true
	g.s=before
	g.guild.refresh(g)
	return false
