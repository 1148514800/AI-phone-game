extends RefCounted
# Only simulation receipts enter this book. Model sentences remain intentions.
const R=preload("res://registry.gd")
const Memory=preload("res://memory575.gd")
const TITLES={"venture":"走出一条安全的远行路","trade":"让货物和周转金都能回港","research":"把未知术式变成可用的知识","mentor":"把亲自学会的法术教给同伴","lead":"带领伙伴一起兑现委托","care":"守住同行者和织户的补给"}
const STATES=["open","pledged","kept","failed","expired","broken","refused","resolved"]
const KINDS=["遗迹","勘灯","委托","运单","行会","求援","转折","竞争","相遇","同行","约定"]
const DIM={"venture":["field","trip","pact"],"trade":["sale","cash","trip"],"research":["practice","field","skill","tide"],"mentor":["practice","pact","skill","field","tide"],"lead":["pact","trip","field"],"care":["relief","trip","food"]}

static func setup(g):
	var s=g.s
	if not s.has("annals"): s.annals={"serial":0,"pages":[],"people":{},"ties":{},"next":0.0,"count":{},"news":0.0}
	for id in s.folk:
		if id in s.annals.people: continue
		var role=g.council.vocation.focus(g,id)
		s.annals.people[id]={"role":role,"purpose":R.PEOPLE[id][2],"why":R.PEOPLE[id][2],"source":"起点","epoch":0,"points":0,"scores":{},"anchors":[],"turns":[],"ask":0.0,"last":0.0,"wins":0}

static func page(g,key):
	for t in g.s.annals.pages:
		if t.key==key and t.state in ["open","pledged"]: return t
	return {}

static func start(g,key,kind,ids,why,ttl=120.0):
	if not g.s.has("annals"): return {}
	var a=g.s.annals
	var t=page(g,key)
	if t: return t
	var row={"key":key,"kind":kind,"ids":ids.duplicate(),"until":g.s.clock+ttl,"state":"open","events":[],"id":a.serial+1}
	if ids.size()==2:
		var earlier=tie(g,ids[0],ids[1])
		if earlier.has("last"): row.prior=earlier.last.duplicate()
	if a.pages.size()>=60:
		for i in range(a.pages.size()-1,-1,-1):
			if a.pages[i].state not in ["open","pledged"]:
				a.pages.remove_at(i)
				break
	if a.pages.size()>=60: return {}
	a.pages.push_front(row)
	add(g,row,why,"open")
	return row

static func add(g,t,words,status="",actor="",source="现场"):
	if not t or t.state not in ["open","pledged"]: return
	var s=g.s
	var a=s.annals
	if status=="": status=t.state
	if actor!="" and actor not in t.ids: t.ids.append(actor)
	if t.kind=="求援" and status not in ["pledged","open"] and t.state=="pledged" and "player" in t.ids and s.market.track==t.ids[0]:
		s.market.track=""
		if s.navigation=="person": s.navigation="auto"
	var rows=t.events
	var text=words.left(108)
	if rows:
		var last=rows.back()
		if last.text==text and last.status==status and last.actor==actor and last.source==source: return
	if rows.size()>=12:
		rows.remove_at(1)
		rows[1].prev=rows[0].seq
	a.serial+=1
	var node={"seq":a.serial,"at":int(s.clock),"prev":0 if not rows else rows.back().seq,"text":text,"actor":actor,"source":source,"status":status}
	rows.append(node)
	t.state=status
	a.pages.erase(t)
	a.pages.push_front(t)
	a.count[status]=a.count.get(status,0)+1
	if status in ["kept","broken","failed","refused","expired","resolved"]:
		for id in t.ids:
			if id in a.people:
				var p=a.people[id]
				var detail=t.events[0].text if words.begins_with("记录于") else words
				var item={"at":node.at,"seq":node.seq,"kind":t.kind,"text":detail.left(90),"weight":5 if status in ["broken","kept"] else 4 if t.kind in ["转折","行会","求援"] else 2}
				item.outcome=status
				if t.ids.size()==2: item.peer=t.ids[1] if id==t.ids[0] else t.ids[0]
				Memory.anchor(p.anchors,item)
	if "player" in t.ids or source=="云端": g.save_next=true
	else: g.world_dirty=true

