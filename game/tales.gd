extends RefCounted
# One live guild notice. A promise reserves people, never loot or knowledge.
const IDS=preload("res://registry.gd").IDS
const LABEL={"medicine":"西桥护药","stores":"山道运粮","tide":"铃林扫潮","ore":"石滩清障"}
const SPOTS={"medicine":Vector2(14,88),"stores":Vector2(48,83),"tide":Vector2(96,83),"ore":Vector2(29,84)}
const CLOCKS=["next","seek"]
var scan=0.0

func setup(g):
	if g.s.has("saga") and not g.s.has("society"):
		var d=g.s.saga.dialog
		if d and d.step!="open": d.line=g.council.parley.terms(g,d,d.offer,d.split)
	if not g.s.has("saga"):
		g.s.saga={"log":[],"links":{},"event":{},"dialog":{},"team":{},"seq":0,"serial":0,
			"refused":0,"next":g.s.clock+0.4,"seek":0.0,"prev":"","completed":0,"chronicle":[]}

func member(g,id):
	var saga=g.s.get("saga")
	if not saga or not saga.team: return false
	return saga.team.player if id=="player" else id in saga.team.ids

func held(g,id):
	if g.currents.held(g,id): return true
	if g.society.busy(g,id): return true
	var saga=g.s.get("saga")
	if not saga: return false # Guild also refreshes during new-world setup.
	if saga.team and member(g,id): return true
	var d=saga.dialog
	return not d.is_empty() and (id==d.a or id==d.b)

func log_event(g,text,source="现场",who=""):
	var q=g.s.saga
	q.log.push_front({"at":g.s.clock,"text":text.left(68),"source":source,"who":who})
	if q.log.size()>60: q.log.pop_back()
	if who=="player" or member(g,"player") or source=="云端": g.save_next=true
	else: g.world_dirty=true

func link(g,id,peer):
	var key=id+"_"+peer
	if not key in g.s.saga.links:
		g.s.saga.links[key]={"shared":0,"mentor":[],"deals":0,"rival":0}
	return g.s.saga.links[key]

func history(g,id):
	var lines=[]
	for peer in IDS+["player"]:
		var rel=g.s.saga.links.get(id+"_"+peer,{})
		if not rel: continue
		var detail=[]
		if rel.mentor: lines.append(g.guild.tag(id)+"向"+g.guild.tag(peer)+"学会"+"、".join(rel.mentor.map(func(k):return g.study.NAMES[k])))
		if rel.shared: detail.append("一同完成%d单"%rel.shared)
		if rel.deals: detail.append("换粮%d次"%rel.deals)
		if rel.rival: detail.append("竞争%d次"%rel.rival)
		if detail: lines.append(g.guild.tag(peer)+" "+"，".join(detail))
	for e in g.s.saga.chronicle:
		if id in e.awards:
			lines.append("最近完成"+e.title+"，分得%d灯铢"%e.awards[id])
			break
	return "。".join(lines)

func willing(g,teacher,student,key):
	if teacher=="player": return true
	var f=g.s.folk[teacher]
	var trust=f.trust.get(student,0)
	if trust<0 or g.council.blocked(g,teacher): return false
	if key in g.study.skills(g,student): return trust>=2
	if key!=g.study.START[teacher] and trust<2: return false
	var known=g.s.saga.links.get(student+"_"+teacher,{}).get("mentor",[])
	return not known or trust>=2+known.size()

func taught(g,teacher,student,key):
	var rel=link(g,student,teacher)
	if key not in rel.mentor:
		rel.mentor.append(key)
		g.currents.road.record(g,teacher,"aid","teach")
		g.currents.road.tutor(g,teacher,student,key)
	log_event(g,g.guild.tag(student)+"向"+g.guild.tag(teacher)+"学会"+g.study.NAMES[key],"现场",teacher)

func can_teach(g,a,b,key):
	if a not in IDS or b not in IDS or a==b: return false
	var x=g.guild.actor(g.s,a)
	var y=g.guild.actor(g.s,b)
	return x.hp>0 and y.hp>0 and x.pos.distance_to(y.pos)<=4.5 and g.clear(x.pos,y.pos) and key in g.study.skills(g,a) and key not in g.study.skills(g,b) and willing(g,a,b,key) and g.s.folk[b].trust.get(a,0)>=0

