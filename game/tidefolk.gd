extends RefCounted
const Coast=preload("res://coast.gd")
const CREW=[
	["岫","认得每一块露出水面的石头","找回母亲留下的织谱","勘潮","cache","我娘说，书房的门只有退潮时才会开。"],
	["涟青","遇事先算退路","让盐船不再空返","行商","pool","海风把盐吹进袖口。带一包去灯河，能换灯铢。"],
	["砚灯","爱拆旧机器","教每条船用退潮术","刻符","first","灯龛里的细线和雪园水尺上的一模一样。"],
	["晚禾","嘴硬，见不得人挨饿","养活渡口的十二户人家","织帆","loom","我们替没回来的人织一段白帆，挂到屋檐下。"]]
const PREY=["潮螺","砂鳐","锈爪蟹"]
const HOMES=["port","well","loom","trade"]
const ROLES=["守灯师","盐栈掌柜","领航员","教习"]
const WEATHER=["平潮","季风","海雾","盐荒"]
# Two-minute seasons, stable across save/restore and independent of frame order.
static func weather(s):
	return posmod(hash([s.reach.seed,int(s.sea.turns/6),s.reach.flow]),4)
const STOPS=["port","well","trade","pool","loom"]
var paths={}
var next=0.0
var greeting=""
var until=0.0
var last_meet=""
var progress=0.0

func seed(s):
	var people=[]
	for i in CREW.size():
		people.append({"pos":Coast.at(HOMES[i]),"dest":CREW[i][4],"level":1,"job":CREW[i][3],"memory":[],"clues":[],
			"skill":false,"coin":4,"trust":[0,0,0,0],"bond":0,"salt":0,"effort":3+i,"wait":0.0,"visits":0,"wins":0})
	var locals=[]
	for i in 12: locals.append({"trained":false,"craft":i%3,"store":i%2,"port":i%5,"work":0})
	return {"crew":people,"homes":locals,"shift":s.clock+20,"journal":[],"club":[],"name":"","fund":0,"ships":0,"stock":3,
		"known":{},"records":0,"lessons":0,"fights":0,"turns":0,"visits":0,"last":0,"headline":"","news_at":-500.0}

func news(s,line,important=false):
	var c=s.sea
	c.journal.push_front("%d分  "%int(s.clock/60)+line)
	if c.journal.size()>32: c.journal.pop_back()
	c.records+=1
	if important:
		c.headline=line
		c.news_at=s.clock

const Plan=preload("res://intentions.gd")

func step(g,f,seconds):
	var a=f.actor
	var target=Coast.at(f.shore.dest)
	var budget=seconds*2.65
	while budget>.001 and a.pos.distance_to(target)>.35:
		var dir=g.map.step_to(a.pos,target)
		var stride=minf(.34,budget)
		g.move(a,dir,stride)
		budget-=stride
	return a.pos.distance_to(target)<=.36

