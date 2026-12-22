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
var last_meet=-1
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

func note(a,line):
	a.memory.push_front(line)
	if a.memory.size()>6: a.memory.pop_back()

func route(g,a):
	var p=Vector2i(a.pos.round())
	var end=Vector2i(Coast.at(a.dest))
	if not paths.has([p,end]):
		var route_=g.map.nav.get_id_path(p,end)
		if route_.size()<2: return Vector2(end)
		for i in route_.size()-1: paths[[route_[i],end]]=Vector2(route_[i+1])
	return paths[[p,end]]

func step(g,a,seconds):
	var budget=seconds*2.15
	var target=Coast.at(a.dest)
	while budget>0.001 and a.pos.distance_to(target)>0.1:
		var q=route(g,a)
		var dist=a.pos.distance_to(q)
		if dist<0.001: break
		a.pos=a.pos.move_toward(q,budget)
		budget-=dist
	return a.pos.distance_to(target)<=0.1

func meet(s,i,j):
	var c=s.sea
	var a=c.crew[i]
	var b=c.crew[j]
	if a.pos.distance_to(b.pos)>4: return
	if a.dest==b.dest and a.dest=="trade" and c.stock>12:
		a.trust[j]=maxi(-5,a.trust[j]-2)
		b.trust[i]=maxi(-5,b.trust[i]-1)
		note(a,"和"+CREW[j][0]+"抢一桩生意，闹了别扭")
		return
	a.trust[j]=mini(12,a.trust[j]+1)
	b.trust[i]=mini(12,b.trust[i]+1)
	for key in a.clues:
		if key not in b.clues:
			b.clues.append(key)
			note(b,"从"+CREW[i][0]+"听说了"+key)
	if a.skill and not b.skill and b.clues.size()>=1:
		b.skill=true
		c.lessons+=1
		news(s,CREW[i][0]+"把退潮术教给了"+CREW[j][0],true)
	if a.trust[j]>=2 and a.coin>=1 and b.coin>=1 and (i not in c.club or j not in c.club):
		for v in [i,j]:
			if v not in c.club:
				c.club.append(v)
				c.crew[v].coin-=1
				c.fund+=1
		if c.name=="": c.name=["白帆社","循灯会","盐舟盟"][(s.reach.seed+i)%3]
		news(s,CREW[i][0]+"与"+CREW[j][0]+"共挂"+c.name+"的帆",true)

func arrive(g,i):
	var s=g.s
	var c=s.sea
	var a=c.crew[i]
	var id=CREW[i][0]
	var where=a.dest
	a.visits+=1
	c.visits+=1
	a.wait=s.clock+3.0+(i%3)
	var roll=posmod(hash([s.reach.seed,a.visits,i,where,c.stock,a.job]),13)
	var season=weather(s)
	if season==2 and where in ["first","second","pool","trade"]: a.wait+=5
	if where in ["first","cache","second"]:
		a.effort-=1
		var beast=PREY[roll%3]
		c.fights+=1
		if roll<(4 if season==2 else 2) and not a.skill:
			note(a,"避开了"+beast+"，先去补给")
			a.dest="well"
			return
		a.wins+=1
		a.level=mini(9,a.level+1)
		var clue={"first":"空心灯芯","second":"双潮刻度","cache":"盐封织谱"}[where]
		if clue not in a.clues:
			a.clues.append(clue)
			if clue not in c.known:
				c.known[clue]=i
				news(s,id+"在"+Coast.SITES[where][1]+"发现"+clue,true)
			note(a,"越过"+beast+"，拓下"+clue)
		else: note(a,"巡礁时驱走了"+beast)
		a.dest="loom"
	elif where=="pool":
		a.salt=2 if s.reach.flow!="" or c.ending=="fleet" or i==1 else 1
		a.effort-=1
		a.dest="trade"
	elif where=="trade":
		if a.salt:
			c.ships+=1
			c.stock=mini(24,c.stock+a.salt)
			var earned=a.salt+int(season==3)
			a.coin+=earned
			note(a,"给灯河送盐，入账%d贝"%earned)
			if i in c.club and a.coin>12:
				a.coin-=4
				c.fund+=4
			a.salt=0
			# Salt must be cured for a full three minutes before it reaches the camp.
			if c.ships%6==0 and s.clock>=180:
				s.camp_stock=mini(5,s.camp_stock+1) if s.camp_stock<5 else s.camp_stock
				news(s,"灯河用海盐腌了路粮，送去山间火塘")
		a.dest="loom"
	else:
		if where=="loom" and a.clues and not a.skill and (a.clues.size()>1 or i==2 or c.ending=="school"):
			a.skill=true
			note(a,"从拓印中复原退潮术")
			news(s,id+"在祭织屋复原了退潮术",true)
		if where=="well":
			a.effort=4
			if a.coin>0: a.coin-=1
		if a.effort<=0: a.dest="well"
		elif a.coin<2 or (season==3 and roll<8) or (i==1 and roll<8) or (c.stock<4 and roll<7): a.dest="pool"
		elif i==0 and "盐封织谱" not in a.clues: a.dest="cache"
		elif season==2 and not a.skill and where!="loom": a.dest="loom"
		elif i==3 and season==1 and where!="port": a.dest="port"
		elif a.visits%3==0 and where!="port": a.dest="port"
		else: a.dest=["cache","first","second"][(roll+i+(1 if a.skill else 0))%3]
	for j in CREW.size():
		if j!=i: meet(s,i,j)
	if a.visits>=6 and a.job==CREW[i][3] and (a.skill or a.coin>=7 or i in c.club):
		var career=ROLES[1 if a.coin>=8 else (3 if a.skill and c.ending=="school" else (roll+i)%4)]
		a.job=career
		note(a,"换了行当，如今是"+career)
		news(s,id+"改行当了"+career,true)
	if a.job=="盐栈掌柜" and where=="loom" and a.effort>0 and c.stock<16: a.dest="pool"
	if a.job=="领航员" and where=="port" and a.effort>0: a.dest="second"
	if a.job=="守灯师" and where=="loom" and a.effort>0 and roll<5: a.dest="first"
	if a.job=="教习" and where=="port": a.dest="loom"