func goal(g):
	var q=g.s.saga
	var t=q.team
	if not q.event: return g.story_target()
	if t and t.player:
		if t.phase=="return": return ["小队返驿",g.guild.LOC.report]
		if t.phase=="prep": return ["小队备战",g.guild.LOC.report]
		if t.lead!="player" and not g.in_reach(g.guild.actor(g.s,t.lead).pos,6):
			return ["跟上"+g.guild.tag(t.lead),g.guild.actor(g.s,t.lead).pos]
	for code in q.event.foes:
		var mob=g.by_id(code)
		if mob!=null and mob.hp>0: return [q.event.title,mob.pos]
	return ["小队返驿",g.guild.LOC.report]

func post(g):
	var s=g.s
	var q=s.saga
	if s.society.reserve<48:
		q.next=s.clock+20
		return
	var options=[]
	if s.reach.alarm==2 and s.reach.flow=="": options.append("tide")
	if s.market.medicine<2: options.append("medicine")
	if s.camp_stock<3 or s.folk.tao.rations<3: options.append("stores")
	if s.reach.seen.has("glade") or s.market.herbs>=2 or s.garden.charted: options.append("ore")
	if options.size()>1: options.erase(q.prev)
	if not options:
		q.next=s.clock+16
		return
	var k=options.front()
	if "stores" in options and (s.camp_stock<2 or g.reach.need(s.reach)=="hive"): k="stores"
	if "ore" in options and s.econ.shops.smith.stock.ore==0 and s.econ.shops.home.stock.ore<=2: k="ore"
	if "tide" in options: k="tide"
	var reason={"medicine":"驿站只剩%d份药，清出药圃补药"%s.market.medicine,
		"stores":"火塘存粮%d份，护送驿站补给"%s.camp_stock if s.camp_stock<3 else "陶茵缺粮，护送驿站补给",
		"tide":"风轮未复，荧刺蛾沿营地扩散","ore":"发现石滩兽迹，打通铁铺矿道"}[k]
	q.serial+=1
	var at=g.map.safe(SPOTS[k])
	var e={"serial":q.serial,"title":LABEL[k],"why":reason,"kind":k,"at":at,
		"foes":[],"kills":{},"purse":8 if k in ["tide","ore"] else 6,"posted":s.clock}
	q.event=e
	q.seek=s.clock+0.4
	for i in (3 if e.purse==8 else 2):
		var code="notice_%d_%d"%[q.serial,i]
		var mob=g.make_enemy(code,at+Vector2(i*2-1,i%2),false,110 if i==0 else 90)
		if i==1 or k=="tide": mob.breed="moth"
		elif k=="ore": mob.breed="warden"
		s.monsters.append(mob)
		e.foes.append(code)
	log_event(g,e.title+" · "+reason,"公会")
	if s.clock>10 and not preload("res://first_path.gd").focus(g): g.notice.emit("公会 · "+e.title+"　可查看小队委托","collect")

func at_rest(g,id):
	if g.currents.held(g,id): return false
	if id not in IDS or g.society.busy(g,id) or g.party.id(g)==id or g.council.blocked(g,id) or id in g.guild.pending: return false
	var f=g.s.folk[id]
	var a=g.guild.actor(g.s,id)
	return not f.jobs and not f.lost and f.mate=="" and a.hp>=45 and a.hurt<=0 and g.enemy(a.pos,6)==null

