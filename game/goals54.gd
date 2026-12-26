extends RefCounted
# The actor owns one measurable commitment between trips. Never accept a
# baseline, a completion flag, a balance or a partner's assent from a model.
const NAMES={"practice":"退潮熟练度提升","cash":"净增现金","relief":"米汤送达","sale":"运盐回款","field":"亲验新拓印","tide":"掌握退潮","pact":"共勘获双方同意","rest":"恢复体力","cargo":"持有新盐","survey":"实查港情","trip":"公会交差","skill":"新增技能","food":"行粮净增","health":"恢复生命"}
const TOOLS={"practice":"practice","cash":"sell","relief":"feed","sale":"sell","pact":"consult","rest":"rest","tide":"study","cargo":"salt"}
const OPEN=["active","review","waiting","paused"]
const MOVES=["start","continue","revise","pause","abandon"]

static func init(f):
	if not f.has("arc"):
		f.arc={"version":0,"state":"","title":"","metric":"","base":0,"target":0,"tries":0,"wins":0,"reason":"","log":[],"invitee":"","joint_key":"","advanced":false,"before":0,"proof":{},"bond":[],"route":"","origin":"","last":"","until":0.0,"wage":0.0}

static func valid(a):
	if not a is Dictionary or not a.get("state") in OPEN+["","won","abandoned"]: return false
	if not a.get("advanced") is bool: return false
	for k in ["version","before","base","target","tries","wins"]:
		if not a.get(k) is int or a[k]<0: return false
	for k in ["invitee","joint_key","title","metric","reason","last","route","origin"]:
		if not a.get(k) is String or a[k].length()>160: return false
	if a.tries>3 or (a.state!="" and (not a.metric in NAMES or a.target<=a.base or a.target-a.base>3)): return false
	for k in ["until","wage"]:
		if not a.get(k) is float or not is_finite(a[k]): return false
	for k in ["log","bond"]:
		if not a.get(k) is Array or a[k].size()>8 or not a[k].all(func(x):return x is String and x.length()<=160): return false
	if not a.get("proof") is Dictionary: return false
	for k in a.proof:
		if not k in ["teach","pact","sale","relief","survey","joint","expedition","pass"] or not a.proof[k] is int or a.proof[k]<0: return false
	return true

static func note(rows,line):
	rows.append(line.left(160))
	if rows.size()>8: rows.pop_front()

static func count(f,k):
	f.arc.proof[k]=f.arc.proof.get(k,0)+1

static func event(g,id,key,line,peer,source):
	var f=g.s.folk[id]
	if source!="亲历" or not f.has("arc"): return
	if key in ["trace","offer","pact","joint","pass","expedition","deal","lost","teach","help","counter","work","sail"]:
		note(f.arc.bond,"%ds %s %s · %s"%[g.s.clock,peer,key,line])
	if key=="salt": count(f,"sale")
	if key in ["teach","pact","joint","expedition","pass"]: count(f,key)
	if f.arc.state=="waiting" and key in ["pact","pass"]:
		check(g,id,"同伴婉拒" if key=="pass" else "")

static func value(g,id,k):
	var f=g.s.folk[id]
	match k:
		"cash": return f.shells if f.has("shore") else f.coin
		"trip": return f.trips
		"skill": return f.study.skills.size()
		"practice": return f.study.xp.get("tide",0)
		"health": return maxi(0,g.guild.actor(g.s,id).hp)
		"food": return f.rations
		"tide": return int("tide" in f.study.skills)
		"rest": return f.shore.effort if f.has("shore") else 0
		"cargo": return f.shore.salt if f.has("shore") else 0
		"field": return f.shore.clues.size()-f.mind.heard.size() if f.has("shore") else 0
	return f.arc.proof.get(k,0)

static func summary(g,id):
	var a=g.s.folk[id].arc
	if not a.metric in NAMES: return ""
	var label={"won":"阶段达成","paused":"暂缓","waiting":"等答复","abandoned":"放下","review":"改道"}.get(a.state,"在途")
	var delta=value(g,id,a.metric)-a.base if a.state in OPEN else a.last.to_int()
	return "%s · %s %d/%d"%[label,NAMES[a.metric],delta,a.target-a.base]

