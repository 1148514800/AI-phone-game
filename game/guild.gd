extends RefCounted
const Memory=preload("res://memory575.gd")
# A plan contains only site jobs. Actions that change ownership require physical contact.
const IDS=preload("res://registry.gd").IDS
const PEOPLE=preload("res://registry.gd").PEOPLE
const Inquiry=preload("res://inquiry575.gd")
const LOC={"meet":Vector2(35,118),"remedy":Vector2(35,118),"supply":Vector2(44,53),"aid":Vector2(35,118),"forage":Vector2(20,95),"survey":Vector2(36,110),"seed":Vector2(52,11),"pipe":Vector2(60,87),
	"note":Vector2(19,49),"botany":Vector2(44,53),"supplies":Vector2(46,120),"cook":Vector2(35,118),
	"buy":Vector2(35,118),"report":Vector2(35,118),"sleep":Vector2(35,118),"pair":Vector2(27,111),
	"watch":Vector2(36,110),"garden":Vector2(52,15),"bridge":Vector2(54,69)}
var ROUTES={"remedy":"用两株药草制成两份疗伤药","supply":"把口粮送去山上火塘","forage":"过西桥采药","survey":"勘查北门水槽","seed":"争取首枚霜籽","pipe":"查回水铜管","note":"查旧维护簿",
	"bridge":"复查新开的浮桥","botany":"去火塘采寒苔","supplies":"汲水做饭","watch":"巡查北门","garden":"记录活株","sleep":"回驿疗伤",
	"east_reed":"去鸣铃林割荧穗","east_wax":"进鸣铃林采蜜蜡","east_pump":"去鸣铃林测绘风轮泵","east_cache":"在鸣铃林树洞寻宝",
	"east_vault":"下沉钟地宫拓印封库","east_echo":"下沉钟地宫查回声碑","east_forge":"到灯河镇学锻造","east_inn":"到灯河镇学烤麦饼"}
var LABEL={"meet":"与你会合","remedy":"驿站制药","supply":"火塘送粮","aid":"给旅人送粮","forage":"西桥药圃","survey":"北门浅槽","seed":"霜籽花台","pipe":"回水铜管","note":"旧维护簿","botany":"火塘寒苔",
	"bridge":"东桥北岸","supplies":"应急井","watch":"北门","garden":"种园","buy":"柜台备粮","pair":"西口结伴","report":"返驿交付","cook":"柜台烹煮","sleep":"回驿歇脚",
	"east_reed":"荧穗滩","east_wax":"蜜蜡巢","east_pump":"风轮泵","east_cache":"隐树洞","east_vault":"地宫封库","east_echo":"回声碑",
	"east_forge":"灯河铁铺","east_inn":"灯岸客栈","east_pier":"灯河车站","east_market":"铁铺交易","east_home":"返驿报信"}
const GOODS={"herb":"药草","seed":"霜籽","moss":"寒苔","water":"井水","cutting":"枝条","east_reed":"荧穗","east_wax":"蜜蜡","east_pump":"水路图",
	"east_cache":"琥珀","east_vault":"铸印","east_echo":"碑文","east_forge":"铜钉","east_inn":"麦饼"}
const PLOT=Vector2(20,95)
const SEED=Vector2(52,11)
var pending={}
var roam=preload("res://roaming.gd").new()
var apprentice=preload("res://apprentice.gd").new()
var elapsed={}
var bodies=[]
var watch=""
var spoken=""
var until=0.0

func setup(g):
	var s=g.s
	apprentice.register(g)
	elapsed.clear()
	var initial=not s.has("folk")
	if initial: s.folk={}
	s.roster=IDS.duplicate()
	for id in IDS:
		if not s.folk.has(id):
			var d=PEOPLE[id]
			var a=g.body(g.map.safe(d[5]),90 if id!="shi" else 108)
			s.folk[id]={"actor":a if id!="xia" else {},"jobs":[],"mission":"","at":s.clock+d[6],"revision":1,
				"mem":[],"known":[],"bag":[],"trust":{},"trips":0,"xp":0,"tool":d[4],"rations":0,"coin":2,
				"last":"","origin":"本地","phrase":"","mate":"","work":0.0,"stuck":0.0,"harvest":-1,"lost":false}
	if initial:
		s.market={"herbs":0,"patch":3,"owner":"","orders":0,"commission":"","pocket":[],"elixir":false,
			"team":"","track":"","seq":0,"season":0,"due":s.clock+155}
		s.folk.tao.rations=6
		s.folk.tao.coin=18
		s.folk.wu.coin=4
		s.monsters.append(g.make_enemy("root",Vector2(18,94),false,66))
	s.schema=3
	s.market.merge({"medicine":0})
	for id in IDS:
		var a=actor(s,id)
		if not g.map.open(a.pos): a.pos=g.map.safe(a.pos)
		var f=s.folk[id]
		if f.lost and not f.jobs and a.hp>=60:
			f.retry_route=true
			f.lost=false
	refresh(g)

func refresh(g):
	g.society.refresh(g)
	var s=g.s
	bodies=[s.p]
	if s.joined: bodies.append(s.x)
	for id in IDS:
		if id=="xia" and s.joined: continue
		if s.market.team==id or s.folk[id].jobs.size()>0 or g.tales.held(g,id): bodies.append(actor(s,id))

func contacts(g):
	if bodies.is_empty() or not is_same(bodies[0],g.s.p): refresh(g)
	return bodies

func actor(s,id):
	return s.x if id=="xia" else s.folk[id].actor

func tag(id):
	if id=="smith": return "岚铎"
	if id=="tutor": return "铃禾"
	return PEOPLE[id][0] if id in PEOPLE else "旅人"

func enemy_name(m):
	if m.id=="ironjaw512": return "守夹兽"
	if m.has("wild"): return preload("res://relics56.gd").NAME[m.wild]
	if m.id=="nightglass": return "镜魇"
	if m.id.begins_with("reef_"):
		return {"reef_eel":"刺鳗","reef_mother":"螯母","reef_manta":"砂鳐","reef_crab":"锈爪蟹"}.get(m.id,"潮兽")
	match m.get("breed",""):
		"prism": return "折光兽"
		"bell": return "守钟兽"
		"moth": return "荧刺蛾"
		"warden": return "铁甲卫"
	return "棘藤" if m.thorn else "岩背兽"