func seek(g):
	var s=g.s
	var q=s.saga
	q.seek=s.clock+1.5
	var best=-1000
	var pair=[]
	for a in IDS:
		if a in g.People.R.ISLAND and s.clock<s.folk[a].at: continue
		if not at_rest(g,a): continue
		var f=s.folk[a]
		var pos=g.guild.actor(s,a).pos
		if pos.distance_to(g.guild.LOC.report)>13: continue
		for b in IDS:
			if b in g.People.R.ISLAND and s.clock<s.folk[b].at: continue
			if a==b or not at_rest(g,b): continue
			var dist=pos.distance_to(g.guild.actor(s,b).pos)
			if dist>10: continue
			var p=s.folk[b]
			var score=f.trust.get(b,0)+p.trust.get(a,0)-dist*0.4
			var charter=g.society.org(g,a)
			if charter and b in charter.members: score+=5.0 if charter.goal=="护路清障" else 2.0
			if q.serial==1 and s.clock<15:
				# Leave the initial apothecary pair and the story companion free.
				if a not in ["wu","tao"] or b not in ["wu","tao"]: continue
			if p.study.skills and p.study.skills[0] in g.guild.apprentice.INTERESTS[a].slice(0,2): score+=3
			if (q.event.kind in ["medicine","stores"] and a=="tao") or (q.event.kind in ["tide","ore"] and a=="wu"): score+=3
			if q.serial==1 and s.clock<15:
				# Supplies come first when the herbs grow beyond the mill.
				# On the near bank, a scout who can teach wind magic has the edge.
				var near_herb=g.reach.gather_spots(g).any(func(pt):return pt.x<g.reach.SITES.mill[0].x)
				if near_herb and "gale" in f.study.skills and "gale" not in p.study.skills: score+=8
				if not near_herb and f.rations>1 and p.rations==0 and p.coin>0: score+=8
			else:
				if s.careers[a].focus=="venture": score+=4
				if s.careers[b].focus=="venture": score+=2
				if f.study.credit<3: score+=3
				if q.event.kind=="tide" and "spike" in f.study.skills: score+=2
				if f.rations+p.rations>=2: score+=2
				score-=2*q.links.get(a+"_"+b,{}).get("rival",0)
			score-=3*q.links.get(a+"_"+b,{}).get("shared",0)
			if score>best:
				best=score
				pair=[a,b]
	if not pair: return
	q.seq+=1
	q.dialog={"a":pair[0],"b":pair[1],"offer":"","step":"open","split":"equal","ready":s.clock+20.0,
		"until":s.clock+20.0,"line":"","source":"","seq":q.seq}
	for id in pair: s.folk[id].agenda+=1
	g.world_dirty=true

func speaker(g):
	var s=g.s
	var d=s.saga.dialog
	if not d or all_fallen(g) or s.clock<d.ready or s.clock>=d.until: return ""
	var a=g.guild.actor(s,d.a)
	var b=g.guild.actor(s,d.b)
	if a.pos.distance_to(b.pos)>4.5 or not g.clear(a.pos,b.pos): return ""
	return d.b if d.step=="reply" else d.a

func release(g):
	var s=g.s
	var q=s.saga
	if not q.dialog: return
	var pending=g.Social.page(g,"team/"+str(q.serial))
	if pending and pending.state=="open": g.Social.outcome(g,pending,"expired","商议中止，未订立约定")
	for id in [q.dialog.a,q.dialog.b]:
		s.folk[id].agenda+=1
		g.guild.pending.erase(id)
	q.dialog={}
	q.seek=s.clock+12
	g.world_dirty=true

func advance_dialog(g,dt):
	var s=g.s
	var d=s.saga.dialog
	var a=g.guild.actor(s,d.a)
	var b=g.guild.actor(s,d.b)
	if s.clock>=d.until or a.hp<35 or b.hp<35 or g.council.blocked(g,d.a) or g.council.blocked(g,d.b):
		g.Social.outcome(g,g.Social.page(g,"team/"+str(s.saga.serial)),"expired","商议中止，未订立约定")
		log_event(g,"商议中止，未订立约定")
		release(g)
		return
	if d.until==d.ready:
		if a.pos.distance_to(b.pos)>2.8 or not g.clear(a.pos,b.pos):
			g.guild.walk_to(g,a,b.pos,dt*3.6)
			return
		d.ready=s.clock
		d.until=s.clock+24.0
		log_event(g,g.guild.tag(d.a)+"找到"+g.guild.tag(d.b)+"商议"+s.saga.event.title,"现场",d.a)
	var id=speaker(g)
	if id=="" or s.clock<d.ready+4.0 or g.guild.pending.get(id,0)>s.clock or g.council.parley.waiting(g,id): return
	var choice=g.council.parley.local_choice(g,id)
	if choice=="": release(g)
	else: answer(g,id,choice,"","本地")