func shift(g):
	var s=g.s
	var c=s.sea
	c.turns+=1
	if c.turns%6==0:
		var w=weather(s)
		var reports=["海路平稳，船队按时归航","季风带来漂木，领航员加紧巡灯","海雾封航，商船晚归","盐荒，灯河盐价上涨"]
		news(s,reports[w])
		for i in 4:
			var a=c.crew[i]
			for j in 4:
				if a.trust[j]>0: a.trust[j]=maxi(0,a.trust[j]-2)
			if c.turns%12==0 and a.skill and i in c.club:
				var job="教习" if c.ending=="school" and i==2 else ROLES[3 if w==0 and i==2 else (w+i)%3]
				if job!=a.job:
					a.job=job
					note(a,WEATHER[w]+"，应船社之邀改任"+job)
					news(s,CREW[i][0]+"换了行当，改任"+job)
		if c.fund>=5:
			c.fund-=5
			c.stock=mini(24,c.stock+3)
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
		if h.craft==1 and h.store>=3:
			c.stock=mini(24,c.stock+1)
			h.store-=3
	c.stock=maxi(0,c.stock-(1 if c.ending=="fleet" else 2)-3*int(weather(s)==3))
	if c.pupils>=6 and c.turns%6==0: s.market.medicine=mini(6,s.market.medicine+1) if s.market.medicine<6 else s.market.medicine
	if c.turns%4==0 and c.fund>0 and c.club:
		var k=c.club[c.turns/4%c.club.size()]
		c.fund-=1
		c.crew[k].coin+=1
		note(c.crew[k],"收到船社出海补贴")
	if c.turns%5==0 and c.club.size()>1 and c.fund==0:
		for k in c.club:
			if c.crew[k].coin>=3:
				c.crew[k].coin-=1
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
	for i in c.crew.size():
		var a=c.crew[i]
		var id=a.identity
		var f=s.folk[id]
		a.pos=f.actor.pos
		if not g.People.on_duty(g,id): continue
		if s.clock>=a.wait and step(g,a,elapsed): arrive(g,i)
		f.actor.pos=a.pos
		g.People.relay(g,i)
		if near and s.clock>=until+6 and a.pos.distance_to(s.p.pos)<3 and (last_meet!=i or s.clock>until+42):
			last_meet=i
			greeting=CREW[i][0]+"  ·  "+("又见面了！" if a.bond>0 else "")+("我得去"+Coast.SITES[a.dest][1]+"。" if a.visits else CREW[i][5])
			until=s.clock+4

func resident_pos(h,i):
	var site=Coast.at(STOPS[h.port])
	return site+[Vector2(-2,1),Vector2(1,1),Vector2(-1,-1),Vector2(2,0)][i%4]