static func pair(a,b):
	return a+"|"+b if a<b else b+"|"+a

static func tie(g,a,b):
	return g.s.get("annals",{}).get("ties",{}).get(pair(a,b),{})

static func credit(g,id,role,n=1):
	if id not in g.s.annals.people: return
	var p=g.s.annals.people[id]
	p.scores[role]=p.scores.get(role,0)+n
	if p.role==role: p.points+=n

static func willing(g,id,other,r):
	if id=="player": return false
	var f=g.s.folk[id]
	var trust=f.trust.get(other,0)
	var role=g.s.annals.people[id].role
	var shared=int(other in g.s.folk and g.s.annals.people[other].role==role)
	var cost=2+r.broken*2+mini(2,r.failed)+int(f.rations==0)
	return trust>=0 and mini(r.kept,4)+trust+shared+int(R.VALUES[id].care>=8)>cost

static func outcome(g,t,status,detail,culprit=""):
	if not t or t.state not in ["open","pledged"]: return
	if status in ["kept","broken","failed"] and t.state!="pledged": return
	if status=="kept" and t.kind=="勘灯" and (not "first" in t.get("lamps",[]) or not "second" in t.get("lamps",[])): return
	var a=g.s.annals
	var parties=t.ids.duplicate()
	var impact=""
	if t.kind in ["委托","运单","同行","求援","勘灯"] and parties.size()>=2 and (status in ["kept","broken","failed","expired","refused"]):
		var x=parties[0]
		var y=parties[1]
		var key=pair(x,y)
		var r=a.ties.get(key,{"kept":0,"broken":0,"failed":0,"refused":0,"expired":0,"partners":false,"serial":0})
		var old=r.partners
		r[status]+=1
		r.serial=a.serial+1
		if status=="kept":
			r.choices={x:willing(g,x,y,r),y:willing(g,y,x,r)}
			r.partners=r.kept>=2 and r.choices[x] and r.choices[y]
			credit(g,x,"lead")
			credit(g,y,"lead")
		if status=="broken":
			r.partners=false
			var injured=y if x==culprit else x
			if injured in g.s.folk and culprit in parties:
				g.guild.remember(g,injured,"breach",g.guild.tag(culprit)+"中途撤约",culprit,-1)
				impact=" · 信任下降"
		if (status=="refused" and r.refused>=r.kept+2) or (status=="failed" and r.failed>=2+r.kept): r.partners=false
		if old!=r.partners: impact+=" · "+("成为长期搭档" if r.partners else "暂止长期合作")
		r.last={"seq":r.serial,"at":int(g.s.clock),"kind":t.kind,"result":status,"text":detail.left(76)}
		Memory.mark(r,r.last,impact)
		a.ties[key]=r
	add(g,t,detail+impact,status,culprit)

static func reliability(g,a,b):
	var r=tie(g,a,b)
	return clampi(int(r.get("partners",false))*2+r.get("kept",0)-r.get("broken",0)*3-r.get("refused",0)-mini(2,r.get("failed",0)),-5,4)

static func recall(g,id,line=""):
	return Memory.history(g.s.annals.people[id].anchors,line)

static func context(g,id,line=""):
	var p=g.s.annals.people[id]
	var live=[]
	for t in g.s.annals.pages:
		if id in t.ids and t.state in ["open","pledged"]: live.append(t.kind+" · "+t.events.back().text)
	var partners=Memory.tie_rows(g,id,line)
	var turns=p.turns.slice(-1)
	if p.turns.size()>1 and Memory.has_any(line,Memory.HISTORIC): turns.push_front(p.turns.front())
	return {"实地见闻":g.wild.testimony(g,id) if g.s.has("wild") else [],"人生志向":p.purpose,"最初心愿":R.PEOPLE[id][2],"承诺记录":partners,"上次回执":p.get("receipt",{}),"个人判断":p.why,"志向来源":p.source,"实绩":p.points,"方向":p.role,"阶段贡献":p.wins,
		"重要亲历":recall(g,id,line),"尚未解决":live.slice(0,3),"上一次转折":turns}

