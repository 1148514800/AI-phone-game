extends RefCounted
const R=preload("res://registry.gd")
const C=preload("res://coast.gd")
const LABEL={"recover":"先去米汤摊补给","salvage":"拓印沉书礁织谱","lamps":"比对双灯，回屋研究","freight":"采盐后运往盐栈","relief":"为渡口织户筹粮","tutor":"在祭织屋教授退潮","tandem":"邀同行者共同勘灯","agree":"应约同行勘灯","reserve":"婉拒，保留原计划","sail_with":"与旅人组队护航","ration":"卖旅人一份行粮","suggest":"提议同去书房"}
const ROUTES={"salvage":["cache","loom"],"lamps":["first","second","loom"],"freight":["pool","trade","port"],"relief":["pool","trade","well","port"],"recover":["well","port"],"tutor":["loom","port"]}
const CLUE={"first":"空心灯芯","second":"双潮刻度","cache":"盐封织谱"}
static func recall(a,text):
	a.past.append(text.left(84))
	if a.past.size()>6: a.past.pop_front()

static func peer(g,id):
	var f=g.s.folk[id]
	var best=""
	var rank=-100
	for k in R.ISLAND:
		if k==id or not g.People.on_duty(g,k): continue
		var other=g.s.folk[k]
		var b=other.shore
		if b.partner!="" or b.offer!="" or b.effort<=0 or other.actor.hp<38: continue
		var value=f.trust.get(k,0)*2+int(("tide" in f.study.skills)!=("tide" in other.study.skills))*4-int(other.actor.pos.distance_to(f.actor.pos)/12)
		if value>rank:
			best=k
			rank=value
	return best

static func rank(g,id):
	var s=g.s
	var f=s.folk[id]
	var a=f.shore
	var v=R.VALUES[id]
	var fog=g.sea.Folk.weather(s)==2
	if a.offer!="":
		var friend=f.trust.get(a.offer,0)
		return {"agree":v.study+v.explore+friend*3,"reserve":v.trade+int(a.salt>0)*9+int(a.effort<2)*9}
	if a.effort<=0 or f.actor.hp<38: return {"recover":100}
	var need=int(s.sea.stock<5)*4+int(g.sea.Folk.weather(s)==3)*6
	var caution=9 if fog and "tide" not in f.study.skills else 0
	var scores={"salvage":v.explore*3+int("盐封织谱" not in a.clues)*5-caution,
		"lamps":v.study*3+int("tide" not in f.study.skills)*5-caution,
		"freight":v.trade*3+need+int(f.shells<2)*10+int(a.salt>0)*14,
		"relief":v.care*3+need+int(s.camp_stock<2)*4}
	if "tide" in f.study.skills and s.sea.crew.any(func(k):return "tide" not in s.folk[k].study.skills): scores["tutor"]=v.study*2+v.care+9
	if a.plans>0 and a.partner=="" and s.clock>=a.until and peer(g,id)!="": scores["tandem"]=v.study+v.explore+18+int(fog)*6
	for line in a.past.slice(-3):
		var k=line.get_slice(" ",0)
		if k in scores: scores[k]-=13 if "改道" in line else 6
	if "盐封织谱" in a.clues: scores.salvage-=6
	return scores

static func favorite(scores):
	var answer=scores.keys()[0]
	for k in scores:
		if scores[k]>scores[answer]: answer=k
	return answer

static func reason(g,id,choice):
	var a=g.s.folk[id].shore
	var cause={"freight":"盐栈余货%d，手头%d贝"%[g.s.sea.stock,g.s.folk[id].shells],"relief":"十二户要开饭，火塘余粮%d"%g.s.camp_stock,
		"lamps":"还需比对灯芯和刻度","salvage":"循着母亲的旧帆找织谱" if id=="xiu" else "书房还留有旧航记","tutor":"有人还不懂潮纹","recover":"体力不足，先缓一缓",
		"tandem":"两个人能互校刻度","agree":"愿意交换手里的拓印","reserve":"手边的事还没做完"}
	return cause.get(choice,a.job)

static func set_route(g,id,choice,why):
	var f=g.s.folk[id]
	var a=f.shore
	a.aim=str(choice)
	a.why=why
	a.steps=ROUTES[choice].duplicate()
	if a.salt>0 and a.steps.front()=="pool": a.steps.pop_front()
	a.dest=a.steps.pop_front()
	a.plans+=1
	a.wait=g.s.clock+1.0
	a.review=g.s.clock+65.0
	f.revision+=1
	g.guild.remember(g,id,"purpose",LABEL[choice]+" · "+why)

static func change(g,id,choice,why):
	var s=g.s
	var f=s.folk[id]
	var a=f.shore
	if choice=="tandem":
		var target=peer(g,id)
		if target=="": return false
		var b=s.folk[target].shore
		a.partner=target
		a.until=s.clock+24.0
		b.offer=id
		b.review=s.clock
		b.offers+=1
		g.guild.remember(g,id,"offer","邀请"+R.CAST[target]+"对照潮灯",target)
		g.sea.folk.news(s,R.CAST[id]+"邀"+R.CAST[target]+"一同勘灯")
		set_route(g,id,"lamps",why)
	elif choice in ["agree","reserve"]:
		var other=a.offer
		if other=="" or not g.People.on_duty(g,other): return false
		var b=s.folk[other].shore
		if b.partner!=id or b.until<s.clock: return false
		a.offer=""
		if choice=="agree":
			a.partner=other
			a.until=s.clock+70.0
			b.until=a.until
			set_route(g,id,"lamps",why)
			set_route(g,other,"lamps","与"+R.CAST[id]+"核对双灯")
			g.guild.remember(g,id,"pact","接下共同勘灯的约定",other,1)
			g.guild.remember(g,other,"pact",R.CAST[id]+"答应共勘",id,1)
			g.sea.folk.news(s,R.CAST[id]+"答应与"+R.CAST[other]+"合校潮灯",true)
		else:
			b.partner=""
			a.until=s.clock+60.0
			a.review=s.clock+40.0
			g.guild.remember(g,other,"pass",R.CAST[id]+"另有安排，改为独行",id)
			g.guild.remember(g,id,"pass",why,other)
	else:
		if choice not in ROUTES: return false
		set_route(g,id,choice,why)
	return true