func partner(g,id):
	if g.party.id(g)==id: return "player"
	var s=g.s
	var mate=s.folk[id].mate
	if id not in ["shi","mi"] or mate!=("mi" if id=="shi" else "shi"): return ""
	if s.folk[mate].mate!=id or g.party.id(g)==mate: return ""
	for who in [id,mate]:
		var f=s.folk[who]
		if actor(s,who).hp<=0 or f.lost or not f.jobs or f.jobs[0] not in ["forage","report"]: return ""
	return mate

func food_needed(g,id):
	if id!="mi": return 0
	return 2 if g.s.folk.mi.trust.get("player",0)<0 else 1

func can_pact(g):
	var s=g.s
	return _available(g,"xia") and not (s.sample and not s.paid) and not s.folk.xia.jobs.has("meet") and g.in_reach(s.x.pos,2.5)

func _available(g,id):
	if g.tales.held(g,id) or g.tales.member(g,"player"): return false
	var s=g.s
	if id not in IDS or s.p.hp<=0 or g.party.id(g)!="" or g.council.blocked(g,id): return false
	if g.society.busy(g,id) or g.society.busy(g,"player"): return false
	var f=s.folk[id]
	return actor(s,id).hp>0 and not f.lost and f.mate=="" and not pending.has(id) and s.food>=food_needed(g,id)

func state(g,id):
	if g.currents.held(g,id): return g.currents.status(g,id)
	if g.society.busy(g,id): return g.society.shipment(g,g.society.assignment(g,id))
	if g.tales.member(g,id): return {"prep":"小队备战","out":"小队出征","return":"小队返驿"}[g.s.saga.team.phase]
	if g.tales.held(g,id): return "当面商议"
	var f=g.s.folk[id]
	if actor(g.s,id).hp<=0: return "负伤求援" if g.party.id(g)==id else "负伤包扎"
	if id=="xia" and g.s.joined: return "和你同行"
	if g.s.market.team==id and f.stance=="wait" and g.s.clock<f.until: return "等你会合"
	if g.s.market.team==id and f.jobs.is_empty(): return "和你同行"
	if f.mate!="" and partner(g,id)==f.mate: return "与"+tag(f.mate)+"同行"
	if offered(g,id): return "邀你同行"
	if g.council.blocked(g,id) and f.jobs.is_empty(): return "暂不出发"
	if pending.has(id): return "考虑路线"
	if f.mind.mode=="shore" and g.People.on_duty(g,id): return g.Agent.LABEL[f.mind.todo[0]]
	if id in g.People.R.ISLAND and g.People.on_duty(g,id):
		var a=f.shore
		return a.job+" · "+g.sea.Coast.SITES[a.dest][1]
	if f.jobs.is_empty(): return "暂不出发" if f.last=="decline" else "驿站休整"
	var task=f.jobs[0]
	if f.work>0: return "协作等候" if task=="pair" else "正在"+LABEL[task]
	return LABEL[task]

func remember(g,id,key,words,peer="",delta=0,source="亲历",where=null):
	# Dictionary dot notation can yield StringName when a route comes from
	# options.keys(). Normalize before dispatching to every memory layer.
	if key is StringName: key=str(key)
	if peer is StringName: peer=str(peer)
	if words is StringName: words=str(words)
	if source is StringName: source=str(source)
	var s=g.s
	var f=s.folk[id]
	s.market.seq+=1
	if peer!="":
		f.trust[peer]=clampi(f.trust.get(peer,0)+delta,-9,9)
	var p=actor(s,id).pos if where==null else where
	g.Agent.Goals.event(g,id,key,words,peer,source)
	g.Social.witness(g,id,key,words,peer,source)
	if key in ["purpose","invite","offer"]: source="未来计划"
	elif key in ["career","review","replan"]: source="个人判断 · "+source
	var e={"serial":s.market.seq,"key":key,"who":id,"peer":peer,"place":p.round(),"time":int(s.clock),"result":words,"source":source,"weight":abs(delta)+int(key in ["seed","water","report","lost","first","deal"])}
	if key in roam.MISSIONS or key in apprentice.ACTIONS or key in ["master","venture58"]: e.weight+=2
	f.mem.append(e)
	Memory.prune(f.mem)
	f.last=key
	if key in ["share","invite","supply","donate","cancel_aid","remedy"]: g.radio.update(g,id,key)

func recall(g,id,topic,peer="",limit=4):
	var rows=[]
	for e in g.s.folk[id].mem:
		var rank=e.weight+int(e.key==topic)*6+int(peer!="" and e.peer==peer)*5
		rank+=int(e.place.distance_to(actor(g.s,id).pos)<8)*2
		rows.append([rank,e])
	var result=[]
	for e in Memory.select(rows,"",limit):
		result.append(g.council.event_line(e))
	return result

func water(g,mode):
	for id in IDS:
		var key="水闸"+mode
		var f=g.s.folk[id]
		if key in f.known: continue
		f.known.append(key)
		var change=-2 if id=="mi" and mode=="flow" else 1 if mode=="split" or (mode=="flow" and id=="xia") or (id=="mi" and mode=="keep") else 0
		var effect={"flow":"山泉恢复，种园失冷","keep":"保留冷却，山下限水","split":"修复了分流器"}[mode]
		remember(g,id,"water",effect,"player",change,"水闸公报",Vector2(35,14))

# A courier can return with unsold herbs while the keeper is away or broke.
# Gate new proposals (including detours), not existing cargo or promised work.
func can_forage(s,id):
	var f=s.folk[id]
	var m=s.market
	return id!="tao" and m.patch>0 and m.herbs<3 and f.harvest<m.season and not "herb" in f.bag

func options(g,id):
	var s=g.s
	var f=s.folk[id]
	var m=s.market
	var keys=[]
	if actor(s,id).hp<35: keys=["sleep"]
	elif id=="xia": keys=["pipe","note"]
	elif id=="tao":
		if f.rations<6: keys.append("supplies")
		if m.herbs>=2 and m.medicine<2: keys.append("remedy")
		keys.append("watch")
	elif id=="wu":
		if m.owner=="": keys.append("seed")
		keys.append("botany")
		keys.append("survey")
	elif id=="mi":
		if can_forage(s,id): keys.append("forage")
		if not s.garden.lost: keys.append("garden")
		keys.append("botany")
	else:
		if can_forage(s,id): keys.append("forage")
		keys.append_array(["survey","botany"])
	if s.done.has("valve") and id in ["shi","xia"] and actor(s,id).hp>=35:
		keys.push_front("bridge")
	var out={}
	for k in keys:
		if k in f.known and k not in ["forage","supplies","sleep","remedy"] and f.rounds.get(k,0)>=m.season: continue
		out[k]=ROUTES[k]
	if actor(s,id).hp>=35 and id!="tao" and s.camp_stock<2 and f.delivery!=m.season and (f.rations or f.coin):
		out["supply"]=ROUTES.supply
	roam.offer(g,id,out)
	apprentice.offer(g,id,out)
	return out

