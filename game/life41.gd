extends RefCounted
# Compact career evidence. Money, expertise and bonds are read from their
# original ledgers, never inferred from the text shown in the journal.
const Resolve=preload("res://purpose58.gd")
const PEOPLE=preload("res://registry.gd").IDS
const CLUES={"lamp":"归灯台","mirror":"逆水镜","tree":"风弦树","choir":"沉钟合唱席"}
const SPECIALIST={"lamp":"tao","mirror":"shi","tree":"mi","choir":"xia"}
const LEADS={"lamp":"想让驿站的灯照着下一班货车","mirror":"想再查查西桥的险情","tree":"想试试风刃如何拨动树弦","choir":"想把合唱声与碑文逐一核对"}
const THREAD={"lamp":"trade","mirror":"venture","tree":"research","choir":"research"}
const SPECIAL=preload("res://registry.gd").SPECIAL

func setup(g):
	var q=g.s.society
	if not q.has("life"): q.life={"people":{},"reforms":0,"departures":0,"contests":0,"workshops":0,"reports":{}}
	for id in PEOPLE:
		if id not in q.life.people: q.life.people[id]={"reason":"","clue":"","apart":0.0,"previous":0}

static func valid(s):
	var q=s.society
	if not q.has("life"): return true # 4.0
	var d=q.life
	if not d is Dictionary or not d.get("people") is Dictionary or d.people.size()!=s.folk.size(): return false
	if not d.get("reports") is Dictionary: return false
	for k in d.reports:
		if k not in CLUES or d.reports[k] not in PEOPLE+["player"]: return false
		if k not in s.get("echo",{}).get("solved",{}): return false
	for k in ["reforms","departures","contests","workshops"]:
		if not d.get(k) is int or d[k]<0: return false
	if d.workshops>s.econ.used.book or d.workshops*2>s.econ.sent.book: return false
	for id in s.folk:
		var a=d.people.get(id)
		if not a is Dictionary or not a.get("reason") is String or a.reason.length()>48: return false
		if a.has("resolve") and not Resolve.valid(a.resolve,s.clock): return false
		if a.get("clue")!="":
			if a.get("clue") not in d.reports: return false
			var witness=d.reports[a.clue]
			if id!=(SPECIALIST[a.clue] if witness=="player" else witness): return false
		if not a.get("previous") is int or a.previous<0 or a.previous>q.serial: return false
		if not a.get("apart") is float or not is_finite(a.apart) or a.apart<0 or a.apart>s.clock: return false
	for c in q.groups:
		if c.has("reform") and (not c.reform is float or not is_finite(c.reform) or c.reform<0 or c.reform>s.clock): return false
	return true

func line(g,id):
	if id not in PEOPLE: return ""
	var a=g.s.society.life.people[id]
	if a.clue!="": return CLUES[a.clue]+" · "+LEADS[a.clue]
	if a.apart>0: return "志向与行会有分歧，正在考虑去留"
	return a.reason if a.reason!="" else g.guild.PEOPLE[id][2]

func talk(g,id):
	if id not in PEOPLE: return ""
	if g.s.has("annals") and g.s.folk[id].rations==0:
		var aid=g.Social.page(g,"meal/"+id)
		if aid: return "等你送粮" if aid.state=="pledged" else "有多的干粮吗？"
	var order=g.society.assignment(g,id)
	if order:
		if g.echo.meeting(g,id) and g.s.food>0: return "送货中 · 可分粮结缘"
		var action="装货" if order.stage=="pickup" else "送货"
		return action+" · "+g.supply.GOODS[order.good]+"×"+str(order.qty)
	if g.tales.member(g,id): return g.s.saga.event.title+" · "+g.guild.state(g,id)
	if g.tales.held(g,id): return ""
	var f=g.s.folk[id]
	if f.jobs and f.jobs[0] in g.guild.roam.MISSIONS: return "考察 · "+g.guild.LABEL[f.jobs[0]]
	if f.jobs and f.jobs[0] in g.guild.apprentice.ACTIONS: return g.guild.LABEL[f.jobs[0]].left(12)
	var a=g.s.society.life.people[id]
	if a.clue!="": return "关注"+CLUES[a.clue]+"新发现"
	if a.apart>0: return "考虑另谋出路"
	return ""