static func review(g,id,focus,source,why):
	var s=g.s
	var p=s.annals.people[id]
	var current=g.society.org(g,id)
	var role=focus
	var evidence=p.scores
	var owned=g.s.folk[id]
	if focus=="research" and evidence.get("mentor",0)>0 and owned.study.skills.size()>=2: role="mentor"
	if focus=="venture" and current and current.members[0]==id and current.members.size()>1 and evidence.get("lead",0)>=2: role="lead"
	if focus=="trade" and evidence.get("care",0)>0 and (R.VALUES[id].care>=8 or evidence.care>evidence.get("trade",0)): role="care"
	var reason=why.strip_edges().left(70)
	if reason=="": reason=String(p.anchors[0].text if p.anchors else R.PEOPLE[id][2])
	var changed=p.role!=role
	if not changed and source=="本地" and p.epoch>0: return
	var before=p.purpose
	var old_role=p.role
	p.role=role
	p.why=reason
	p.source=source
	p.epoch+=1
	p.last=s.clock
	p.purpose=TITLES[role]
	if source=="云端" and why.strip_edges()!="": p.purpose=why.strip_edges().left(48)
	elif role=="mentor": p.purpose="将"+g.study.NAMES[owned.study.skills.back()]+"传给需要的伙伴"
	elif role=="lead": p.purpose="带"+current.name+"的伙伴兑现委托"
	elif role=="care": p.purpose="为渡口织户和同行者筹粮" if owned.has("shore") else "为途中缺粮的人补给"
	elif role=="trade" and g.council.vocation.orders(g): p.purpose="靠送货维持生计，留意"+g.council.vocation.orders(g)[0]
	elif role=="research": p.purpose=g.guild.apprentice.PURPOSE[id]
	elif role=="venture": p.purpose=R.PEOPLE[id][2] if R.CAREER[id]=="venture" else "循着"+g.map.area(g.guild.actor(s,id).pos)+"的线索开辟新路"
	if changed:
		p.points=0
		p.wins=0
	var why_line="复盘前的亲历 · "+p.anchors[0].text if p.anchors else "截至此时共归来%d次"%owned.trips
	var turn=g.guild.tag(id)+" · "+TITLES[old_role]+" → "+TITLES[role]
	p.turns.append({"time":int(s.clock),"from":before,"to":p.purpose,"basis":why_line,"source":source})
	p.turns.back().changed=changed
	if p.turns.size()>6:
		# Keep the earliest recorded change and the two newest reviews.
		var drop=1
		for i in 5:
			if not p.turns[i].get("changed",true):
				drop=i
				break
		p.turns.remove_at(drop)
	if changed:
		var t=start(g,"turn/"+id,"转折",[id],why_line)
		add(g,t,turn,"resolved",id,source)