func context(g,id):
	if g.tales.held(g,id): return {}
	var s=g.s
	if id not in IDS or (id=="xia" and s.joined) or s.market.team==id or g.council.blocked(g,id): return {}
	var f=s.folk[id]
	if f.jobs.size() or s.clock<f.at: return {}
	var actions=options(g,id)
	if actions.is_empty(): return {}
	var a=actor(s,id)
	var d=PEOPLE[id]
	var foe=g.enemy(a.pos,7)
	return {"name":d[0],"revision":f.revision,"traits":d[1]+"，"+d[3],"goal":d[2],"options":actions,
		"memories":recall(g,id,actions.keys()[0],f.mate),"status":{"life":a.hp,"food":f.rations,"gear":f.tool,
		"place":g.map.area(a.pos),"xp":f.xp,"knows":f.known.duplicate(),"inventory":f.bag.duplicate(),"bonds":f.trust.duplicate(),
		"medicine_needed":maxi(0,3-s.market.herbs),"near_danger":foe!=null,"seed_claimed":s.market.owner!=""}}

func announce(g,id,text):
	if watch==id or (watch=="" and g.near(actor(g.s,id).pos,6)):
		spoken=tag(id)+"   "+text
		until=g.s.clock+3.0

func accept(g,id,choice,say,source,save_now=true):
	var c=context(g,id)
	if c.is_empty() or (choice!="decline" and not c.options.has(choice)): return false
	var s=g.s
	var f=s.folk[id]
	var old=s.duplicate(true) if source!="本地" else {}
	pending.erase(id)
	f.revision+=1
	f.origin=source
	f.agenda+=1
	f.stance=""
	f.phrase=say.left(42)
	f.mission=choice
	f.work=0.0
	f.stuck=0.0
	f.lost=false
	f.retry_route=false
	if choice=="decline":
		f.at=s.clock+35
		f.refuse=f.at
		remember(g,id,"decline","决定留在驿站，稍后再议")
	else:
		if choice in roam.MISSIONS: roam.plan(f)
		elif choice in apprentice.ACTIONS: apprentice.plan(f)
		elif choice=="sleep": f.jobs=["sleep"]
		elif choice=="remedy": f.jobs=["remedy","sleep"]
		elif choice=="supplies": f.jobs=["supplies","cook","sleep"]
		else:
			if id!="tao" and f.rations<(2 if id=="wu" and choice=="seed" else 1):
				if host_away(s) or not affordable(f,choice): f.jobs.append_array(["supplies","cook"])
				else: f.jobs.append("buy")
			if choice=="forage" and id in ["mi","shi"]: f.jobs.append("pair")
			f.jobs.append_array([choice,"report","sleep"])
		remember(g,id,"route","决定"+ROUTES[choice])
	if source!="本地" and save_now:
		if not g.save():
			g.s=old
			refresh(g)
			return false
	elif source=="本地": g.world_dirty=true
	else: g.save_next=true
	if save_now and (g.s.clock>7 or watch==id or source!="本地"): announce(g,id,say if say!="" else "我先去"+LABEL[choice]+"。" if choice!="decline" else "我再等等。")
	return true

func choose(g,id):
	var s=g.s
	var f=s.folk[id]
	if f.mind.mode=="shore" and g.People.on_duty(g,id): return
	if s.clock<f.at or g.council.blocked(g,id) or (id=="xia" and (s.joined or s.clock<s.get("decline_until",0.0))): return
	if pending.has(id):
		if s.clock<pending[id]: return
		pending.erase(id)
		f.revision+=1
	else:
		if g.Agent.resume_guild(g,id): return
		if options(g,id).is_empty():
			f.at=s.clock+9.0
			return
		if g.plan_request.is_valid() and g.plan_request.call(id):
			pending[id]=s.clock+14.0
			return
	if g.voyages.local(g,id): return
	if g.wild.inquiry.local(g,id): return
	var opts=options(g,id)
	if opts.is_empty(): return
	var choice=opts.keys()[0]
	if (f.lost or f.get("retry_route",false)) and opts.size()>1: choice=opts.keys()[1]
	if f.trust.get("mi",0)>0 and opts.has("forage") and g.s.folk.mi.mission=="forage" and g.s.folk.mi.jobs.size(): choice="forage"
	choice=roam.local_choice(g,id,opts,choice)
	var voyage=choice
	choice=apprentice.local_choice(g,id,opts,choice)
	choice=g.council.vocation.choose(g,id,opts,choice)
	# Deferred long-term expeditions regain priority after two full seasons of local work.
	if voyage in roam.MISSIONS and s.market.season>=2 and not f.rounds.has("east_trip") and f.trips>0 and not f.lost and not f.retry_route and actor(s,id).hp>=60 and s.careers[id].source=="本地":
		choice=voyage
	var say="我想"+roam.PROFILES[id][choice]+"，准备"+ROUTES[choice]+"。" if choice in roam.MISSIONS else ""
	if choice in apprentice.ACTIONS: say=opts[choice]+"。"
	if not accept(g,id,choice,say,"本地"): return
	if choice in apprentice.BOOKS and g.council.can_invite(g,id):
		var bond=f.trust.get("player",0)
		if bond>0 or (bond==0 and not apprentice.ACTIONS[choice] in g.study.skills(g,"player")):
			g.council.start_meet(g,id)

func host_away(s):
	if (s.folk.tao.mission in Inquiry.TRIPS or s.folk.tao.mission in preload("res://voyages512.gd").START) and s.folk.tao.jobs: return true
	return s.get("econ",{}).get("orders",[]).any(func(o):return "tao" in o.crew) or "tao" in s.get("saga",{}).get("team",{}).get("ids",[]) or roam.destination(s.folk.tao)!="" or apprentice.away(s.folk.tao)