static func options(g,id,tools):
	var f=g.s.folk[id]
	var opts={}
	if f.has("shore"):
		for k in TOOLS:
			var tool=TOOLS[k]
			if (tool in tools or k=="cash" and "labor" in tools) and (k!="rest" or f.shore.effort<4) and (k!="cargo" or f.shore.salt==0):
				opts[k]=NAMES[k]
		if value(g,id,"field")<3: opts.field=NAMES.field
	else:
		for k in ["trip","skill","cash","food","health"]: opts[k]=NAMES[k]
	return opts

static func sense(g,id,state):
	var f=g.s.folk[id]
	var a=f.arc
	state.agent54=true
	if f.has("shore"):
		var peer=g.council.Intents.peer(g,id)
		state["共勘对象"]=peer if "consult" in state.tools else ""
		state["船社会费"]=4 if g.s.sea.crew.find(id) in g.s.sea.club else 0
		state["售盐收入"]=str(f.shore.salt+int(g.sea.Folk.weather(g.s)==3)) if f.shore.salt else "目前空手，须先采盐"
		state["退潮熟练度"]=f.study.xp.get("tide",0)
		state["搬货轮休"]=f.arc.wage>g.s.clock
	state.metrics=options(g,id,state.tools)
	if g.s.has("annals"):
		state.social55=g.Social.context(g,id)
		state.caps=g.Social.caps(g,id,state.tools)
		for k in state.metrics.keys():
			if k not in state.caps or not g.Social.meaningful(g,id,k):
				state.metrics.erase(k)
				state.caps.erase(k)
	state.stage={"version":a.version,"state":a.state,"goal":a.title,"metric":a.metric,"amount":a.target-a.base,"attempts":a.tries,
		"advanced":a.advanced,"progress":summary(g,id),"previous":a.route,"reason":a.reason,"history":a.log.slice(-3),"promises":a.bond.slice(-4)}
	if a.state in OPEN: state.metrics[a.metric]=NAMES[a.metric]

static func admissible(c,stage,metrics,steps):
	if not c is Dictionary or c.size()!=4 or not c.get("decision") in MOVES or not c.get("metric") in metrics: return false
	if not c.get("reason") is String or c.reason.length()<2 or c.reason.length()>64: return false
	if typeof(c.get("amount")) not in [TYPE_FLOAT,TYPE_INT] or c.amount not in [1,2,3,1.0,2.0,3.0]: return false
	if (stage.state in OPEN)==(c.decision=="start"): return false
	if (c.decision in ["pause","abandon"])!=steps.is_empty(): return false
	if c.decision in ["continue","pause","abandon"] and (stage.metric!=c.metric or int(c.amount)!=stage.amount): return false
	if c.decision=="revise" and stage.metric==c.metric: return false
	if c.decision=="continue" and stage.state=="review" and not stage.get("advanced",false) and stage.previous==",".join(steps): return false
	return true