func answer(g,id,choice,say,source):
	var s=g.s
	var q=s.saga
	var d=q.dialog
	if not d or id!=speaker(g) or q.team: return false
	var opts=g.council.parley.options(g,id)
	if choice not in opts: return false
	var old=s.duplicate(true)
	var peer=d.b if d.a==id else d.a
	var body=g.council.parley.spoken(g,id,choice,say)
	g.guild.pending.erase(id)
	g.council.log_choice(g,id,"field",choice,source,body)
	log_event(g,g.guild.tag(id)+" → "+g.guild.tag(peer)+" · "+body,source,id)
	s.folk[id].agenda+=1
	var thread=g.Social.start(g,"team/"+str(q.event.serial),"委托",[d.a,d.b],q.event.title+" · "+q.event.why)
	var agreement=g.guild.tag(id)+" → "+g.guild.tag(peer)+" · "+body
	if choice=="decline": g.Social.outcome(g,thread,"refused",agreement)
	else: g.Social.add(g,thread,agreement,"pledged" if choice=="agree" else "open",id,source)
	if choice=="decline":
		s.folk[id].refuse=s.clock+35
		g.guild.remember(g,id,"refusal","未与"+g.guild.tag(peer)+"结伴",peer)
		release(g)
	elif choice=="agree":
		var f=s.folk[d.a]
		var p=s.folk[d.b]
		if d.offer.begins_with("teach_"):
			var key=d.offer.trim_prefix("teach_")
			if not can_teach(g,d.a,d.b,key) or not g.study.learn(g,d.b,key):
				g.s=old
				g.guild.refresh(g)
				return false
			p.focus_skill=key
			taught(g,d.a,d.b,key)
			g.Social.add(g,thread,g.guild.tag(d.b)+"当场学会了"+g.study.NAMES[key],"",d.b)
			g.guild.remember(g,d.b,"lesson","向"+g.guild.tag(d.a)+"学会"+g.study.NAMES[key],d.a,1)
			g.guild.remember(g,d.a,"lesson","教会"+g.guild.tag(d.b)+g.study.NAMES[key],d.b,1)
		elif d.offer=="barter":
			f.rations-=1
			p.rations+=1
			f.coin+=1
			p.coin-=1
			g.Social.add(g,thread,g.guild.tag(d.b)+"付一枚铜钱，收到一份行粮","",d.b)
			for who in [d.a,d.b]:
				var other=d.b if who==d.a else d.a
				var give="1份干粮" if who==d.a else "1枚铜钱"
				var take="1枚铜钱" if who==d.a else "1份干粮"
				link(g,who,other).deals+=1
				g.guild.remember(g,who,"deal","用"+give+"向"+g.guild.tag(other)+"换回"+take,other,1)
				s.folk[who].mem.back().swap={"对方":g.guild.tag(other),"交出":give,"换回":take}
		release(g)
		start(g,[d.a,d.b],d.a,d.split)
	elif choice=="counter":
		d.step="counter"
		d.split="equal" if d.split=="lead" else "lead"
	else:
		d.step="reply"
		d.offer=choice
		d.split="lead" if choice=="claim" else "equal"
	if q.dialog:
		d.line=body.left(80)
		d.source=source
		d.ready=s.clock
		d.until=s.clock+24
	if not g.save():
		g.s=old
		g.guild.refresh(g)
		return false
	g.guild.refresh(g)
	if q.team and g.party.id(g)=="":
		g.notice.emit(g.guild.tag(q.team.lead)+"邀你去"+q.event.title+" · 公会查看小队","collect")
	return true