func reset_xia(g):
	if g.s.folk.xia.mission in g.voyages.START:
		g.s.voyages.methods.erase("xia")
		g.s.folk.xia.mission=""
	if g.s.market.track=="xia": g.s.market.track=""
	pending.erase("xia")
	var f=g.s.folk.xia
	f.revision+=1
	f.agenda+=1
	f.jobs=[]
	f.stance=""
	f.until=0.0
	f.meet_deadline=0.0
	f.invite_until=0.0
	f.at=maxf(f.at,g.s.clock+12)
	f.work=0.0
	if g.s.joined: _cancel_meetings(g)
	refresh(g)

func advance(g,f):
	g.Agent.delivered(g,f)
	if f.jobs[0]=="meet":
		f.invite_until=0.0
		f.meet_deadline=0.0
		f.agenda+=1
	var completed=f.jobs.pop_front()
	f.work=0.0
	f.stuck=0.0
	f.revision+=1
	# Keep transfers, pay, unique finds and player aid on the immediate path.
	if completed in ["aid","buy","report","east_market","seed","supply","remedy"]:
		g.save_next=true
	else:
		g.world_dirty=true

func close_pair(g,id):
	var f=g.s.folk[id]
	if f.mate!="":
		var mate=g.s.folk.get(f.mate,{})
		f.mate=""
		f.agenda+=1
		if mate.get("mate","")==id:
			mate.mate=""
			mate.agenda+=1
		g.world_dirty=true

func _skip_pair(g,f):
	if f.jobs and f.jobs[0]=="pair": advance(g,f)
	else: f.jobs.erase("pair")

func _cancel_meetings(g):
	for other in IDS:
		var f=g.s.folk[other]
		if f.jobs and f.jobs[0]=="meet": advance(g,f)

# Older saves can contain both a player escort and an AI pair. Keep the
# player's agreement and each traveller's actual route, without a new reward.
func restore_relations(g):
	for id in IDS:
		var f=g.s.folk[id]
		if f.mate!="" and partner(g,id)!=f.mate: close_pair(g,id)
		if id==g.s.market.team: _skip_pair(g,f)
		if not f.jobs or f.jobs[0]!="meet": continue
		if not meeting(g,id): advance(g,f)
		elif offered(g,id): g.radio.update(g,id,"invite")

func stop_team(g,id):
	if g.s.market.team==id:
		g.save_next=true
		g.s.market.team=""
		g.s.folk[id].agenda+=1
		g.s.market.track=""
		var f=g.s.folk[id]
		f.stance=""
		f.until=0.0
		if f.jobs.is_empty() or actor(g.s,id).hp<=0:
			g.voyages.setback(g,id)
			f.jobs=["sleep"]
			f.work=0.0
			f.stuck=0.0
			f.revision+=1

func fail(g,id,reason):
	g.voyages.setback(g,id)
	var s=g.s
	var f=s.folk[id]
	if f.mind.mode!="": g.Agent.finish(g,id,reason)
	else: f.rounds.setback58=f.rounds.get("setback58",0)+1
	close_pair(g,id)
	if f.mission in Inquiry.TRIPS and f.jobs and f.jobs[0]!="sleep":
		var k=f.mission.trim_prefix("seek_")
		f.rounds["avoid_"+k]=s.market.season
		f.rounds.ask575=int(s.clock+20)
		reason=g.wild.SITE[k][mini(1,g.wild.inquiry.rank(g,id,k))]+"受阻 · "+reason
	remember(g,id,"lost",reason)
	f.lost=true
	f.invite_until=0.0
	f.meet_deadline=0.0
	f.agenda+=1
	f.jobs=["sleep"]
	f.work=0.0
	f.stuck=0.0
	f.revision+=1
	stop_team(g,id)
	g.save_next=true

func route(g,id):
	var f=g.s.folk[id]
	if f.jobs[0] in roam.JOBS or f.jobs[0] in roam.MISSIONS: return roam.location(g,f.jobs[0])
	if f.jobs[0] in apprentice.ACTIONS: return apprentice.site(g,f.jobs[0])
	if f.jobs[0] in g.voyages.START or f.jobs[0] in g.voyages.END or f.jobs[0]=="read_mirror": return g.voyages.route(f.jobs[0])
	if f.jobs[0] in Inquiry.TRIPS or f.jobs[0] in Inquiry.VISITS:
		return g.wild.pos[f.mission.trim_prefix("seek_")][0 if f.jobs[0] in Inquiry.TRIPS else 1]
	var at=LOC[f.jobs[0]]
	if f.jobs[0] in ["meet","aid"]: return g.s.p.pos
	if f.jobs[0]=="sleep": at=PEOPLE[id][5]
	elif f.jobs[0] in ["buy","report","cook"]:
		at+=Vector2(0.48*(IDS.find(id)%5-2),0.55)
	return at if g.map.open(at) else g.map.safe(at)

func finish_escort(g,id):
	var s=g.s
	var f=s.folk[id]
	var escorted=f.mission not in roam.MISSIONS or f.rounds.get("east_escort",-1)==f.trips
	if escorted and s.market.team==id and g.in_reach(actor(s,id).pos,4.5):
		var host=s.folk.tao
		var available=host.rations>0 and g.in_reach(actor(s,"tao").pos,4.5)
		if f.rations>0 or available:
			if f.rations>0: f.rations-=1
			else: host.rations-=1
			s.food+=1
			remember(g,id,"team","旅人护送我归来，分给旅人一份口粮","player",1)
			g.record("escort"+str(s.market.seq),"与"+tag(id)+"结伴回驿 · 干粮 +1")
			g.notice.emit("护送完成 · 干粮 +1","success")
	stop_team(g,id)

# The off-screen clock may advance several frames together. Follow each bend
# and test collision on every short step instead of crossing a whole tile.
func walk_to(g,a,loc,distance):
	var moved=false
	while distance>0.0001:
		var step=minf(0.28,distance)
		if not g.move(a,g.map.step_to(a.pos,loc),step): break
		moved=true
		distance-=step
		if a.pos.distance_squared_to(loc)<0.40: break
	return moved