func meet(g,id,peer):
	var s=g.s
	var c=s.sea
	var f=s.folk[id]
	var p=s.folk[peer]
	if not g.People.on_duty(g,id) or not g.People.on_duty(g,peer): return
	if f.actor.pos.distance_to(p.actor.pos)>4 or not g.clear(f.actor.pos,p.actor.pos): return
	for clue in f.shore.clues:
		if clue not in p.shore.clues:
			p.shore.clues.append(clue)
			p.mind.heard[clue]=id
			g.guild.remember(g,peer,"clue","从"+Plan.R.CAST[id]+"听说了"+clue,id,1,"传闻")
	if "tide" in f.study.skills and p.shore.clues and g.study.learn(g,peer,"tide"):
		c.lessons+=1
		g.currents.road.record(g,id,"aid","teach")
		g.currents.road.tutor(g,id,peer,"tide")
		g.guild.remember(g,peer,"lesson","学会了退潮",id,1)
		g.guild.remember(g,id,"teach","教会"+Plan.R.CAST[peer]+"退潮",peer,1)
		news(s,Plan.R.CAST[id]+"把退潮术教给"+Plan.R.CAST[peer],true)
	var joint_key=str(f.shore.until,"/",f.shore.dest)
	if f.shore.partner==peer and p.shore.partner==id and f.shore.dest==p.shore.dest and f.shore.dest in ["first","second"] and s.clock<minf(f.shore.until,p.shore.until) and p.actor.pos.distance_to(Coast.at(f.shore.dest))<2 and f.arc.joint_key!=joint_key and f.actor.pos.distance_to(Coast.at(f.shore.dest))<2:
		f.arc.joint_key=joint_key
		p.arc.joint_key=str(p.shore.until,"/",p.shore.dest)
		g.currents.road.record(g,id,"aid","joint")
		g.currents.road.record(g,peer,"aid","joint")
		g.guild.remember(g,id,"joint","和"+Plan.R.CAST[peer]+"合校"+Coast.SITES[f.shore.dest][1],peer,1)
		g.guild.remember(g,peer,"joint","共同核对潮纹",id,1)
	if f.trust.get(peer,0)>=2 and p.trust.get(id,0)>=0 and f.shells>0 and p.shells>0:
		for who in [id,peer]:
			var idx=c.crew.find(who)
			var member=s.folk[who]
			var other=peer if who==id else id
			var reserve=2 if member.shore.salt>0 or member.shore.effort<=1 else 1
			var reciprocal=member.trust.get(other,0)>0 and s.folk[other].trust.get(who,0)>0
			# Shared hull repairs matter to regular traders and carers. Someone
			# studying alone has more to lose by committing to a route.
			var values=Plan.R.VALUES[who]
			var practice=member.mind.lessons
			var stake=values.trade+values.care+mini(3,practice.get("sell",0))
			stake+=mini(3,member.trust.get(other,0))+int(c.stock<3)*2
			if g.council.vocation.focus(g,who)=="trade": stake+=4
			var cost=7+maxi(values.explore,values.study)+int(member.shells<=reserve+1)
			var wants=reciprocal and stake>=cost
			if idx not in c.club and wants and member.shells>reserve:
				if c.name=="": c.name=["白帆社","循灯会","盐舟盟"][(s.reach.seed+idx)%3]
				c.club.append(idx)
				s.folk[who].shells-=1
				c.fund+=1
				news(s,Plan.R.CAST[who]+"合资加入"+c.name,true)

func decide(g,id):
	var f=g.s.folk[id]
	var choice=Plan.favorite(Plan.rank(g,id))
	if f.shore.plans>=2 and f.shore.aim=="" and f.shore.partner=="" and choice not in ["tandem","agree","reserve","recover"] and g.s.clock>=f.mind.blocked and g.s.clock+25<f.at:
		var plan=g.Agent.local(g,id)
		if g.Agent.begin(g,id,plan.goal,plan.steps,"本地"): return
	Plan.change(g,id,choice,Plan.reason(g,id,choice))