static func fail(g,id,line):
	var f=g.s.folk[id]
	var a=f.shore
	recall(a,a.aim+" 改道 · "+line)
	a.fails+=1
	a.partner=""
	a.until=g.s.clock+36.0
	g.guild.remember(g,id,"replan",line+"，先补给再商量")
	a.aim=""
	a.steps=[]
	set_route(g,id,"recover",line)


static func field(g,id):
	if id not in R.ISLAND or not g.People.on_duty(g,id,true): return false
	var a=g.s.folk[id].shore
	return g.s.clock>=a.review and (a.offer!="" or a.aim=="") and g.s.clock<g.s.folk[id].at

static func chat(g,id):
	return id in R.ISLAND and g.s.p.pos.x>=122 and g.in_reach(g.s.folk[id].actor.pos,3.2) and (g.People.on_duty(g,id,true) or g.party.id(g)==id)

static func context(g,id,kind,message=""):
	var f=g.s.folk[id]
	var s=g.s
	var a=f.shore
	var options={}
	var friend=peer(g,id) if a.offer=="" else a.offer
	var weights={}
	if kind=="chat":
		options.talk="回应或商量，不改行程"
		if g.party.id(g)=="" and not g.society.busy(g,"player") and not g.tales.member(g,"player") and a.partner=="":
			if message=="" or (["一起","同行","结伴","组队","护航","加入"].any(func(k):return k in message) and not ["不","别","拒绝","取消"].any(func(k):return k in message)):
				options.sail_with=LABEL.sail_with
			if message=="" or ["建议","计划","一起","冒险","结伴","去哪","同行"].any(func(k):return k in message): options.suggest=LABEL.suggest
		if f.rations>0 and s.reach.credit>=1 and message.strip_edges() in ["","买一份行粮","我想买一份行粮","一灯铢买一份行粮"]: options.ration="卖给旅人1份行粮，收1灯铢"
	else:
		weights=rank(g,id)
		for key in weights: options[key]=LABEL[key]+(" · "+R.CAST[friend] if key in ["agree","reserve","tandem"] and friend!="" else "")
	var state={"shore":true,"life":f.actor.hp,"actual_partner":a.partner,"destination":a.dest,"route":a.steps.duplicate(),
		"职业":a.job,"价值":R.VALUES[id],"处境":g.sea.Folk.WEATHER[g.sea.Folk.weather(s)],"盐栈余货":s.sea.stock,
		"食物":f.rations,"盐贝":f.shells,"灯铢":f.study.credit,"随身盐":a.salt,"技能":f.study.skills.map(func(k):return g.study.NAMES[k]),
		"穿戴":f.study.slots.duplicate(),"关系":f.trust.duplicate(),"与旅人结伴":g.party.id(g)==id,"任务":LABEL.get(a.aim,"考虑新行程"),
		"复盘":a.past.slice(-2),"商议对象":friend,"利弊评分":weights,"同伴提议":a.offer,
		"conversation":g.radio.context(id)}
	if s.sea.news_at>=0 and s.clock-s.sea.news_at<42: state["刚收到的潮报"]=s.sea.headline
	return {"name":R.CAST[id],"goal":R.PEOPLE[id][2],"traits":R.PEOPLE[id][3],"revision":f.revision,"options":options,
		"memories":f.mem.slice(-4).map(func(e):return e.result),"status":state}

static func apply(g,id,kind,choice,line,source):
	var s=g.s
	var f=s.folk[id]
	var a=f.shore
	var data=context(g,id,kind)
	if choice!="decline" and not data.options.has(choice): return false
	var prior=s.duplicate(true)
	g.guild.pending.erase(id)
	if choice=="sail_with":
		if not g.guild.join(g,id,0.0,true): return false
		g.guild.remember(g,id,"sail","与旅人出发护航","player",1)
	elif choice=="ration":
		if not chat(g,id) or s.reach.credit<1 or f.rations<=0: return false
		s.reach.credit-=1
		s.food+=1
		f.study.credit+=1
		f.rations-=1
		g.guild.remember(g,id,"sale","交给旅人一份行粮，收到一灯铢","player",1)
		g.society.entry(g,R.CAST[id]+"卖给旅人一份行粮 · 一灯铢")
	elif choice=="suggest":
		a.ready=s.clock+24.0
		g.guild.remember(g,id,"counter","请旅人考虑同行去书房","player")
	elif choice=="decline":
		if kind=="field" and a.offer!="":
			change(g,id,"reserve",line)
		a.review=s.clock+50.0
		a.wait=s.clock+6.0
		f.refuse=s.clock+8.0
		g.guild.remember(g,id,"decline","暂缓新安排 · "+line)
	elif choice!="talk":
		if not change(g,id,choice,line): return false
		recall(a,choice+" 决定 · "+line)
	f.revision+=1
	f.agenda+=1
	g.council.log_choice(g,id,kind,choice,source,line)
	if not g.save():
		g.s=prior
		g.guild.refresh(g)
		return false
	g.council.broadcast(g,id,kind,choice,source,line)
	return true