func run_job(g,id,dt):
	var s=g.s
	var f=s.folk[id]
	var a=actor(s,id)
	var job=f.jobs[0]
	var market=s.market
	if job=="pair" and market.team==id:
		advance(g,f)
		return
	if job=="meet" and not meeting(g,id):
		advance(g,f)
		return
	if job=="aid" and (s.clock>=f.aid_deadline or f.rations<1 or (s.food>=2 and s.p.hp>=55)):
		remember(g,id,"cancel_aid","送粮条件改变，继续原计划")
		advance(g,f)
		return
	var loc=route(g,id)
	var dist=a.pos.distance_to(loc)
	if dist>(1.85 if job=="meet" else 0.82) or not g.clear(a.pos,loc):
		if market.team==id and s.p.pos.distance_to(a.pos)>4.2 and job not in ["sleep","aid"]:
			# Wait for a straggler, never freeze behind a faster player.
			if s.p.pos.distance_to(loc)>dist+0.8: return
		if f.mate!="" and job=="forage" and a.pos.distance_to(actor(s,f.mate).pos)>3.5:
			f.stuck+=dt
			if f.stuck<6: return
			close_pair(g,id)
		if walk_to(g,a,loc,speed(s,id)*dt): f.stuck=0.0
		else:
			f.stuck+=dt
			if f.stuck>4:
				if job=="meet": advance(g,f)
				else: fail(g,id,"道路不通，改走回程")
		return
	if job=="meet":
		if f.invite_until<=0.0:
			f.invite_until=s.clock+8.0
			remember(g,id,"invite","当面邀请旅人一起行动","player")
			g.save_next=true
		f.work+=dt
		a.look=a.pos.direction_to(s.p.pos)
		return
	a.cast=0.18
	f.work+=dt
	if job=="pair":
		var other="mi" if id=="shi" else "shi"
		var h=s.folk[other]
		if market.team!=other and h.jobs and h.jobs[0]=="pair" and h.work>0 and actor(s,other).hp>0 and not h.lost and a.pos.distance_to(actor(s,other).pos)<2:
			f.mate=other
			h.mate=id
			f.agenda+=1
			h.agenda+=1
			remember(g,id,"pair","和"+tag(other)+"组队去西桥",other)
			remember(g,other,"pair","和"+tag(id)+"组队去西桥",id)
			announce(g,"mi","你开路，我冻住拦路的兽。")
			advance(g,h)
		elif f.work<6.5: return
	elif f.work<(3.0 if job=="sleep" else 1.35): return
	elif job in g.voyages.START or job in g.voyages.END or job=="read_mirror": return g.voyages.arrive(g,id,job)
	elif job in Inquiry.TRIPS or job in Inquiry.VISITS: return g.wild.inquiry.arrive(g,id,job)
	elif job in roam.MISSIONS or job in roam.JOBS: return roam.complete(g,id,job)
	elif job in apprentice.ACTIONS: return apprentice.complete(g,id,job)
	elif job=="buy":
		# Avoid changing the host’s purse half way through a two-party offer.
		if g.tales.held(g,"tao") and not host_away(s):
			f.work=maxf(0.0,f.work-dt)
			return
		var host=s.folk.tao
		if host_away(s):
			advance(g,f)
			f.jobs.push_front("cook")
			f.jobs.push_front("supplies")
			remember(g,id,"detour","陶茵在外，自己打水备饭")
			return
		if a.pos.distance_to(actor(s,"tao").pos)>3.3 or not g.clear(a.pos,actor(s,"tao").pos) or host.rations<=0:
			if f.work<15: return
			fail(g,id,"柜台缺粮，下次再去")
			return
		var n=mini(host.rations,2-f.rations if id=="wu" and f.mission=="seed" else 1)
		if f.coin<n: return fail(g,id,"路费不足")
		f.coin-=n
		host.coin+=n
		f.rations+=n
		host.rations-=n
		remember(g,id,"buy","用%d枚铜钱向陶茵买粮"%n,"tao")
		remember(g,"tao","sell","收钱并给"+tag(id)+"备粮",id)
		if id=="shi" and f.trips==0 and f.mission=="forage": announce(g,id,"我去西桥采药，想来就点公会！")
	elif job=="aid":
		if f.rations>0 and g.in_reach(a.pos,1.2):
			f.rations-=1
			s.food+=1
			remember(g,id,"donate","给旅人送了一份干粮","player",1)
			g.notice.emit(tag(id)+"把自己的干粮分给了你 · 干粮 +1","heal")
	elif job=="remedy":
		if market.herbs<2 or market.medicine>=2: return fail(g,id,"药箱已满，重新盘点")
		g.supply.consume_herbs(g,2,"mixed")
		market.medicine+=2
		f.xp+=1
		g.currents.road.record(g,id,"aid","medicine")
		remember(g,id,"remedy","把两株药草制成了两份疗伤药")
	elif job=="sleep":
		if f.mission in g.voyages.START: f.mission=""
		if f.mission in Inquiry.TRIPS:
			var k=f.mission.trim_prefix("seek_")
			if not f.lost and g.wild.inquiry.rank(g,id,k)==2 and not f.rounds.has("return_"+k):
				f.rounds["return_"+k]=s.market.season
				if f.rounds.get("joint_"+k,-1)==f.trips: finish_escort(g,id)
				f.trips+=1
			f.mission=""
		f.agenda+=1
		if a.hp<60 and market.medicine>0:
			market.medicine-=1
			remember(g,id,"recover","在驿站用了陶茵的疗伤药","tao",1)
			f.lost=false
		a.hp=82 if id=="xia" else (108 if id=="shi" else 90)
		f.at=s.clock+(85 if id in g.People.R.ISLAND else 10 if f.lost else 18 if id=="tao" else 26)
		f.retry_route=f.lost
		f.lost=false
		stop_team(g,id)
		close_pair(g,id)
	elif job=="report":
		close_pair(g,id)
		if f.mission in apprentice.ACTIONS:
			f.trips+=1
			f.rounds.study_trip=f.trips
			remember(g,id,"report",LABEL[f.mission]+"后回到折枝驿")
			finish_escort(g,id)
			advance(g,f)
			return
		if id!="tao" and host_away(s) and a.pos.distance_to(actor(s,"tao").pos)>3.3:
			f.trips+=1
			f.xp+=2
			remember(g,id,"report","陶茵在外，"+LABEL[f.mission]+"的收获先随身带着")
			finish_escort(g,id)
			advance(g,f)
			return
		if id!="tao" and s.folk.tao.coin<1 and "herb" in f.bag and g.supply.intake(g,id):
			f.trips+=1
			remember(g,id,"report","交给驿站药柜，没再领陶茵的铜钱")
			finish_escort(g,id)
			advance(g,f)
			return
		if id!="tao" and (a.pos.distance_to(actor(s,"tao").pos)>3.3 or not g.clear(a.pos,actor(s,"tao").pos) or s.folk.tao.coin<1):
			if f.work<18: return
			return fail(g,id,"陶茵不在，物资留在身上")
		if id!="tao" and "herb" in f.bag:
			f.bag.erase("herb")
			market.herbs+=1
			s.folk.tao.bag.append("herb")
			remember(g,"tao","trade","收到"+tag(id)+"交来的药草",id,1)
			f.trust.tao=mini(9,f.trust.get("tao",0)+1)
		if id!="tao":
			s.folk.tao.coin-=1
			f.coin+=1
		f.trips+=1
		f.xp+=2
		if f.xp>=2 and not f.rounds.has("east_market"): f.tool=PEOPLE[id][4]+"·精制"
		if f.mission in ["bridge","pipe","note","survey"] and not f.mission in s.folk.tao.known:
			s.folk.tao.known.append(f.mission)
			remember(g,"tao","news",tag(id)+"回来报告了"+LABEL[f.mission]+"的情况",id,1,"当面转述")
		remember(g,id,"report","完成"+ROUTES[f.mission]+"，领酬并打磨工具" if id!="tao" else "北门巡查完毕")
		finish_escort(g,id)
		announce(g,id,"回来了，下次这条路就熟了。")
	elif job=="supplies":
		f.bag.append("water")
	elif job=="cook":
		if "water" in f.bag:
			f.bag.erase("water")
			var meals=4 if id=="tao" else 2
			f.rations+=meals
			f.xp+=1
			remember(g,id,"cook","用井水备了%d份行粮"%meals)
	else:
		var event=ROUTES[job]
		if job=="supply":
			if f.rations<=0 or s.camp_stock>=3: return fail(g,id,"补给情况改变，先回驿")
			f.rations-=1
			s.camp_stock+=1
			f.delivery=market.season
		if job=="seed":
			if market.owner!="":
				remember(g,id,"lost",tag(market.owner)+"先取了霜籽，改采寒苔",market.owner,-1)
				f.jobs[0]="botany"
				f.mission="botany"
				f.revision+=1
				f.work=0.0
				return
			f.bag.append("seed")
			market.owner=id
			event="取得首枚霜籽，愿意换两块矿石"
		if job=="forage":
			if market.patch<=0: return fail(g,id,"药圃已空，换条路线")
			market.patch-=1
			f.harvest=market.season
			f.bag.append("herb")
			if f.mate!="" and partner(g,id)==f.mate and actor(s,f.mate).pos.distance_to(a.pos)<=3 and "herb" in s.folk[f.mate].bag:
				var mate=f.mate
				close_pair(g,id)
				remember(g,id,"share","与"+tag(mate)+"分采药草，记下西桥路线",mate,2)
				remember(g,mate,"share","与"+tag(id)+"分采药草，记下西桥路线",id,2)
		if job=="garden":
			if s.garden.lost: return fail(g,id,"失冷后无活株，另找寒苔")
			if not "cutting" in f.bag: f.bag.append("cutting")
		if job=="botany" and not "moss" in f.bag: f.bag.append("moss")
		f.rounds[job]=market.season
		if not job in f.known: f.known.append(job)
		remember(g,id,job,event)
		announce(g,id,"这趟有收获，回驿站吧。")
	advance(g,f)