static func witness(g,id,key,words,peer,source):
	if not g.s.has("annals") or source!="亲历": return
	var s=g.s
	var f=s.folk[id]
	var labels={"salt":"trade","shipping":"trade","teach":"mentor","learn":"research","practice":"research","clue":"research","expedition":"venture","trace":"venture","report":"venture","share":"care","discovery":"research"}
	if key in labels: credit(g,id,labels[key])
	if key=="help" and peer=="" and "米汤" in words: credit(g,id,"care")
	if key=="lesson" and peer!="":
		credit(g,id,"mentor" if words.begins_with("教会") else "research")
	if key=="joint": credit(g,id,"research")
	if key=="notice": credit(g,id,"venture")
	if key in ["offer","pact","joint","pass"] and peer in R.ISLAND and id in R.ISLAND:
		var k="lamp/"+pair(id,peer)
		var t=page(g,k)
		if key=="offer" and t and g.s.clock>=t.until:
			outcome(g,t,"expired","约定到期，未确认共勘成果")
			t={}
		if key=="offer" and not t:
			t=start(g,k,"勘灯",[id,peer],g.guild.tag(id)+"想和"+g.guild.tag(peer)+"对照潮灯",24.0)
		elif key=="pact" and t and t.state=="open":
			t.until=f.shore.until
			add(g,t,g.guild.tag(id)+"接受，共赴双灯","pledged",id)
		elif key=="joint" and t and t.state=="pledged" and s.clock<t.until:
			var spot=f.shore.dest
			var other=s.folk[peer]
			if spot not in ["first","second"] or other.shore.dest!=spot or other.shore.partner!=id or f.shore.partner!=peer: return
			var at=preload("res://coast.gd").at(spot)
			if f.actor.pos.distance_to(at)>=2 or other.actor.pos.distance_to(at)>=2: return
			if not t.has("lamps"): t.lamps=[]
			if spot in t.lamps: return
			t.lamps.append(spot)
			add(g,t,"两人在"+("南" if spot=="first" else "北")+"灯龛对照刻度 · %d/2"%t.lamps.size(),"",id)
			if t.lamps.size()==2: outcome(g,t,"kept","双灯均已实地合校，约定兑现")
		elif key=="pass" and t: outcome(g,t,"refused",g.guild.tag(t.ids[1])+"另有打算，未成约")
	if key=="charter" and not words.begins_with("接受"): return
	if key=="expedition" and page(g,"outing/"+id):
		outcome(g,page(g,"outing/"+id),"kept",g.guild.tag(id)+words)
		return
	if key in ["race","lost","teach","discovery","share","expedition","trace","reform","leave","charter"] and peer!=id:
		if key=="share" and peer in s.folk and id>peer: return
		var kind="行会" if key in ["charter","leave","reform"] and peer!="player" else "相遇"
		var people=[id,peer] if peer in s.folk or peer=="player" else [id]
		var title=g.guild.tag(id)+" · "+words
		var line=start(g,"fact/"+str(s.market.seq),kind,people,title)
		add(g,line,"记录于"+g.map.area(g.guild.actor(s,id).pos),"resolved",id)

static func tick(g):
	var s=g.s
	var a=s.annals
	if s.clock<a.next: return
	a.next=s.clock+1.0
	for t in a.pages.duplicate():
		if not t.state in ["open","pledged"]: continue
		if t.kind=="同行" and t.state=="pledged" and g.party.id(g)!=t.ids[0]:
			outcome(g,t,"failed","途中分开，没能一起查访")
			continue
		if t.kind=="求援":
			var who=t.ids[0]
			if s.clock>=t.until:
				outcome(g,t,"failed" if t.state=="pledged" else "expired","求助时限已过，未收到约定的行粮" if t.state=="pledged" else "求助时限已过")
				continue
			if s.folk[who].rations>0:
				add(g,t,g.guild.tag(who)+"已补齐口粮，撤回求助","resolved")
				continue
			if s.clock-t.events[0].at>10:
				if help_near(g,t,who): continue
		if t.kind=="勘灯" and t.state=="pledged" and s.clock<t.until:
			for who in t.ids:
				if g.party.id(g)==who:
					outcome(g,t,"broken",g.guild.tag(who)+"已改随旅人行动，撤销共勘",who)
					break
		if t.state in ["open","pledged"] and s.clock>=t.until and t.kind not in ["运单","委托"]:
			outcome(g,t,"expired","时限已过，未确认共同成果")
	for id in s.folk:
		var f=s.folk[id]
		var p=a.people[id]
		if s.clock<30 or p.ask>s.clock or f.rations>0 or f.lost or page(g,"meal/"+id): continue
		if g.guild.actor(s,id).hp<=0 or g.party.id(g)==id: continue
		if not f.jobs and not g.tales.member(g,id) and g.guild.actor(s,id).hp>=70: continue
		p.ask=s.clock+170
		var t=start(g,"meal/"+id,"求援",[id],g.guild.tag(id)+"途中断粮，求一份行粮",80.0)
		if t and s.clock>=a.news and not preload("res://first_path.gd").focus(g) and g.in_reach(g.guild.actor(s,id).pos,14):
			a.news=s.clock+45.0
			g.notice.emit(g.guild.tag(id)+"想借一份口粮 · 公会查看见闻","click")