func start(g,ids,lead,split):
	var s=g.s
	var q=s.saga
	q.team={"ids":ids.duplicate(),"lead":lead,"player":lead=="player","hits":{},"phase":"prep","split":split,"since":s.clock}
	for id in ids:
		var f=s.folk[id]
		f.agenda+=1
		f.revision+=1
		f.stance=""
		g.guild.remember(g,id,"band","参加"+g.guild.tag(lead)+"领队的"+q.event.title)
	var names="、".join(ids.map(func(i):return g.guild.tag(i)))
	log_event(g,names+"结伴 · "+g.guild.tag(lead)+"带队 · "+g.council.parley.split_text(split),"公会",lead)
	g.guild.refresh(g)

func can_recruit(g,id):
	var s=g.s
	var q=s.saga
	var t=q.team
	if not q.event or all_fallen(g) or g.party.id(g)!="" or s.p.hp<=0: return false
	if t and (t.lead!="player" or t.phase!="prep" or t.ids.size()>=3): return false
	if held(g,id) or not at_rest(g,id) or not g.society.accept(g,id): return false
	return s.folk[id].trust.get("player",0)>=0 and g.in_reach(g.guild.actor(s,id).pos,9)

func can_join(g):
	var s=g.s
	var q=s.saga
	var t=q.team
	if not t or t.player or g.society.busy(g,"player") or t.phase=="return" or all_fallen(g) or q.refused==q.serial or g.party.id(g)!="" or s.p.hp<=0 or t.ids.size()>3: return false
	for id in t.ids:
		if s.folk[id].trust.get("player",0)<0 or g.council.blocked(g,id): return false
	for id in t.ids:
		var a=g.guild.actor(s,id)
		if a.hp>0 and g.in_reach(a.pos,5): return true
	return false

func abandon(g):
	var t=g.s.saga.team
	if not t.get("player",false): return
	g.s.navigation="auto"
	if t.lead=="player" and not t.hits and not all_fallen(g):
		finish(g,false)
	else:
		if t.lead=="player":
			t.lead=t.ids[0]
		t.departed=true
		t.player=false
		t.present=false
		t.hits.erase("player")
		g.s.saga.refused=g.s.saga.serial
		for who in t.ids: g.s.folk[who].agenda+=1
		g.Social.add(g,g.Social.page(g,"team/"+str(g.s.saga.serial)),"旅人离开小队，其余人继续","", "player")
		log_event(g,"旅人离开小队，其余人继续原计划")

func command(g,op):
	var s=g.s
	var q=s.saga
	var t=q.team
	if not q.event: return false
	var old=s.duplicate(true)
	var msg=""
	if op=="track":
		s.navigation="saga"
		msg="已追踪"+q.event.title
	elif op=="join" and can_join(g):
		t.player=true
		for id in t.ids: s.folk[id].agenda+=1
		s.navigation="saga"
		msg="加入"+g.guild.tag(t.lead)+"的小队 · 跟上领队"
		g.Social.add(g,g.Social.page(g,"team/"+str(q.serial)),msg,"","player")
		log_event(g,"旅人加入"+g.guild.tag(t.lead)+"的小队","现场","player")
	elif op=="decline" and t and not t.player and t.phase!="return" and q.refused!=q.serial:
		q.refused=q.serial
		msg="婉拒同行，队伍自行出发"
		log_event(g,msg,"现场","player")
	elif op.begins_with("lead_") and can_recruit(g,op.trim_prefix("lead_")):
		var id=op.trim_prefix("lead_")
		if not t:
			release(g)
			start(g,[id],"player","equal")
		else:
			t.ids.append(id)
			s.folk[id].agenda+=1
			s.folk[id].revision+=1
			g.guild.remember(g,id,"band","加入旅人的"+q.event.title)
		s.navigation="saga"
		msg=g.guild.tag(id)+"加入队伍"
		log_event(g,msg,"现场",id)
	elif op=="depart" and t.get("lead","")=="player" and t.phase=="prep":
		if s.food<1 or not g.in_reach(g.guild.LOC.report,8): return g.society.deny(g,"请先补足一份干粮，并在折枝驿集合")
		if g.society.prepared(g):
			t.phase="out"
			t.started32=s.clock
			msg="行粮备齐 · 带队出发"
		else:
			t.requested=true
			msg="队员正在备粮，回到柜台等大家到齐"
		s.navigation="saga"
		log_event(g,msg,"现场","player")
	elif op=="leave" and t.get("player",false):
		abandon(g)
		msg="已退出小队"
	elif op=="watch" and t and t.lead!="player":
		if g.enemy(s.p.pos,8)!=null: return false
		g.guild.watch=t.lead
		return true
	else: return false
	var ok=g.commit(old,"",msg)
	g.guild.refresh(g)
	return ok