func speed(s,id):
	var f=s.folk[id]
	var pace=(3.35 if id=="shi" else 3.05)+(0.32 if f.xp>=2 else 0.0)
	if f.stance=="push" and s.clock<f.until: pace=4.25
	elif f.stance=="cautious" and s.clock<f.until: pace=2.53
	elif s.market.team==id: pace=4.2 if actor(s,id).pos.distance_to(s.p.pos)>2.4 else 3.32
	return pace*1.12 if f.study.slots.charm=="trail" else pace

func guard(g,id,dt):
	if g.party.id(g)==id: return g.party.guard(g,id,dt)
	var s=g.s
	var a=actor(s,id)
	var f=s.folk[id]
	if a.hp<=0:
		if not f.lost: fail(g,id,"负伤，停下包扎")
		f.work+=dt
		if f.work>6: a.hp=42; f.work=0
		return true
	if a.hp<=(62 if f.stance=="cautious" else 44) and f.rations>0 and g.party.can_eat(g,a):
		g.party.meal(g,a)
		f.rations-=1
		a.hp=mini(82 if id=="xia" else 108 if id=="shi" else 90,a.hp+36)
		remember(g,id,"heal","用掉行粮疗伤")
	if a.hp<24 and not f.lost: fail(g,id,"伤势太重，放弃任务撤退")
	if f.lost: return false
	return battle(g,id,dt)

func battle(g,id,dt):
	var s=g.s
	var f=s.folk[id]
	var a=actor(s,id)
	var team=g.party.id(g)==id or (g.party.allied(g,id) and g.in_reach(a.pos,8))
	if a.pos.y>106 and not team: return false
	var foe=null
	var band_member=g.tales.member(g,id)
	var best=6.0 if team or band_member else 5.0 if f.stance=="cautious" else 4.1
	var score=best
	var radius=6.6 if team or band_member else best
	for mob in s.monsters:
		if mob.hp<=0: continue
		var d=mob.pos.distance_to(a.pos)
		if d>=radius or mob.get("elite",false) or (not team and (mob.has("wild") or mob.get("starter",false) or mob.id in ["spectrum","nightglass"])) or mob.id=="briar": continue
		# During the first lesson let the traveller read a full wind-up.
		# As soon as either side lands a blow or a rush starts, resume assistance.
		if mob.get("starter",false) and preload("res://first_path.gd").active(g) and mob.hp==mob.max_hp and mob.rush<=0 and mob.get("volley",0)<=int(mob.warn>0): continue
		var threat=team and mob.pos.distance_to(s.p.pos)<3.2 and g.clear(s.p.pos,mob.pos)
		var task=band_member and mob.id in s.saga.event.foes
		var priority=d-(2.2 if threat else 0.0)-(0.7 if team and mob.warn>0 else 0.0)-(1.5 if task else 0.0)
		if priority<score and g.clear(a.pos,mob.pos):
			foe=mob
			best=d
			score=priority
	if foe==null: return false
	var ranged=id in ["mi","wu"]
	var in_range=best<=(4.0 if ranged else 1.9)
	# Save focus for a threat that a single ordinary attack cannot finish.
	if (not in_range or foe.hp>(19 if ranged else 24)) and apprentice.cast(g,id,foe): return true
	if not in_range:
		if dt<=0.08: g.move(a,a.pos.direction_to(foe.pos),3.5*dt)
		else: walk_to(g,a,foe.pos,3.5*dt)
		return true
	if a.cd>0: return true
	a.look=a.pos.direction_to(foe.pos)
	a.cd=1.05 if ranged else 0.8
	if ranged:
		a.cast=0.32
		g.fx.append([foe.pos,0.30,"ice" if id=="mi" else "arrow",a.pos])
	else: a.swing=0.22
	if id=="mi" and foe.guard<=0:
		foe.frozen=1.45
		foe.guard=5.2
		foe.warn=0.0
		foe.rush=0.0
	g.fighter="" if team else id
	var bonus=7 if f.rounds.has("east_market") else 4 if f.xp>=2 else 0
	if ranged: g.combat.harm(g,foe,19+bonus,false,"ally",id)
	else: g.combat.npc_strike(g,id,foe,24+bonus)
	g.fighter=""
	return true