static func help_near(g,t,who):
	var s=g.s
	for id in s.folk:
		var f=s.folk[id]
		if id==who or f.rations<3 or f.lost or f.mate!="" or g.tales.held(g,id) or g.society.busy(g,id) or g.party.id(g)==id or id in g.guild.pending: continue
		var a=g.guild.actor(s,id)
		var b=g.guild.actor(s,who)
		if a.hp<55 or b.hp<=0 or a.pos.distance_to(b.pos)>3 or not g.clear(a.pos,b.pos): continue
		if R.VALUES[id].care+f.trust.get(who,0)+reliability(g,id,who)<7 or s.folk[who].trust.get(id,0)<-1: continue
		if "player" in t.ids: t.ids.insert(1,id)
		add(g,t,g.guild.tag(id)+"愿意匀出行粮","pledged",id)
		f.rations-=1
		deliver(g,t,who,id)
		return true
	return false

static func deliver(g,t,who,helper):
	g.s.folk[who].rations+=1
	g.guild.remember(g,who,"relief","收到"+g.guild.tag(helper)+"送来的一份行粮",helper,1)
	if helper!="player":
		g.guild.remember(g,helper,"relief","匀出一份行粮给"+g.guild.tag(who),who,1)
		credit(g,helper,"care")
	outcome(g,t,"kept",g.guild.tag(helper)+"送粮给"+g.guild.tag(who)+"，两人互助")

static func respond(g,number,action):
	var s=g.s
	for t in s.annals.pages:
		if t.id!=number or t.kind!="求援" or s.clock>=t.until or t.state not in ["open","pledged"]: continue
		var id=t.ids[0]
		var f=s.folk[id]
		if f.rations>0 or f.lost or g.guild.actor(s,id).hp<=0: return false
		var prior=s.duplicate(true)
		if action=="give" and f.trust.get("player",0)>=-1 and s.food>0 and s.p.hp>0 and g.in_reach(g.guild.actor(s,id).pos,3.2):
			if t.state=="open": add(g,t,"旅人当面答应帮忙","pledged","player")
			s.food-=1
			deliver(g,t,id,"player")
		elif action=="accept" and t.state=="open" and f.trust.get("player",0)>=-1:
			add(g,t,"旅人承诺送粮","pledged","player")
			t.until=s.clock+90
			s.market.track=id
			s.navigation="person"
		elif action=="withdraw" and t.state=="pledged" and "player" in t.ids:
			outcome(g,t,"broken","旅人撤回送粮承诺","player")
		elif action=="decline" and t.state=="open" and "player" not in t.ids:
			add(g,t,"旅人有别的安排，仍向附近伙伴求助","open","player")
		else: return false
		if g.save(): return true
		g.s=prior
		g.guild.refresh(g)
		return false
	return false

static func caps(g,id,tools):
	var s=g.s
	var f=s.folk[id]
	var p=s.annals.people[id]
	var limits={}
	if f.has("shore"):
		var a=f.shore
		if "sell" in tools and s.sea.shell_bank>0:
			limits.sale=1
			if p.role=="trade" or f.shells<3 or s.sea.stock<5: limits.cash=2
		if "labor" in tools and f.shells<=1: limits.cash=2
		if "feed" in tools and s.sea.homes.any(func(h):return h.store<3): limits.relief=2
		if "study" in tools and "tide" not in f.study.skills: limits.tide=1
		if "practice" in tools: limits.practice=g.study.NEED-f.study.xp.get("tide",0)
		if "consult" in tools: limits.pact=1
		var left=3-a.clues.size()+f.mind.heard.size()
		if left>0: limits.field=mini(3,left)
		if a.effort<=1 and "rest" in tools: limits.rest=4-a.effort if a.effort>=1 else 3
	else:
		if tools.keys().any(func(k):return k not in ["sleep","supplies","remedy"]): limits.trip=2
		if tools.keys().any(func(k):return can_learn(g,id,k)): limits.skill=1
		if "supplies" in tools and f.rations<2: limits.food=1
		if "sleep" in tools and g.guild.actor(s,id).hp<35: limits.health=3
	for k in limits.keys():
		if limits[k]<=0: limits.erase(k)
	return limits

static func meaningful(g,id,metric):
	var f=g.s.folk[id]
	if metric=="food": return f.rations<2
	if metric=="trip": return true
	if metric in DIM[g.s.annals.people[id].role]: return true
	if not f.has("shore"): return metric in ["health","food","skill","trip"]
	match metric:
		"tide","practice","field","pact": return true
		"rest": return f.shore.effort<=1
		"cash","sale": return f.shells<3 or g.s.sea.stock<5 or f.shore.salt>0
		"relief": return g.s.sea.homes.any(func(h):return h.store<3)
	return false