static func start(g,id,title,steps,origin,c):
	var f=g.s.folk[id]
	var a=f.arc
	var metric=""
	var keep=false
	if c:
		var state={"tools":g.Agent.tools(g,id) if f.has("shore") else g.guild.options(g,id)}
		sense(g,id,state)
		if not admissible(c,state.stage,state.metrics,steps): return false
		metric=c.metric
		if state.has("caps") and steps:
			if c.decision in ["start","revise"] and c.amount>state.caps.get(metric,0): return false
			if not g.Social.reaches(g,id,c,steps): return false
		keep=c.decision in ["continue","pause","abandon"]
		if c.decision=="revise": note(a.log,"改换方向 · "+a.title+" → "+title+" · "+c.reason)
	else:
		# Older gateways and offline rules cannot supersede an outstanding cloud promise.
		if a.state in OPEN and a.origin=="云端": return true
		if not f.has("shore"): metric="trip"
		elif title=="练熟退潮术": metric="practice"
		elif title=="挣一贝渡船钱": metric="cash"
		elif title=="把盐换成生活费" or title=="给盐栈补货" and "sell" in steps: metric="sale"
		elif title=="给盐栈补货": metric="cargo"
		elif title=="找人一起查灯": metric="pact"
		elif title=="复原退潮术": metric="tide"
		elif title in ["研究北灯","研究南灯","找回失落的织谱"]: metric="field"
		elif title=="补充体力": metric="rest"
		elif title=="探听行情": metric="survey"
		elif "feed" in steps: metric="relief"
		elif "study" in steps and not "tide" in f.study.skills: metric="tide"
		elif "sell" in steps: metric="sale"
		elif "consult" in steps: metric="pact"
		elif "salt" in steps: metric="cargo"
		elif "rest" in steps and f.shore.effort<4: metric="rest"
		elif "labor" in steps: metric="cash"
		else: metric="survey" if "observe" in steps else "field"
		keep=a.state in OPEN and a.metric==metric
		if a.state in OPEN and not keep: note(a.log,"暂放"+a.title+"，眼下优先"+title)
	if not keep:
		a.base=maxi(0,value(g,id,metric))
		a.target=a.base+int(c.get("amount",1))
		a.tries=0
		a.metric=metric
		a.title=title
		a.last="0"
	if g.s.has("annals") and (not keep or not g.s.annals.people[id].has("pending")): g.Social.stamp(g,id,a)
	a.version+=1
	a.origin=origin
	a.reason=c.get("reason",title)
	if steps.is_empty():
		a.state="paused" if c.decision=="pause" else "abandoned"
		a.until=g.s.clock+90
		note(a.log,summary(g,id)+" · "+a.reason)
		f.mind.retry_at=a.until
		return true
	a.state="active"
	a.advanced=false
	a.before=maxi(0,value(g,id,a.metric))
	a.until=0.0
	a.tries=mini(a.tries+1,3)
	a.invitee=g.council.Intents.peer(g,id) if "consult" in steps else ""
	a.route=",".join(steps)
	return true

static func check(g,id,error=""):
	var f=g.s.folk[id]
	var a=f.arc
	if not a.state in OPEN: return
	var actual=value(g,id,a.metric)
	a.advanced=actual>a.before and error==""
	if actual>=a.target:
		if not g.s.has("annals") or g.Social.certify(g,id,a,actual):
			a.state="won"
			a.wins+=1
		else:
			a.state="abandoned"
			error="行动完成，未推进志向或现实需要"
	elif a.metric=="pact" and f.shore.partner!="" and error=="":
		a.state="waiting"
		a.until=f.shore.until
	elif a.tries>=3:
		a.state="paused"
		f.mind.retry_at=g.s.clock+90
		a.until=f.mind.retry_at
		a.tries=0
	else: a.state="review"
	a.last=str(actual-a.base)
	a.version+=1
	var why=error if error!="" else ("计划走完仍差%d"%(a.target-actual) if a.state in ["paused","review"] else a.reason)
	var line=summary(g,id)+" · 心愿 "+a.title+(" · "+why if why!=a.title else "")
	note(a.log,line)
	if a.state=="review" and a.origin=="云端" and f.has("shore"):
		f.shore.wait=maxf(f.shore.wait,g.s.clock+14)
		f.shore.review=g.s.clock
	if a.state=="won" and f.has("shore") and a.metric in ["pact","relief","tide","field"] and g.s.clock-g.s.sea.news_at>9:
		var outcome={"pact":"和同伴约好去核对双灯","relief":"把一碗米汤送到了织户手里","tide":"学会了让潮水退去的咒语","field":"在礁石间核对了新的拓印"}
		g.sea.folk.news(g.s,g.guild.tag(id)+outcome[a.metric],true)
	if a.origin=="云端": g.save_next=true
	else: g.world_dirty=true