func discover(g,id,site):
	var d=g.s.society.life
	if site not in CLUES or site in d.reports or id not in PEOPLE+["player"]: return
	if site not in g.s.get("echo",{}).get("solved",{}): return
	d.reports[site]=id
	# An assistant remembers a witnessed find. Without one, the local
	# specialist hears the traveller's report instead.
	var witness=id if id!="player" else SPECIALIST[site]
	var words=("听说旅人解开" if id=="player" else "和旅人解开")+CLUES[site]+"谜题，"+LEADS[site]
	d.people[witness].clue=site
	g.guild.remember(g,witness,"discovery",words,"player",0,"驿站消息" if id=="player" else "亲历")
	g.society.entry(g,g.guild.tag(witness)+" · "+words)
	var c=g.s.careers[witness]
	c.due=minf(c.due,g.s.clock+5.0)

func priority_route(g,id):
	var s=g.s
	var key="east_reed" if g.reach.need(s.reach)=="reed" else "east_wax"
	var routes=g.guild.roam.PROFILES[id]
	if s.reach.flow=="" and key in routes: return key
	if "east_pump" in routes and s.reach.flow=="": return "east_pump"
	if "east_echo" in routes and not s.reach.rung: return "east_echo"
	if "east_cache" in routes and g.reach.gather_spots(g).any(func(pos):return pos.distance_to(g.reach.SITES.glade[0])<13): return "east_cache"
	return ""

# Rank only legal interests. A seasonal manuscript matters when the person
# still needs it, and a shortage matters only when a funded shipment exists.
func weigh(g,id):
	var s=g.s
	var f=s.folk[id]
	var c=s.careers[id]
	var v=g.council.vocation
	var charter=g.society.org(g,id)
	var score={"venture":1,"trade":0,"research":0}
	var reason={"venture":g.guild.PEOPLE[id][2],"trade":"想靠运费补足旅资","research":g.guild.apprentice.PURPOSE[id]}
	score[v.START[id]]+=3
	if g.s.has("annals") and s.clock>=110.0:
		var lived=g.s.annals.people[id].scores
		# A stack of routine bills says little about whether someone enjoys trading.
		# A signed field report, a lesson or a shared rescue carries personal weight.
		var values=g.People.R.VALUES[id]
		score.trade+=mini(3,lived.get("trade",0))*values.trade/6
		score.venture+=mini(3,lived.get("venture",0))*values.explore/5
		score.research+=mini(3,lived.get("research",0))*values.study/5
		if lived.get("mentor",0)>0:
			score.research+=mini(5,lived.mentor+values.study/3)
			reason.research="教过同伴，想把自己的术式再磨熟些"
		if lived.get("care",0)>=2 and values.care>=8:
			score.trade+=3
			reason.trade="分过粮，想把补给线维持下去"
		if lived.get("lead",0)>=2:
			score.venture+=mini(3,values.explore/3)
		if f.has("arc") and f.arc.proof.get("joint",0)>0:
			score.research+=mini(4,values.study/2)
		if f.has("arc") and f.arc.proof.get("pass",0)>f.arc.proof.get("joint",0):
			score.venture+=mini(4,values.explore/2)
			reason.venture="约人核灯未成，想先自己探路"
	var route=priority_route(g,id)
	if route!="" and route not in f.known:
		score.venture+=4
		reason.venture=g.guild.roam.PROFILES[id][route]
	var ev=s.saga.event
	if ev and (id in {"stores":["tao","mi"],"medicine":["shi","tao"],"tide":["mi","xia"],"ore":["wu","shi"]}[ev.kind] or "guard" in f.study.gear):
		score.venture+=4
		reason.venture="看过"+ev.title+"的悬赏，想去护路"
	# Two verified marks are one lesson, not an endlessly accruing XP bonus.
	var leads=s.get("wild",{}).get("notes",{}).get(id,{})
	for k in leads:
		if leads[k]==1:
			score.venture+=2
			reason.venture="在"+g.wild.SITE[k][0]+"见过印记，还想找到下一处"
		elif g.wild.SKILL[k] in g.study.skills(g,id):
			score.research+=2
			reason.research="核过"+g.wild.SITE[k][1]+"，想深研"+g.study.NAMES[g.wild.SKILL[k]]
	if f.rations<1 and f.coin<2: score.venture-=2
	var lots=s.econ.orders.filter(func(o):return o.stage=="open")
	if lots:
		score.trade+=2+mini(2,lots.size()-1)
		var lot=lots.front()
		for o in lots:
			if o.good==SPECIAL[id]:
				lot=o
				score.trade+=2
				break
		reason.trade="看过"+g.supply.NAMES[lot.dst]+"的"+g.supply.GOODS[lot.good]+"运单，想赚运费"
		if f.study.credit<3:
			score.trade+=5
			reason.trade="盘算时只剩%d灯铢，想跑商攒学费"%f.study.credit
		if f.study.credit>10: score.trade-=2
		if "trail" in f.study.gear: score.trade+=1
	else: score.trade-=4
	var site=g.study.SITES[g.study.current_site(g)]
	var spell=site[2]
	if spell not in f.study.notes and spell in g.guild.apprentice.INTERESTS[id].slice(0,2):
		score.research+=5
		reason.research="听说"+site[1]+"有星辉，想去研读"
	if f.study.credit>=3: score.research+=2
	for key in f.study.skills:
		if f.study.xp.get(key,0)>=g.study.NEED and key not in f.study.notes:
			score.research+=3
			reason.research=g.study.NAMES[key]+"已练熟，还缺进阶笔记"
			break
	if id in g.People.R.ISLAND and f.mind.completed:
		var practice=f.mind.lessons
		var v_=g.People.R.VALUES[id]
		score.venture+=mini(5,practice.get("copy",0)+int(v_.explore>=8)*2)
		score.trade+=mini(5,practice.get("sell",0)+int(v_.trade>=8)*2)
		score.research+=mini(5,practice.get("study",0)+int(v_.study>=8)*2)
	if f.has("arc"):
		var proof=f.arc.proof
		if proof.get("expedition",0)>0:
			score.venture+=mini(4,proof.expedition*2)
			if score.venture>=5: reason.venture="和旅人核过潮纹，还想多走几处"
		if proof.get("joint",0)>0 and v.capacity(g,id)>0:
			score.research+=mini(4,proof.joint)
			reason.research="合校过潮灯，想从实地的读数再走一步"
	if charter:
		var aim=g.society.AIM.find_key(charter.goal)
		score[aim]+=1
	# An achievement completes one assignment, not a reason to abandon
	# a vocation. Real shortages and discoveries remain free to win.
	if s.has("annals") and s.clock>=240:
		var direction=Resolve.DIRECTION[s.annals.people[id].role]
		score[direction]+=2
		if v.progress(g,id)>0: score[c.focus]+=1
		elif c.serial>0: score[c.focus]-=2
	elif v.progress(g,id)>=v.target(g,id): score[c.focus]-=4
	elif v.progress(g,id)>0: score[c.focus]+=2
	elif c.serial>0: score[c.focus]-=3
	var clue=s.society.life.people[id].clue
	if clue!="":
		var key=THREAD[clue]
		score[key]+=10
		reason[key]=CLUES[clue]+" · "+LEADS[clue]
	if v.capacity(g,id)==0: score.erase("research")
	var best="venture"
	for key in score:
		if score[key]>score[best]: best=key
	return [best,reason[best]]