static func stamp(g,id,a):
	var p=g.s.annals.people[id]
	p.pending={"metric":a.metric,"target":a.target,"role":p.role,"epoch":p.epoch,"need":meaningful(g,id,a.metric)}

static func certify(g,id,a,actual):
	var p=g.s.annals.people[id]
	var b=p.get("pending",{})
	if not b: return a.metric not in ["survey","cargo"] and actual>=a.target # Existing 5.4 contract
	if actual<a.target or b.metric!=a.metric or b.target!=a.target or not b.need: return false
	p.receipt={"at":int(g.s.clock),"metric":a.metric,"base":a.base,"target":a.target,"actual":actual,"role":b.role,"origin":a.origin}
	var advances=p.role==b.role and p.epoch==b.get("epoch",-1) and a.metric in DIM[p.role] and a.metric not in ["food","pact"] and actual>=a.target
	p.receipt["long_term"]=advances
	if advances: p.wins+=1
	p.erase("pending")
	return true

static func can_learn(g,id,k):
	return (k.begins_with("book_") or k.begins_with("study_")) and k in g.guild.apprentice.ACTIONS and g.guild.apprentice.ACTIONS[k] not in g.s.folk[id].study.skills

static func reaches(g,id,c,steps):
	if not steps: return true
	var f=g.s.folk[id]
	var metric=c.metric
	if not f.has("shore"):
		if metric=="trip": return steps.any(func(k):return k not in ["sleep","supplies","remedy"])
		if metric=="skill": return steps.any(func(k):return can_learn(g,id,k))
		if metric=="food": return "supplies" in steps
		return metric=="health" and "sleep" in steps
	var links={"field":["north","south","copy"],"cash":["sell","labor"],"pact":["consult"],"tide":["study"],"sale":["sell"],"practice":["practice"],"relief":["feed"],"rest":["rest","feed"]}
	if not steps.any(func(k):return k in links.get(metric,[])): return false
	if metric=="cash":
		var net=int("labor" in steps)-int("feed" in steps)-int("rest" in steps and f.shells>0)
		if "sell" in steps:
			var salt=f.shore.salt if f.shore.salt>0 else (2 if g.s.reach.flow!="" or g.s.sea.ending=="fleet" or R.VALUES[id].trade>=8 else 1)
			net+=salt+int(g.sea.Folk.weather(g.s)==3)
			if g.s.sea.crew.find(id) in g.s.sea.club and f.shells+net>12: net-=4
		if net<=0: return false
	return true

static func history_valid(r,limit):
	return r is Dictionary and r.get("seq") is int and r.seq>0 and r.seq<limit and r.get("text") is String and r.text.length()<=76 and r.get("kind") in KINDS and r.get("result") in STATES