func fell(g,m,who):
	var e=g.s.saga.event
	if not e or m.id not in e.foes: return false
	if who=="" and g.party.id(g)!="": who=g.party.id(g)
	if who in IDS or who=="player":
		e.kills[who]=e.kills.get(who,0)+1
		log_event(g,g.guild.tag(who)+"击退"+g.guild.enemy_name(m)+" · "+e.title,"现场",who)
	g.save_next=true
	return true

func all_fallen(g):
	for key in g.s.saga.event.foes:
		var m=g.by_id(key)
		if m==null or m.hp>0: return false
	return true

func effect(g,e):
	var s=g.s
	match e.kind:
		"stores":
			s.camp_stock=maxi(3,s.camp_stock)
			s.folk.tao.rations+=2
			return "火塘补满，陶茵得两份行粮"
		"medicine":
			s.market.medicine+=2
			s.market.patch=maxi(s.market.patch,2)
			return "驿站添两份药，药圃恢复"
		"tide":
			var tide=g.by_id("tide")
			if tide!=null: tide.hp=0
			if s.reach.flow!="": return "风轮已经复明，林道恢复安全"
			s.reach.alarm=1
			s.reach.matures=s.clock+210
			return "夜潮退去，林道暂时安全"
		_:
			for id in e.kills:
				if id=="player": s.pack.append("ore_band"+str(e.serial))
				else: s.folk[id].bag.append("ore_band"+str(e.serial))
			return "击杀者各得一块矿石"