func distant(g,id):
	var s=g.s
	if watch==id or s.market.team==id or id=="xia" and s.joined: return false
	var f=s.folk[id]
	if f.mate!="" or f.jobs and f.jobs[0] in ["meet","aid","pair"]: return false
	return actor(s,id).pos.distance_squared_to(s.p.pos)>26*26

func tick(g,dt):
	var s=g.s
	var m=s.market
	for id in IDS:
		var a=actor(s,id)
		g.party.recover(g,id,a,dt)
		if id=="xia" and s.joined: continue
		var f=s.folk[id]
		a.walk=false
		if f.mate!="" and partner(g,id)!=f.mate: close_pair(g,id)
		if id!="xia": g.cooldowns(a,dt)
		if g.tales.held(g,id):
			elapsed.erase(id)
			continue
		if not f.jobs.is_empty() and f.jobs[0]=="meet" and not meeting(g,id):
			advance(g,f)
			g.radio.dismiss_invite(id)
		if f.jobs.is_empty():
			if m.team==id: guard(g,id,dt)
			else: choose(g,id)
			continue
		var span=dt+elapsed.get(id,0.0)
		if span<0.20 and distant(g,id):
			elapsed[id]=span
			continue
		elapsed.erase(id)
		if not guard(g,id,span) and not (f.stance=="wait" and f.until>s.clock): run_job(g,id,span)
	g.band.tick(g,dt)
	g.society.tick(g,dt)
	refresh(g)
	if s.clock>=m.due:
		m.due=s.clock+155
		m.season+=1
		s.camp_stock=maxi(0,s.camp_stock-1)
		if m.herbs>0:
			g.supply.consume_herbs(g,1,"aid")
			remember(g,"tao","use","给伤员用了药草")
		if m.herbs<3:
			m.patch=3
	if watch!="" and (g.enemy(s.p.pos,8)!=null or s.p.hurt>0):
		watch=""
		g.notice.emit("身边有危险，已回到旅人身边","alert")

# A detour may precede the original mission. The offer describes the actual
# first destination after provisioning, excluding the solo AI rendezvous.
func affordable(f,mission):
	if mission in roam.MISSIONS or mission in apprentice.BOOKS: return true
	var need=2 if mission=="seed" else 1
	return f.coin>=maxi(0,need-f.rations)

func viable(g,f):
	# Check the actual stops, including detours, immediately before joining.
	for job in f.jobs:
		if job in apprentice.BOOKS and apprentice.ACTIONS[job] in f.study.skills: return false
		match job:
			"forage":
				if g.s.market.patch<=0: return false
			"seed":
				if g.s.market.owner!="": return false
			"garden":
				if g.s.garden.lost: return false
			"supply":
				if g.s.camp_stock>=3 or (f.rations<1 and not "buy" in f.jobs and not "cook" in f.jobs): return false
			"buy":
				if not affordable(f,f.mission): return false
	return true

func invitation_target(f):
	for i in range(1,f.jobs.size()):
		var job=f.jobs[i]
		if job in ["buy","pair","cook","east_pier"]: continue
		if job=="supplies" and f.mission!="supplies": continue
		return LABEL[job] if job in ROUTES and job not in ["sleep","remedy"] else ""
	return ""

# The travel timeout stops on arrival. An offer then has a separate,
# absolute game-time deadline, including combat and time spent out of reach.
func meeting(g,id):
	var s=g.s
	if not _available(g,id): return false
	var f=s.folk[id]
	if not f.jobs or f.jobs[0]!="meet" or invitation_target(f)=="" or not viable(g,f): return false
	if f.invite_until>0: return s.clock<f.invite_until and g.in_reach(actor(s,id).pos,3.2)
	return s.clock<f.meet_deadline

func offered(g,id):
	return meeting(g,id) and g.s.folk[id].invite_until>0

func can_join(g,id):
	var s=g.s
	if not _available(g,id) or not g.in_reach(actor(s,id).pos,3.2): return false
	var f=s.folk[id]
	if f.jobs.is_empty(): return id!="xia"
	if f.mission in apprentice.ACTIONS and (not f.mission in apprentice.BOOKS or not f.mission in f.jobs): return false
	if not viable(g,f): return false
	if f.jobs[0]=="meet": return offered(g,id)
	return f.jobs[0] not in ["sleep","report","east_home","aid","remedy"] and (f.jobs[0]!="cook" or f.mission in roam.MISSIONS or f.mission in apprentice.BOOKS)

func pass_offer(g,id,offer,option=""):
	if not offered(g,id) or offer!=g.s.folk[id].invite_until: return false
	var f=g.s.folk[id]
	if option=="food" and g.s.food<1: return false
	if option not in ["","food"] and g.voyages.suggest(g,id)!=option: return false
	var before=g.s.duplicate(true)
	if option!="" and (f.mission not in g.voyages.START or not g.s.voyages.methods.has(id)): return false
	if f.mission in g.voyages.START: f.rounds["passed512_"+f.mission.trim_prefix("voy_")]=f.trips
	var reply="旅人不同行，我继续原路"
	var message=tag(id)+"继续原路"
	if option=="food":
		g.s.food-=1
		f.rations+=1
		reply="旅人不同行，但给了我一份干粮"
		message="交给"+tag(id)+"一份干粮 · 对方独行"
	elif option!="":
		g.s.voyages.methods[id]=option
		reply="旅人不同行，听取建议改为"+g.voyages.OUT[option]
		message=tag(id)+"接受建议 · "+g.voyages.OUT[option]
	if f.mission in Inquiry.TRIPS:
		var k=f.mission.trim_prefix("seek_")
		f.rounds["passed575_"+k]=g.wild.inquiry.rank(g,id,k)
	advance(g,f)
	remember(g,id,"passed",reply,"player",int(option!=""))
	var ok=g.commit(before,"",message)
	if ok: g.radio.dismiss_invite(id)
	return ok