func record(g,id,key,source,why):
	var a=g.s.society.life.people[id]
	a.reason=why if source=="本地" and why!="" else source+"决定 · "+g.council.vocation.GOALS[key]
	a.clue=""

func affinity(g,a,b):
	var fa=g.s.folk[a]
	var fb=g.s.folk[b]
	if fa.trust.get(b,0)<0 or fb.trust.get(a,0)<0: return -100
	var rel=g.s.saga.links.get(a+"_"+b,{})
	var trust=mini(4,fa.trust.get(b,0)+fb.trust.get(a,0))
	var score=trust+g.Social.reliability(g,a,b)+mini(3,rel.get("shared",0))-mini(4,rel.get("rival",0))
	if g.s.careers[a].focus==g.s.careers[b].focus: score+=6
	if rel.get("deals",0) and "trade" in [g.s.careers[a].focus,g.s.careers[b].focus]: score+=2
	if rel.get("mentor",[]) and g.s.careers[a].focus=="research": score+=3
	return score

func founder(g,id):
	var s=g.s
	match s.careers[id].focus:
		"research": return s.folk[id].study.notes.size()+s.folk[id].study.skills.size()
		"trade": return 2*s.society.trips[id]+s.folk[id].study.credit+mini(3,s.folk[id].rations)
	return s.folk[id].trips+s.folk[id].study.gear.size()+int(s.folk[id].rations>0)

func found_pair(g,ids):
	var best=5
	var pair=[]
	for a in ids:
		for b in ids:
			if a==b: continue
			var pa=g.guild.actor(g.s,a).pos
			var pb=g.guild.actor(g.s,b).pos
			if pa.distance_to(pb)>6 or not g.clear(pa,pb): continue
			var n=affinity(g,a,b)
			if n<=best: continue
			best=n
			pair=[a,b] if founder(g,a)>=founder(g,b) else [b,a]
	if not pair: return
	var c=g.society.create(g,pair[0])
	g.society.enroll(g,c,pair[1])
	var shared=g.s.saga.links.get(pair[0]+"_"+pair[1],{}).get("shared",0)
	var reason="曾同行%d次"%shared if shared else "都想专心"+g.council.vocation.NAMES[g.s.careers[pair[0]].focus]
	g.society.entry(g,g.guild.tag(pair[0])+"与"+g.guild.tag(pair[1])+reason+"，共建"+c.name)