static func valid(s):
	if not s.has("annals"): return true
	var a=s.annals
	if not a is Dictionary or not a.get("serial") is int or not a.get("pages") is Array or a.pages.size()>60: return false
	if not a.get("people") is Dictionary or not a.get("ties") is Dictionary or not a.get("count") is Dictionary: return false
	for k in ["news","next"]:
		if not a.get(k) is float or not is_finite(a[k]): return false
	if a.serial<0 or a.people.size()!=s.folk.size(): return false
	for k in a.count:
		if k not in STATES or not a.count[k] is int or a.count[k]<0: return false
	for id in s.folk:
		var p=a.people.get(id)
		if not p is Dictionary or p.get("role") not in TITLES or not p.get("scores") is Dictionary: return false
		for k in ["purpose","why","source"]:
			if not p.get(k) is String or p[k].length()>120: return false
		for k in ["points","epoch","wins"]:
			if not p.get(k) is int or p[k]<0: return false
		if p.has("pending"):
			var b=p.pending
			if not b is Dictionary or b.get("role") not in TITLES or not b.get("need") is bool or not b.get("target") is int or not b.get("metric") is String: return false
		for k in ["ask","last"]:
			if not p.get(k) is float or not is_finite(p[k]): return false
		if not p.get("anchors") is Array or p.anchors.size()>12 or not p.get("turns") is Array or p.turns.size()>6: return false
		if p.has("receipt"):
			var receipt=p.receipt
			if not receipt is Dictionary or receipt.get("role") not in TITLES or not receipt.get("origin") is String or not receipt.get("metric") is String: return false
			for k in ["base","target","actual","at"]:
				if not receipt.get(k) is int or receipt[k]<0: return false
			if receipt.actual<receipt.target or receipt.target<=receipt.base: return false
		for turn in p.turns:
			if not turn is Dictionary or not turn.get("time") is int: return false
			if turn.has("changed") and not turn.changed is bool: return false
			for k in ["from","to","basis","source"]:
				if not turn.get(k) is String or turn[k].length()>150: return false
		for e in p.anchors:
			if not e is Dictionary or not e.get("seq") is int or not e.get("weight") is int or not e.get("text") is String: return false
			if e.get("kind") not in KINDS or e.text.length()>90 or e.seq<1 or e.seq>a.serial: return false
			if e.has("peer") and (e.peer not in R.OWNERS or e.peer==id): return false
			if e.has("outcome") and e.outcome not in Memory.OUTCOME: return false
		for k in p.scores:
			if k not in TITLES or not p.scores[k] is int or p.scores[k]<0: return false
	for key in a.ties:
		if not key is String: return false
		var peers=key.split("|")
		if peers.size()!=2 or peers[0]>=peers[1] or peers[0] not in R.OWNERS or peers[1] not in R.OWNERS: return false
		var r=a.ties[key]
		if not r is Dictionary or not r.get("partners") is bool: return false
		for k in ["kept","failed","expired","refused","broken","serial"]:
			if not r.get(k) is int or r[k]<0: return false
		if r.has("choices") and (not r.choices is Dictionary or r.choices.size()!=2 or not r.choices.keys().all(func(id):return id in peers and r.choices[id] is bool)): return false
		if r.has("last") and (not history_valid(r.last,a.serial+1) or r.last.seq!=r.serial): return false
		for mark in ["first_kept","setback"]:
			if not r.has(mark): continue
			var fact=r[mark]
			if not history_valid(fact,r.serial+1) or not fact.get("at") is int or fact.at<0: return false
			if mark=="first_kept" and fact.result!="kept" or mark=="setback" and fact.result not in ["failed","broken"]: return false
			if r[fact.result]<1: return false
	var seen={}
	var active={}
	for t in a.pages:
		if not t is Dictionary or t.get("kind") not in KINDS or t.get("state") not in STATES or not t.get("key") is String: return false
		if t.has("lamps") and (t.kind!="勘灯" or not t.lamps is Array or t.lamps.size()>2 or not t.lamps.all(func(k):return k in ["first","second"] and t.lamps.count(k)==1)): return false
		if not t.get("ids") is Array or not t.ids or not t.ids.all(func(id):return id=="player" or id in s.folk): return false
		if not t.get("events") is Array or not t.events or t.events.size()>12 or not t.get("until") is float or not is_finite(t.until): return false
		if t.has("prior") and (not t.get("id") is int or not history_valid(t.prior,t.id)): return false
		if t.kind in ["求援","同行","勘灯"] and t.ids[0] not in s.folk: return false
		if t.kind=="求援" and t.state=="pledged" and t.ids!=[t.ids[0],"player"]: return false
		if t.kind=="勘灯" and (t.ids.size()!=2 or not t.ids.all(func(id):return id in R.ISLAND)): return false
		if t.state in ["open","pledged"]:
			if active.has(t.key): return false
			active[t.key]=true
		var prev=0
		for e in t.events:
			if not e is Dictionary or not e.get("at") is int or not e.get("seq") is int or e.seq> a.serial or e.seq<=prev or e.get("prev")!=prev or seen.has(e.seq): return false
			if e.get("actor")!="" and e.get("actor") not in t.ids: return false
			if not e.get("text") is String or not e.get("source") is String or e.get("status") not in STATES: return false
			prev=e.seq
			seen[prev]=true
		if t.get("id")!=t.events[0].seq or t.state!=t.events.back().status: return false
	return true