func arrive(g,id,tool=""):
	var s=g.s
	var c=s.sea
	var f=s.folk[id]
	var a=f.shore
	var where=a.dest
	var who=Plan.R.CAST[id]
	a.visits+=1
	c.visits+=1
	a.wait=s.clock+1.8
	# New tool receipts are verified before conversations and membership fees.
	if tool=="":
		for k in c.crew:
			if k!=id: meet(g,id,k)
	if where in Plan.CLUE:
		a.effort-=1
		c.fights+=1
		if weather(s)==2 and "tide" not in f.study.skills and a.partner=="" and a.effort<=1:
			Plan.fail(g,id,"海雾太浓，单独探礁危险")
			return
		var clue=Plan.CLUE[where]
		if f.mind.heard.erase(clue):
			f.xp+=1
			g.currents.road.record(g,id,"scout","clue_"+where)
			g.guild.remember(g,id,"clue","实地核对了传来的"+clue)
		if clue not in a.clues:
			a.clues.append(clue)
			f.xp+=1
			if clue not in c.known:
				c.known[clue]=c.crew.find(id)
				news(s,who+"在"+Coast.SITES[where][1]+"发现"+clue,true)
			g.currents.road.record(g,id,"scout","clue_"+where)
			g.guild.remember(g,id,"clue","拓下"+clue)
	elif where=="pool":
		a.salt=2 if s.reach.flow!="" or c.ending=="fleet" or Plan.R.VALUES[id].trade>=8 else 1
		a.effort-=1
		# A regular carrier on a direct run can work a second pan in a
		# shortage. Never spend the effort needed by a planned tool sequence.
		if tool=="" and a.aim in ["freight","relief"] and c.stock<2 and a.salt==1 and a.effort>=1 and c.shell_bank>=3:
			a.salt+=1
			a.effort-=1
			g.guild.remember(g,id,"work","盐栈不足两包，趁有余力多晒了一包盐")
	elif where=="trade" and a.salt>0:
		var earned=a.salt+int(weather(s)==3)
		if c.stock+a.salt>24:
			Plan.fail(g,id,"盐栈放不下整批盐，先留货")
			return
		if c.shell_bank<earned:
			Plan.fail(g,id,"盐栈周转金不足，留货")
			return
		c.ships+=1
		c.stock+=a.salt
		c.shell_bank-=earned
		f.shells+=earned
		a.salt=0
		g.guild.remember(g,id,"salt","给灯河送盐，入账%d贝"%earned)
		if c.crew.find(id) in c.club and f.shells>12:
			f.shells-=4
			c.fund+=4
		if c.ships%6==0 and s.clock>=180 and s.camp_stock<5:
			s.camp_stock+=1
			news(s,"灯河用海盐腌了路粮，送去山间火塘")
	elif where=="loom" and a.clues:
		if (a.clues.size()>1 or Plan.R.VALUES[id].study>=8 or c.ending=="school") and g.study.learn(g,id,"tide"):
			g.guild.remember(g,id,"learn","从拓印中复原退潮术")
			news(s,who+"在祭织屋复原退潮术",true)
		if "tide" in f.study.skills and a.clues.size()>=2: g.study.study_hint(g,id,"tide")
	elif where=="well":
		a.effort=4
		if f.shells>0:
			f.shells-=1
			c.shell_bank+=1
			f.actor.hp=mini(90,f.actor.hp+32)
			if a.aim=="relief" or tool=="feed":
				var h=c.homes.reduce(func(x,y):return x if x.store<y.store else y)
				if h.store>=6: return
				h.store=mini(6,h.store+2)
				g.Agent.Goals.count(f,"relief")
				g.currents.road.record(g,id,"aid","relief")
				g.guild.remember(g,id,"help","给余粮最少的织户送了米汤")
	if tool!="": return
	if a.steps:
		a.dest=a.steps.pop_front()
	else:
		if a.aim!="":
			var line=Plan.LABEL.get(a.aim,a.aim)+"告一段落，"+("该去休整" if a.effort<=0 else "盐栈余%d包"%c.stock)
			Plan.recall(a,a.aim+" "+line)
			g.guild.remember(g,id,"review",line)
			a.partner=""
			a.aim=""
			a.review=s.clock
		a.wait=s.clock+2.5