func finish(g,won):
	var s=g.s
	var q=s.saga
	var e=q.event
	var t=q.team
	if not e or (won and not all_fallen(g)): return
	if not won and not t: return
	var ids=t.get("ids",[])
	var players=ids.duplicate()
	if t.get("player",false) and t.get("present",false): players.append("player")
	var exhausted=not won and all_fallen(g)
	var together=won and t and (not t.hits.is_empty() or players.any(func(id):return id in e.kills))
	if not together: players.clear()
	for id in e.kills:
		if id=="player" and t.get("departed",false): continue
		if id not in players and won: players.append(id)
	var awards={}
	if won and players and g.society.draw(g,e.purse,false,true):
		var extra=1 if together and t.split=="lead" and t.lead in players else 0
		var portion=floori(float(e.purse)/(players.size()+extra))
		var left=e.purse
		for id in players:
			awards[id]=portion*(2 if extra and id==t.lead else 1)
			left-=awards[id]
		var hits=t.get("hits",{})
		players.sort_custom(func(a,b):return hits.get(a,e.kills.get(a,0))>hits.get(b,e.kills.get(b,0)))
		for i in left: awards[players[i%players.size()]]+=1
		for id in players:
			if id=="player":
				s.reach.credit+=awards[id]
				g.record("notice_"+str(e.serial),e.title+" · 领到%d灯铢"%awards[id])
			else:
				var f=s.folk[id]
				f.study.credit+=awards[id]
				f.xp+=2
				f.trips+=1
				g.guild.remember(g,id,"notice",e.title+" · 分得%d灯铢"%awards[id])
	if won or exhausted:
		# A failed return closes a cleared threat without paying a second solo bounty.
		var team_members=ids.duplicate()
		if t.get("player",false) and t.get("present",false): team_members.append("player")
		for id in team_members:
			for other in players:
				if id==other: continue
				var rel=link(g,id,other)
				var shared=together and other in team_members
				if shared: rel.shared+=1
				else:
					rel.rival+=1
					if other not in team_members: link(g,other,id).rival+=1
				if id!="player":
					g.guild.remember(g,id,"allies" if shared else "race",("与"+g.guild.tag(other)+"合力完成" if shared else g.guild.tag(other)+"抢先清敌 · ")+e.title,other,1 if shared else -1)
		if together: g.society.on_party(g,team_members)
		var result=effect(g,e)
		var amounts=[]
		for id in awards: amounts.append(g.guild.tag(id)+str(awards[id]))
		q.completed+=1
		q.chronicle.push_front({"serial":e.serial,"title":e.title,"lead":t.get("lead",""),"at":s.clock,
			"result":result,"hits":t.get("hits",{}).duplicate(),"awards":awards,"kills":e.kills.duplicate(),"split":t.get("split","equal")})
		if q.chronicle.size()>36: q.chronicle.pop_back()
		log_event(g,e.title+" · "+result,"公会")
		log_event(g,("分配灯铢 · "+"、".join(amounts)) if amounts else "未完成返程，公会收回赏金","公会")
		if "player" in awards or not preload("res://first_path.gd").focus(g):
			g.notice.emit(e.title+"完成 · "+("获得%d灯铢"%awards.player if "player" in awards else result),"success")
		q.prev=e.kind
		q.next=s.clock+65
		q.event={}
		s.monsters=s.monsters.filter(func(m):return m.id not in e.foes)
		release(g)
	else:
		log_event(g,"队伍解散 · "+e.title+"仍可接取","公会")
		q.seek=s.clock+20
	var thread=g.Social.page(g,"team/"+str(e.serial))
	if thread:
		var paid=together and not ids.is_empty() and ids.all(func(w):return awards.has(w))
		var sums=[]
		for who in awards: sums.append(g.guild.tag(who)+str(awards[who]))
		var receipt="分得灯铢 · "+"、".join(sums) if sums else "未能共同交差"
		g.Social.outcome(g,thread,"kept" if paid else "failed",e.title+" · "+receipt)
	for id in ids:
		var f=s.folk[id]
		f.agenda+=1
		f.revision+=1
		f.at=s.clock+8
		if g.guild.actor(s,id).hp<45 or not won:
			f.mission="sleep"
			f.jobs=["sleep"]
			f.work=0.0
	if s.navigation=="saga": s.navigation="auto"
	q.team={}
	g.guild.refresh(g)
	g.save_next=true

func tick(g,dt):
	var s=g.s
	var q=s.saga
	if not q.event:
		if s.clock>=q.next: post(g)
		return
	if q.team:
		var t=q.team
		if not t.hits and q.event.kills and all_fallen(g) and not t.ids.any(func(id):return id in q.event.kills) and not (t.player and "player" in q.event.kills):
			finish(g,true)
			return
		# A third willing expedition member can sign on for a dangerous contract.
		if t.phase=="prep" and t.lead!="player" and t.ids.size()==2 and q.event.purse==8 and s.clock>=scan and not all_fallen(g):
			scan=s.clock+0.75
			for id in IDS:
				if id in t.ids or not at_rest(g,id) or g.guild.actor(s,id).pos.distance_to(g.guild.actor(s,t.lead).pos)>4.5: continue
				var f=s.folk[id]
				if f.trust.get(t.lead,0)<0 or f.rations<1 or f.trips<1: continue
				t.ids.append(id)
				f.agenda+=1
				f.revision+=1
				g.guild.remember(g,id,"band","增援"+q.event.title,t.lead)
				log_event(g,g.guild.tag(id)+"带粮加入"+g.guild.tag(t.lead)+"的小队","本地",id)
				break
		return
	if s.clock>=scan:
		scan=s.clock+0.25
		if all_fallen(g):
			finish(g,true)
			return
		if not q.dialog and s.clock>=q.seek: seek(g)
	if q.dialog: advance_dialog(g,dt)

static func stamp(v):
	return typeof(v) in [TYPE_INT,TYPE_FLOAT] and is_finite(v) and v>=0

static func amounts(d):
	if not d is Dictionary: return false
	for k in d:
		if k not in IDS+["player"] or not d[k] is int or d[k]<0: return false
	return true