func review(g,c):
	var s=g.s
	if c.members[0]=="player": return
	var leader=c.members[0]
	if not g.tales.at_rest(g,leader) or g.tales.held(g,leader): return
	if s.clock-c.get("reform",c.formed)<180: return
	var votes={}
	for id in c.members:
		if id=="player": continue
		var key=s.careers[id].focus
		votes[key]=votes.get(key,0)+1
	var key=s.careers[leader].focus
	for k in votes:
		if votes[k]>votes[key]: key=k
	if votes[key]*2<c.members.size() or g.society.AIM[key]==c.goal: return
	var old=c.goal
	c.goal=g.society.AIM[key]
	c.reform=float(s.clock)
	s.society.life.reforms+=1
	for who in c.members:
		if who!="player": s.society.life.people[who].apart=0.0
	g.society.entry(g,c.name+"有%d人志在"%votes[key]+g.council.vocation.NAMES[key]+"，从"+old+"改为"+c.goal)
	g.guild.remember(g,leader,"reform",c.name+"改为"+c.goal)

func parting(g,c,id):
	var s=g.s
	var a=s.society.life.people[id]
	if c.members.size()==1 and s.clock-s.society.joined[id]>300 and c.goal!=g.society.AIM[s.careers[id].focus] and s.clock-c.last>110: return "久未结伴，重找同行"
	if c.members.any(func(peer):return peer!=id and s.folk[id].trust.get(peer,0)<=-2): return "与团员失和"
	if g.society.AIM[s.careers[id].focus]==c.goal or c.members.size()==1:
		a.apart=0.0
		return ""
	if s.clock-c.last>310: return "行会久无进展"
	if a.apart==0.0: a.apart=float(s.clock)
	var friends=0
	for peer in c.members:
		if peer!=id: friends=maxi(friends,s.folk[id].trust.get(peer,0))
	var wait=100+8*friends+15*int(c.fund>=c.members.size())
	if s.clock-a.apart>=wait: return "想专心"+g.council.vocation.NAMES[s.careers[id].focus]+"，与宗旨不合"
	return ""

func contest(g,o,winner,other):
	var d=g.s.society.life
	d.contests+=1
	var text=g.guild.tag(other)+"与"+g.guild.tag(winner)+"争取运单，"+g.guild.tag(winner)+"获托"
	g.Social.add(g,g.Social.page(g,"ship/"+str(o.id)),text)
	var contest=g.Social.start(g,"bid/"+str(o.id),"竞争",[winner,other],text)
	g.Social.add(g,contest,"争的是"+g.supply.GOODS[o.good]+" · 运单%d"%o.id,"resolved",winner)
	for pair in [[winner,other],[other,winner]]:
		g.tales.link(g,pair[0],pair[1]).rival+=1
	g.society.entry(g,g.guild.tag(other)+"和"+g.guild.tag(winner)+"竞接第%d单，"%o.id+g.guild.tag(winner)+"接下"+g.supply.GOODS[o.good])

# The last leg of a book shipment can include a practical demonstration.
# Only arrived, unreserved stock is consumed. Room for returns stays locked.
func unpack(g,o):
	if o.good!="book" or o.dst!="home" or o.stage!="carry": return
	var s=g.s
	var e=s.econ
	if e.shops.home.stock.book<1 or g.supply._room(e,"home","meal")<1: return
	if e.used.book>=2*e.shifts: return
	for id in o.crew:
		if id=="player": continue
		var c=g.society.org(g,id)
		if s.careers[id].focus!="research" and c.get("goal")!=g.society.AIM.research: continue
		var p=s.folk[id].study
		for key in p.notes:
			if key not in p.skills: continue
			e.shops.home.stock.book-=1
			e.shops.home.stock.meal+=1
			e.used.book+=1
			e.made.meal+=1
			e.shops.home.unsold=mini(g.supply.STOCK_FOR_LOCALS,e.shops.home.unsold+7)
			s.society.life.workshops+=1
			var words="在驿站用术书1本备粮1份"
			if p.xp.get(key,0)<g.study.NEED:
				g.study.practice(g,id,key)
				words+="，练习"+g.study.NAMES[key]+"一次"
			g.society.entry(g,g.guild.tag(id)+words)
			g.guild.remember(g,id,"workshop",words)
			return