func join(g,id,offer=0.0,defer_save=false):
	if not can_join(g,id): return false
	var s=g.s
	var f=s.folk[id]
	if offer!=0.0 and (not offered(g,id) or f.invite_until!=offer): return false
	var old=s.duplicate(true)
	s.navigation="auto"
	s.market.team=id
	_cancel_meetings(g)
	_skip_pair(g,f)
	f.agenda+=1
	f.revision+=1
	var follow=f.jobs.is_empty()
	s.market.track="" if follow else id
	remember(g,id,"join","应邀和旅人同行" if follow else "旅人加入，约好一起回驿","player")
	if defer_save:
		refresh(g)
		return true
	var ok=g.commit(old,"","与"+tag(id)+"结伴 · "+("一起出发" if follow else "跟上队伍，一起回驿"))
	refresh(g)
	if ok:
		g.radio.dismiss_invite()
		g.radio.update(g,id,"join")
	return ok

func disband(g):
	var s=g.s
	if s.market.team=="": return
	var id=s.market.team
	var old=s.duplicate(true)
	stop_team(g,id)
	remember(g,id,"leave","旅人提前离开队伍","player")
	var ok=g.commit(old,"","已分开行动")
	refresh(g)
	return ok

func goal(g):
	var s=g.s
	var m=s.market
	if m.team!="":
		var a=actor(s,m.team)
		var f=s.folk[m.team]
		if a.hp<=0: return ["救援"+tag(m.team),a.pos]
		if f.jobs.is_empty(): return ["与"+tag(m.team)+"会合",a.pos]
		if s.p.pos.distance_to(a.pos)>3: return ["跟上"+tag(m.team),a.pos]
		return [tag(m.team)+" · "+state(g,m.team),route(g,m.team)]
	if m.track in IDS: return ["去找"+tag(m.track),actor(s,m.track).pos]
	if m.commission=="herb":
		if "herb" in m.pocket: return ["去柜台交药",g.DESK]
		return ["西桥采药",PLOT]
	if m.commission=="map":
		if s.done.has("pipe") or s.done.has("note"): return ["回柜台交情报",g.DESK]
		return ["查回水铜管",LOC.pipe]
	return null

func nearby(g,list):
	var s=g.s
	for id in IDS:
		if id=="xia": continue
		var pos=actor(s,id).pos
		if g.in_reach(pos,2.4): list.append(["folk_"+id,("救援" if g.party.allied(g,id) and actor(s,id).hp<=0 else "")+tag(id),pos])
	if s.market.owner=="" and g.in_reach(SEED,2.4): list.append(["guild_seed","采霜籽",SEED])
	if s.market.patch>0 and not "herb" in s.market.pocket and g.in_reach(PLOT,2.4): list.append(["guild_herb","采药",PLOT])

func collect(g,key):
	var s=g.s
	var m=s.market
	if not g.nearby().any(func(row):return row[0]==key): return
	var old=s.duplicate(true)
	if key=="guild_seed":
		m.owner="player"
		m.pocket.append("seed")
		g.commit(old,"first_seed","首发现 · 你取得了霜籽")
	elif key=="guild_herb":
		m.patch-=1
		m.pocket.append("herb")
		g.commit(old,"","采到药草 · 在公会接委托，回柜台交付")

func contract(g,kind):
	var s=g.s
	var m=s.market
	if m.commission!="" or not kind in ["map","herb"]: return false
	if kind=="herb" and (s.done.has("quest_herb") or (m.herbs>=3 and not "herb" in m.pocket)): return false
	if kind=="map" and (s.done.has("quest_map") or s.garden.mode!=""): return false
	var old=s.duplicate(true)
	if m.team=="": s.navigation="auto"
	m.commission=kind
	m.track=""
	return g.commit(old,"","接下公会委托 · 可从公会撤销")

func submit(g):
	var s=g.s
	var m=s.market
	if not g.at_desk() or m.commission=="": return false
	var kind=m.commission
	var old=s.duplicate(true)
	if kind=="herb":
		if not "herb" in m.pocket: return false
		m.pocket.erase("herb")
		m.herbs+=1
		s.folk.tao.bag.append("herb")
		m.elixir=true
	elif kind=="map":
		if not s.done.has("pipe") and not s.done.has("note"): return false
		s.food+=2
	else: return false
	m.commission=""
	m.orders+=1
	remember(g,"tao","deal","旅人交来"+("药草" if kind=="herb" else "水路情报"),"player",2)
	return g.commit(old,"quest_"+kind,"获得药包 · 饭团额外恢复 18" if kind=="herb" else "水路情报已收 · 干粮 +2")

func trade(g,id):
	var s=g.s
	if not id in IDS or not g.in_reach(actor(s,id).pos,3.2): return false
	var f=s.folk[id]
	var old=s.duplicate(true)
	var msg=""
	var swap={}
	if id=="wu" and "seed" in f.bag and g.ore()>=2:
		for i in 2:
			var ore=s.pack.filter(func(x):return x!="frost")[0]
			s.pack.erase(ore)
			f.bag.append(ore)
		f.bag.erase("seed")
		s.market.pocket.append("seed")
		msg="以两块矿石换到霜籽"
		swap={"对方":"旅人","交出":"霜籽","换回":"两块矿石"}
	elif id=="mi" and "seed" in s.market.pocket:
		f.bag.append("seed")
		s.market.pocket.erase("seed")
		s.market.pocket.append("bud")
		msg="分享霜籽，获得芽符 · 霜结延时"
		swap={"对方":"旅人","交出":"芽符","换回":"霜籽"}
	elif id=="xia" and "pipe" in f.known and not s.done.has("pipe"):
		s.done.pipe=true
		g.record("pipe","夏芒带回铜管的调查记录",true)
		msg="共享实地笔记 · 铜管无回水"
	else: return false
	remember(g,id,"deal","把"+swap["交出"]+"交给旅人，换回"+swap["换回"] if swap else "给旅人看了铜管的调查记录","player",2)
	if swap: f.mem.back().swap=swap
	return g.commit(old,"exchange_"+id,msg)