func shift(g):
	var s=g.s
	var c=s.sea
	c.turns+=1
	if c.turns%6==0:
		var w=weather(s)
		var reports=["海路平稳，船队按时归航","季风带来漂木，领航员加紧巡灯","海雾封航，商船晚归","盐荒，灯河盐价上涨"]
		news(s,reports[w])
		for i in c.crew.size():
			var id=c.crew[i]
			if not g.People.on_duty(g,id): continue
			var f=s.folk[id]
			var a=f.shore
			if c.turns%12==0 and "tide" in f.study.skills and (i in c.club or f.mind.completed>=3):
				var job=g.Agent.career(f,id)
				if job!=a.job:
					a.job=job
					g.guild.remember(g,id,"work",WEATHER[w]+("，应船社之邀改任" if i in c.club else "，靠自己的手艺改任")+job)
					news(s,CREW[i][0]+"改任"+job)
	# Dispatch before the usual six shifts when there isn't enough salt for
	# one shift. The same club pays in full, and only for a complete delivery.
	if c.fund>=5 and c.stock<=21 and (c.turns%6==0 or c.stock<2):
		c.fund-=5
		c.shell_bank+=5
		c.stock+=3
		news(s,c.name+"出资修复浮标，三包盐平安到港",true)
	if c.ending=="school" and c.pupils<12 and c.turns%2==0:
		c.homes[c.pupils].trained=true
		c.pupils+=1
		if c.pupils%3==0: news(s,"织校的第 %d 户学徒点亮了潮灯"%c.pupils,true)
	for i in c.homes.size():
		var h=c.homes[i]
		h.work+=1
		h.port=(h.port+1+h.craft)%STOPS.size()
		h.store=mini(6,h.store+1+int(h.trained))
		if h.craft==1 and h.store>=3 and c.stock<24:
			c.stock+=1
			h.store-=3
	# Non-salters can work a spare pan at the pools. Reserve four units of
	# household stores as cargo until this same household reaches the quay.
	for h in c.homes:
		if h.craft==1: continue
		if h.port==3 and h.store>=4 and c.stock<9 and not h.get("pan60",false):
			h.store-=4
			h.pan60=true
		elif h.port==2 and h.get("pan60",false) and c.stock<24:
			c.stock+=1
			h.erase("pan60")
	c.stock=maxi(0,c.stock-(1 if c.ending=="fleet" else 2)-3*int(weather(s)==3))
	if c.pupils>=6 and c.turns%6==0: s.market.medicine=mini(6,s.market.medicine+1) if s.market.medicine<6 else s.market.medicine
	if c.turns%4==0 and c.fund>0 and c.club:
		var k=c.club[c.turns/4%c.club.size()]
		var id=c.crew[k]
		if g.People.on_duty(g,id):
			c.fund-=1
			s.folk[id].shells+=1
			g.guild.remember(g,id,"fund","收到船社出海补贴")
	if c.turns%5==0 and c.club.size()>1 and c.fund==0:
		for k in c.club:
			var id=c.crew[k]
			if g.People.on_duty(g,id) and s.folk[id].shells>=3:
				s.folk[id].shells-=1
				c.fund+=1

	for h in c.homes: g.People.act(g,h.identity,"work")

func tick(g):
	var s=g.s
	var c=s.sea
	if s.clock>=c.shift:
		c.shift+=20.0
		shift(g)
	if s.clock<next: return
	var near=s.p.pos.x>115
	var period=0.10 if near else 1.0
	var elapsed=clampf(s.clock-progress,0,1.5)
	next=s.clock+period
	progress=s.clock
	for id in c.crew:
		var arc=s.folk[id].arc
		if arc.state=="waiting" and s.clock>arc.until: g.Agent.Goals.check(g,id,"约定到期，未获回应")
		if near: g.Agent.encounter(g,id)
		if not g.People.on_duty(g,id): continue
		var f=s.folk[id]
		var a=f.shore
		if a.offer!="" and (not g.People.on_duty(g,a.offer) or s.folk[a.offer].shore.until<s.clock or s.folk[a.offer].shore.partner!=id): a.offer=""
		# A pending answer freezes its recipient. It does not cancel the invitation.
		if a.partner!="":
			var reply=s.folk[a.partner].shore.offer==id
			if s.clock>a.until or not g.People.on_duty(g,a.partner,reply): a.partner=""
		if s.clock<a.wait: continue
		if f.mind.mode=="shore":
			g.Agent.progress(g,id,elapsed)
			continue
		if a.offer!="" or a.aim=="":
			decide(g,id)
			continue
		if (a.effort<0 or f.actor.hp<32) and a.aim!="recover" and a.dest!="well":
			Plan.fail(g,id,"受伤或体力不足")
			continue
		if step(g,f,elapsed):
			if a.partner!="" and a.dest in ["first","second"]:
				var mate=s.folk[a.partner]
				if mate.shore.partner==id and f.arc.joint_key!=str(a.until,"/",a.dest):
					meet(g,id,a.partner)
					if f.arc.joint_key!=str(a.until,"/",a.dest): continue
			arrive(g,id)
		if near and s.clock>=until+6 and f.actor.pos.distance_to(s.p.pos)<3 and (last_meet!=id or s.clock>until+42):
			last_meet=id
			greeting=Plan.R.CAST[id]+"  ·  "+a.why+"，去"+Coast.SITES[a.dest][1]+"。"
			until=s.clock+4

func resident_pos(h,i):
	var site=Coast.at(STOPS[h.port])
	return site+[Vector2(-2,1),Vector2(1,1),Vector2(-1,-1),Vector2(2,0)][i%4]