static func valid(s):
	var marked=s.monsters.filter(func(m):return str(m.id).begins_with("notice_"))
	if not s.has("saga"): return not marked and s.get("navigation")!="saga"
	var q=s.saga
	if not q is Dictionary: return false
	for k in ["event","team","dialog","links"]:
		if not q.get(k) is Dictionary: return false
	for k in ["serial","seq","refused","completed"]:
		if not q.get(k) is int or q[k]<0: return false
	for k in CLOCKS:
		if not stamp(q.get(k)): return false
	if not q.get("prev") is String or not q.get("log") is Array or q.log.size()>60 or not q.get("chronicle") is Array or q.chronicle.size()>36: return false
	for item in q.log:
		if not item is Dictionary or not stamp(item.get("at")) or not item.get("text") is String or not item.get("source") is String or not item.get("who") is String: return false
	for item in q.chronicle:
		if not item is Dictionary or not item.get("title") is String or not amounts(item.get("awards")): return false
	for key in q.links:
		var r=q.links[key]
		if not key is String or not r is Dictionary or not r.get("mentor") is Array: return false
		for x in ["shared","deals","rival"]:
			if not r.get(x) is int or r[x]<0: return false
		for k in r.mentor:
			if k not in preload("res://study.gd").NAMES: return false
	var e=q.event
	var t=q.team
	var d=q.dialog
	if not e: return not marked and not t and not d and s.get("navigation")!="saga"
	if e.get("kind") not in LABEL or not e.get("title") is String or not e.get("why") is String or e.get("serial")!=q.serial: return false
	if not e.get("at") is Vector2 or not e.at.is_finite() or not e.get("foes") is Array or not amounts(e.get("kills")): return false
	if e.get("purse") not in [6,8] or e.foes.size() not in [2,3] or marked.size()!=e.foes.size(): return false
	var defeated=0
	for i in e.foes.size():
		if e.foes[i]!="notice_%d_%d"%[q.serial,i]: return false
		var found=marked.filter(func(m):return m.id==e.foes[i])
		if found.size()!=1: return false
		if found[0].hp<=0: defeated+=1
	for value in e.kills.values():
		if value<=0: return false
		defeated-=value
	if defeated<0: return false
	if not s.get("folk") is Dictionary or not s.get("market") is Dictionary: return false
	var reserved=[]
	if t:
		if d or not preload("res://band.gd").valid(t) or not t.get("ids") is Array or t.ids.size()<1 or t.ids.size()>3: return false
		if t.get("phase") not in ["prep","out","return"] or t.get("split") not in ["lead","equal"] or not stamp(t.get("since")): return false
		if not t.get("requested",false) is bool or not t.get("departed",false) is bool or not t.get("player") is bool or (t.player and (s.joined or s.market.get("team","")!="")): return false
		if t.get("lead")!=t.ids[0] and not (t.get("lead")=="player" and t.player): return false
		for id in t.hits:
			if t.hits[id]<=0 or (id not in t.ids and (id!="player" or not t.player or not t.get("present",false))): return false
		if t.phase=="return" and s.monsters.any(func(m):return m.id in e.foes and m.hp>0): return false
		reserved=t.ids
	if d:
		if d.get("step") not in ["open","reply","counter"] or d.get("split") not in ["lead","equal"] or d.get("seq")!=q.seq: return false
		if not d.get("line") is String or not d.get("source") is String or not stamp(d.get("until")) or not stamp(d.get("ready")): return false
		if d.step=="open" and d.get("offer")!="": return false
		if d.step!="open" and d.get("offer") not in ["rally","claim","barter","teach_fire","teach_spike","teach_quake","teach_bolt","teach_gale"]: return false
		reserved=[d.get("a"),d.get("b")]
	for id in reserved:
		if id not in IDS or reserved.count(id)!=1 or (s.joined and id=="xia") or s.market.get("team")==id: return false
		var f=s.folk.get(id)
		if not f is Dictionary or f.get("jobs")!=[] or f.get("mate")!="": return false
	return true
