extends RefCounted
# Wall-clock rate limits belong to Advisor. This queue only picks the traveller.
const ORDERS={"assist":"转动绞盘","hold":"原地守位","follow":"回到身边","cover":"攻击威胁","scout":"检查线索","gather":"搜集补给","retreat":"先回驿站","rescue":"救援"}
const TITLES={"meet_up":"前来会合","push":"赶路","cautious":"谨慎行进","share":"送出干粮","supply":"送粮到火塘","break":"协助破防","screen":"贴身掩护",
	"survey_stop":"顺道查水槽","gather_stop":"顺道采药","turn_back":"折返休养","decline":"暂缓","talk":"交谈","wait":"原地等候","resume":"继续同行"}
const Intents=preload("res://intentions.gd")
var parley=preload("res://parley32.gd").new()
var vocation=preload("res://vocation.gd").new()
var scan=0.0
var current=""
var field_backoff={}
signal applied(id,kind,choice,origin,words)

func setup(g):
	var s=g.s
	s.merge({"round_turn":0,"dispatch_log":[]})
	s.rules21=true
	for id in g.guild.IDS:
		var f=s.folk[id]
		f.merge({"turn":0,"refuse":0.0,"stance":"","until":0.0,"dialog":[],"agenda":1,"last_plan":"","clouds":0,"brief":"","decision":"","delivery":-1,"rounds":{},"aid_deadline":0.0,"meet_deadline":0.0,"met":-1,"invite_until":0.0,"dialog_version":0,"retry_route":false})
		if f.jobs and f.jobs[0]=="meet" and f.invite_until==0 and f.work>0:
			f.invite_until=s.clock+maxf(0,6.0-f.work)
	g.guild.restore_relations(g)

func turn(g,id):
	g.s.round_turn+=1
	g.s.folk[id].turn=g.s.round_turn

func blocked(g,id):
	return g.s.clock<g.s.folk[id].refuse or (id=="xia" and g.s.clock<g.s.get("decline_until",0.0))

# New routes get first refusal. Reconsider travel only on a meaningful,
# sufficiently long leg or an actual change of risk, never at the counter.
func priority(g,id):
	var s=g.s
	var b=g.guild
	var f=s.folk[id]
	var a=b.actor(s,id)
	if a.hp<=0 or f.lost or blocked(g,id) or b.pending.has(id) or not b.viable(g,f): return 0
	if g.currents.held(g,id): return g.currents.priority(g,id)
	if parley.held(g,id): return parley.rank(g,id)
	if g.tales.held(g,id): return 0
	if s.has("careers") and s.careers[id].bid_at>s.clock: return 0
	var party=g.party.id(g)==id
	if g.voyages.ready(g,id): return 5.5
	if g.wild.inquiry.priority(g,id)>0: return 5.5
	if not party and f.jobs.is_empty():
		if f.mind.mode!="" or s.clock<f.mind.retry_at: return 0
		if s.clock>=f.at and a.hp>=35: return 4
		if Intents.field(g,id): return 5 if f.arc.state=="review" or f.shore.offer!="" or (s.p.pos.x>=122 and f.mind.started==0) else 2
		# An experienced traveller may plan a little before departure.
		if f.trips>0 and f.at-s.clock<=3 and a.hp>=45: return 3
		return 0
	if party and g.combat.boss.nearby(g)!=null and g.party.together(g,6):
		return 5 if f.stance not in ["break","screen"] else 0
	# Make a high-level choice at departure. A long road and its intermediate
	# stops do not generate extra automatic requests off screen.
	if b.distant(g,id) or (not party and (f.mission in b.roam.MISSIONS or f.mission in b.apprentice.ACTIONS)): return 0
	if not f.jobs or f.work>0 or f.stance!="" or f.jobs[0] in ["pair","meet","aid","cook","sleep","buy","remedy","supplies","report"]: return 0
	var far=a.pos.distance_to(b.route(g,id))
	if far<15: return 0
	if a.hp<68 or (not party and (s.p.hp<55 or s.food<2) and f.rations>0 and a.pos.distance_to(s.p.pos)<30): return 3
	if can_invite(g,id) or (far>=32 and not party): return 1
	return 0

var considered={}
var sea_window=[]
var sea_headlines={}

func important(g,id):
	var c=g.s.sea
	return c.news_at>=0 and g.s.clock-c.news_at<42 and sea_headlines.get(id,-1)<c.news_at and (g.guild.actor(g.s,id).pos.x>=80 or g.party.id(g)==id)

func budget(g,id,rank):
	# One shared rolling window for background plans only. Reserve two slots
	# for urgent matters. Explicit player speech uses the foreground lane.
	sea_window=sea_window.filter(func(stamp):return stamp>g.s.clock-60)
	if sea_window.size()>=6: return false
	return sea_window.size()<4 or rank>=5 or important(g,id) or g.guild.actor(g.s,id).hp<40

func dispatch(g,ai,start=""):
	if not ai.supports_plans: return false
	if start=="" and g.s.clock<scan: return false
	var pool=ai.pool if ai.has_method("flights") else null
	var worker=pool.planning(ai,g) if pool!=null else ai
	if worker==null or not worker.ready_for_plan() or not worker.pending.is_empty(): return false
	scan=g.s.clock+0.35
	var order=[]
	var ranks={}
	var review=vocation.candidate(g) if start=="" and pool!=null and worker.supports_dialog else ""
	for id in g.guild.IDS:
		if start!="" and start!=id: continue
		if g.s.clock<g.s.folk[id].mind.retry_at: continue
		if pool!=null and pool.active(ai,id): continue
		var f=g.s.folk[id]
		var rank=vocation.RANK if review==id else priority(g,id)
		if rank<=0: continue
		if pool!=null and not pool.valuable(ai,g,id,rank): continue
		if pool!=null and start=="" and not budget(g,id,rank): continue
		if rank not in [4,parley.RANK,vocation.RANK,8,9] and g.s.clock<field_backoff.get(id,0): continue
		if rank==1 and considered.get(id,[])==[f.trips,f.mission,f.jobs[0]]: continue
		ranks[id]=rank
		order.append(id)
	order.sort_custom(func(a,b):
		if ranks[a]!=ranks[b]:
			# A council in session keeps precedence. Alternate equally durable
			# reviews and research when the last paid turn covered one of them.
			if pool!=null and ai.direct!=null and ranks[a] in [5.5,6] and ranks[b] in [5.5,6] and pool.last_rank==6:
				return ranks[a]==5.5
			return ranks[a]>ranks[b]
		if pool!=null and ai.direct!=null and pool.reconsider(g,a,ranks[a])!=pool.reconsider(g,b,ranks[b]):
			return pool.reconsider(g,a,ranks[a])
		if important(g,a)!=important(g,b): return important(g,a)
		return g.s.folk[a].turn<g.s.folk[b].turn)
	for id in order:
		var f=g.s.folk[id]
		var mode="plan" if ranks[id]==4 else "field"
		if mode=="field" and (not worker.supports_dialog or (start!="" and ranks[id] not in [5.5,8,9])): continue
		if id==review:
			vocation.reviewing=id
			vocation.expires=g.s.clock+10.0
		var sent=worker.request_plan(id,g,"",mode)
		if sent:
			if pool!=null and start=="":
				sea_window.append(g.s.clock)
				if important(g,id): sea_headlines[id]=g.s.sea.news_at
			if id==review: vocation.next_cloud=g.s.clock+vocation.REVIEW_GAP
			if pool!=null:
				pool.dispatched()
				pool.spent_turn(ai,g,id,ranks[id])
			if ranks[id]==5.5:
				g.wild.inquiry.sent(g,id)
				g.voyages.quiet[id]=g.s.clock+32
			turn(g,id)
			current=id
			if ranks[id]==parley.RANK:
				parley.mark_sent(g,id)
				g.guild.pending[id]=g.s.clock+10.0
			elif f.jobs.is_empty() and g.party.id(g)!=id: g.guild.pending[id]=g.s.clock+10.0
			if ranks[id]==1: considered[id]=[f.trips,f.mission,f.jobs[0]]
			field_backoff[id]=g.s.clock+(8.0 if ranks[id]==5 else 18.0)
			return true
		if id==review: vocation.release(id)
	return false

func resolved(g,id,kind,ok):
	current=""
	if kind!="chat" and id in g.s.folk:
		var mind=g.s.folk[id].mind
		mind.cloud_errors=0 if ok else mini(3,mind.cloud_errors+1)
		if mind.cloud_errors>=2: mind.retry_at=g.s.clock+120.0
	if kind=="field" and id==vocation.reviewing:
		vocation.release(id)
		g.guild.pending.erase(id)
		return
	if not ok and g.currents.held(g,id):
		g.guild.pending.erase(id)
		return
	if not ok and g.guild.pending.has(id):
		if parley.held(g,id) or g.s.clock<g.s.folk[id].at or g.s.folk[id].jobs or g.council.blocked(g,id): g.guild.pending.erase(id)
		else: g.guild.pending[id]=g.s.clock

func tick(g,ai):
	g.wild.inquiry.online=ai.has_method("blocked") and ai.mode=="cloud" and not ai.blocked() and (ai.pool==null or ai.pool.autonomous(ai))
	if g.s.get("saga",{}).get("dialog",{}): parley.observe(ai,g)
	dispatch(g,ai)
	for id in g.guild.IDS:
		var f=g.s.folk[id]
		if f.stance!="" and f.until<=g.s.clock: f.stance=""

func can_invite(g,id):
	var s=g.s
	var f=s.folk[id]
	var a=g.guild.actor(s,id)
	if s.p.hp<=0 or s.joined or s.market.team!="" or f.lost or f.mate!="" or blocked(g,id): return false
	if g.tales.held(g,id) or s.get("saga",{}).get("team",{}).get("player",false): return false
	if not g.guild.viable(g,f) or f.met>=s.market.season or a.hp<45 or a.pos.distance_to(s.p.pos)>=18: return false
	if s.food<g.guild.food_needed(g,id): return false
	if g.enemy(s.p.pos,6)!=null: return false
	for other in g.guild.IDS:
		if "meet" in s.folk[other].jobs: return false
	return true

func routes(g,id,opts):
	# Leave space for a real invitation AND its solo route. Never turn a
	# purchase, a lesson or a research job into a shared exploration.
	var b=g.guild
	var choices=opts.keys()
	var eastern=choices.filter(func(k):return k in b.roam.MISSIONS)
	var books=choices.filter(func(k):return k in b.apprentice.BOOKS)
	var invite=can_invite(g,id)
	var priority=books.slice(0,1)+eastern.slice(0,1) if invite else []
	if invite and id in ["shi","mi"] and not opts.has("talk"):
		for key in (["forage","survey"] if id=="shi" else ["forage"]):
			if key in opts and b.affordable(g.s.folk[id],key): priority.append(key)
	var others=choices.filter(func(k):return k in b.ROUTES and k not in priority and k not in eastern)
	# Keep at least the first available lesson, research or equipment goal
	# when four shared variants compete with the ten-option protocol limit.
	var study=others.filter(func(k):return k in b.apprentice.ACTIONS)
	if study:
		others.erase(study.front())
		others.push_front(study.front())
	while opts.size()+priority.size()>10 and others:
		opts.erase(others.pop_back())
	if not invite: return
	for key in priority+choices:
		if key not in opts or key not in ["forage","survey","seed","pipe","note","botany","garden","bridge","watch","supply"] and key not in eastern and key not in books: continue
		if id!="tao" and not b.affordable(g.s.folk[id],key): continue
		if opts.size()>=10: break
		opts["invite_"+key]="先当面邀旅人，再"+b.ROUTES[key]+"。被拒仍可独行"

func start_meet(g,id):
	var f=g.s.folk[id]
	f.met=g.s.market.season
	f.invite_until=0.0
	f.meet_deadline=g.s.clock+22.0
	f.jobs.push_front("meet")
	f.work=0.0
	f.stuck=0.0
	g.guild.remember(g,id,"detour","前往旅人身旁，邀请同行")

const SMITH=["岚铎","铁匠","铁铺"]
const TRADING=["交易","换了","换取","换来","交换","换过","换到","换的","换什么","换口粮","换干粮","买了","卖了","换回","交出","花了","学费","铃禾"]

func mentions(line,words):
	return words.any(func(word):return word in line)

func ask_trade(line):
	return mentions(line,SMITH) or mentions(line,TRADING)

func event_source(e):
	# Old barter entries for the seed use the player's viewpoint. Never
	# quote that text as a first-person acquisition by the merchant.
	if e.key=="route": return "未来计划"
	if e.source in ["驿站消息","水闸公报","当面转述"]: return "转述 · "+e.source
	return "旅人视角" if e.key=="deal" and e.get("who","") in ["mi","wu"] and not e.has("swap") else e.source

func event_line(e):
	var peer=preload("res://registry.gd").CAST.get(e.peer,"旅人" if e.peer=="player" else "")
	var tag="·"+peer if peer!="" and peer not in e.result else ""
	return "%ds %s%s · %s"%[e.time,event_source(e),tag,e.result]

func is_trade(e):
	return e.key in ["east_market","deal","buy","sell","trade"] or e.has("swap")

func exchange(g,id,line):
	# Search newest first within the requested counterparty and purpose.
	# Old saves have the result but no structured swap. Preserve it verbatim.
	var b=g.guild
	var f=g.s.folk[id]
	var peer=""
	if mentions(line,SMITH): peer="岚铎"
	elif "铃禾" in line: peer="铃禾"
	elif mentions(line,["和我","跟我","给我","向我","我们俩"]): peer="旅人"
	else:
		for who in b.IDS:
			if who!=id and b.tag(who) in line: peer=b.tag(who)
	var meals="换" in line and mentions(line,["口粮","干粮","行粮"])
	for i in range(f.mem.size()-1,-1,-1):
		var e=f.mem[i]
		if not is_trade(e): continue
		var swap=e.get("swap",{})
		if not swap is Dictionary: continue
		var other=swap.get("对方",b.tag(e.peer))
		if peer!="" and peer!=other: continue
		if meals and e.key not in ["east_market","buy","sell","barter"] and not mentions(e.result,["干粮","行粮","口粮"]): continue
		return e
	return {}

func memories(g,id,line,status):
	var b=g.guild
	var f=g.s.folk[id]
	var rows=[]
	var recalled=[]
	var trade=ask_trade(line)
	# Don’t let unrelated field resolutions crowd an ordinary answer.
	var recall_field=line=="" or preload("res://facts58.gd").investigate(line) or mentions(line,["经历","最近","探险","冒险","调查","同行","线索","伙伴","一起","共同","做过","上次","见过","听说"])
	if trade:
		# Don't also surface an earlier transaction under recent outcomes.
		status.recent_outcomes=f.mem.slice(-3).filter(func(e):return not is_trade(e)).map(event_line)
		var e=exchange(g,id,line)
		if not e.is_empty():
			status.last_trade=("旅人视角 · " if event_source(e)=="旅人视角" else "")+e.result
			if e.get("swap") is Dictionary: status.exchange=e.swap.duplicate()
			recalled.append(event_line(e))
		else: status.exchange={"记录":"无匹配交易"}
	if not recall_field:
		status.recent_outcomes=f.mem.slice(-3).filter(func(e):return e.key not in ["field58","venture58"] and not (trade and is_trade(e))).map(event_line)
	var people=[]
	for peer in b.IDS+["smith","tutor"]:
		if peer!=id and b.tag(peer) in line:
			people.append(peer)
			status.bonds[b.tag(peer)]=f.trust.get(peer,0)
	var items=[]
	if line!="":
		for item in b.GOODS.values()+g.study.NAMES.values()+g.study.FORMS.values()+g.study.GEAR.values()+["矿石","口粮","教会","传授"]:
			if item in line: items.append(item)
	for e in f.mem:
		if trade and is_trade(e) or not recall_field and e.key in ["field58","venture58"]: continue
		var label=b.LABEL.get(e.key,"")
		var rank=e.weight+int(e.key==f.mission)*4+int(e.peer=="player")*2
		var topic=b.Memory.score(e,line)
		if e.peer in people: topic+=10
		if items and mentions(e.result,items): topic+=10
		if label!="" and (label in line or label.right(2) in line): topic+=10
		if event_line(e) not in status.recent_outcomes: rows.append([rank+topic,e,topic])
	for e in b.Memory.select(rows,line,4-recalled.size()):
		recalled.append(event_line(e))
	return recalled

func detail(g,id,kind,message):
	var b=g.guild
	var s=g.s
	if id not in b.IDS: return {}
	if (kind=="field" and id!=vocation.reviewing and Intents.field(g,id)) or (kind=="chat" and Intents.chat(g,id)): return Intents.context(g,id,kind,message)
	if kind=="field" and id==vocation.reviewing: return vocation.context(g,id)
	if kind=="field" and g.currents.held(g,id): return g.currents.context(g,id)
	var occupied=g.tales.held(g,id)
	if occupied and kind!="chat":
		return parley.context(g,id) if kind=="field" and parley.held(g,id) else {}
	if kind=="field":
		var proposal=g.voyages.proposal(g,id)
		if not proposal: proposal=g.wild.inquiry.context(g,id)
		if proposal: return proposal
	if kind=="plan":
		if blocked(g,id): return {}
		var base=b.context(g,id)
		if base.is_empty(): return {}
		routes(g,id,base.options)
		base.status.erase("knows")
		base.status.merge(situation(g,id),true)
		base.memories=memories(g,id,"",base.status)
		return base
	var f=s.folk[id]
	var a=b.actor(s,id)
	var d=b.PEOPLE[id]
	var opts={}
	if kind=="chat": opts.talk="只回应，不改变已经答应的安排"
	var party=(s.joined and id=="xia") or s.market.team==id
	var idle=f.jobs.is_empty() and not party
	var ready=not occupied and not blocked(g,id) and not f.lost and a.hp>0
	if ready and idle and (s.clock>=f.at or (f.trips>0 and s.clock+14>f.at) or kind=="chat"):
		opts.merge(b.options(g,id))
	if ready and party and (kind=="chat" or (g.combat.boss.nearby(g)!=null and g.party.together(g,6))):
		opts["break"]="主动瞄准首领破绽，优先破甲"
		opts.screen="贴身拦截飞刺，保护旅人"
	if ready and s.market.team==id and f.jobs.is_empty() and kind=="chat":
		if f.stance!="wait": opts.wait="停步等待旅人"
		else: opts.resume="恢复跟随旅人"
	if ready and id=="xia" and s.joined and kind=="chat":
		var data=g.perception()
		for order in g.allowed():
			if order not in ORDERS: continue
			opts["party_"+order]=ORDERS[order]+str(data.get(order+"_target",""))
	if ready and not f.jobs.is_empty() and f.jobs[0] not in ["sleep","cook"] and b.viable(g,f):
		var job=f.jobs[0]
		var explore=f.mission not in b.apprentice.ACTIONS or (f.mission in b.apprentice.BOOKS and f.mission in f.jobs)
		if explore and job not in ["report","buy","pair","aid","meet","remedy","east_home","east_market"] and f.work==0.0 and can_invite(g,id):
			var target=f.mission if job in ["supplies","east_pier"] and f.mission in b.ROUTES else job
			opts.meet_up="暂时绕到旅人身旁，邀请加入前往"+b.LABEL[target]+"的行程；只有旅人能确认"
		if f.stance!="push": opts.push="加速走向"+b.LABEL[job]+"，先抵达再整备"
		if f.stance!="cautious": opts.cautious="慢行至"+b.LABEL[job]+"，提前吃粮并扩大戒备范围"
		if s.market.team==id and f.stance!="wait": opts.wait="停步等旅人，遭遇敌人仍会迎战"
		if job not in ["buy","pair","report","aid","supply","meet","remedy"] and f.work==0 and f.mate=="" and not party:
			if a.hp<68: opts.turn_back="放弃"+b.LABEL[job]+"，带上已有物品回驿疗伤"
			if not "survey" in f.known and a.pos.distance_to(b.LOC.survey)<30 and not f.jobs.has("survey"):
				opts.survey_stop="先探查浅槽，再去"+b.LABEL[job]
			if b.can_forage(s,id) and not f.jobs.has("forage") and a.pos.distance_to(b.PLOT)<30:
				opts.gather_stop="绕到西桥带草药，再去"+b.LABEL[job]
	if ready and f.rations>0 and not f.jobs.has("aid") and not f.jobs.has("meet") and not party and b.partner(g,id)=="":
		if (s.food<2 or s.p.hp<55) and a.pos.distance_to(s.p.pos)<36 and a.hp>42:
			opts.share="赶到旅人身边，交出自己的一份干粮"
	if kind=="field" and f.jobs and f.work>0 and f.jobs[0] not in ["buy","pair"]:
		opts.erase("push")
		opts.erase("cautious")
	if opts.is_empty(): return {}
	if ready and idle: routes(g,id,opts)
	while opts.size()>10: opts.erase(opts.keys().back())
	var status=situation(g,id,kind=="chat")
	if kind=="chat": status.conversation=g.radio.context(id)
	var recalled=memories(g,id,message,status)
	return {"name":d[0],"revision":f.agenda,"traits":d[1]+"，"+d[3],"goal":d[2],"options":opts,"memories":recalled,"status":status}

func situation(g,id,chat=false):
	var s=g.s
	var f=s.folk[id]
	var b=g.guild
	var a=b.actor(s,id)
	# Count the complete bag exactly as on the guild board. Different
	# monster IDs denote individual pieces of ore, not named equipment.
	var inventory={}
	for key in f.bag:
		var item=b.GOODS.get(key,"矿石")
		inventory[item]=inventory.get(item,0)+1
	var bonds={"旅人":b.Memory.trust(s,id)}
	for peer in f.trust:
		if peer!="player": bonds[b.tag(peer)]=f.trust[peer]
	var sites={}
	for key in f.known:
		if key.begins_with("水闸"):
			sites[{"水闸flow":"山泉恢复","水闸keep":"保留冷却","水闸split":"修复分流器"}.get(key,key)]="水闸公报"
		else:
			sites[b.LABEL.get(key,key)]="亲历" if f.rounds.has(key) else "已知"
	var allies=[]
	for other in b.IDS:
		if other!=id and a.pos.distance_to(b.actor(s,other).pos)<10:
			allies.append(b.tag(other) if chat else b.tag(other)+"·"+s.folk[other].tool+"·"+b.state(g,other))
	var foe=g.enemy(a.pos,9)
	var boss=g.combat.boss.nearby(g)
	var engagement={}
	var tasks=[]
	if s.market.commission!="":
		tasks.append("西桥采药" if s.market.commission=="herb" else "查回水铜管或旧维护簿")
	var task=s.get("reach",{}).get("task","")
	if task!="": tasks.append("重启风轮泵" if task=="pump" else "敲响沉钟")
	if boss!=null and a.pos.distance_to(boss.pos)<12:
		engagement={"enemy":g.combat.boss.title(boss),"target":boss.get("focus",""),"phase":2 if g.combat.boss.furious(boss) else 1,"opening":g.combat.boss.open(boss),"ally_hp":a.hp}
	var destination=f.mission if b.apprentice.away(f) else b.roam.destination(f)
	var status={"life":a.hp,"food":f.rations,"coins":f.coin,"gear":f.tool,"xp":f.xp,"inventory":inventory,"bonds":bonds,
		"place":g.map.area(a.pos),"checked_sites":sites,"growth":b.apprentice.facts(g,id),
		"journey":b.ROUTES[destination] if destination in b.apprentice.ACTIONS else b.roam.describe(f,id),"destination":destination,
		"engagement":engagement,"recent_outcomes":f.mem.slice(-3).map(event_line),"nearby_people":allies,"actual_partner":b.tag(b.partner(g,id)) if b.partner(g,id)!="" else "无","last_team":team_fact(g,id),"threat":"无" if foe==null else g.combat.boss.title(foe) if foe.get("elite",false) else b.enemy_name(foe),
		"current":b.state(g,id) if not b.pending.has(id) else "准备路线","route":f.jobs.map(func(job):return b.LABEL[job]),
		"with_player":s.market.team==id or (id=="xia" and s.joined),"traveller":{"task":"、".join(tasks),"unaccompanied":not s.joined and s.market.team=="","health":s.p.hp,"energy":int(s.energy),"meals":s.food,"distance":int(a.pos.distance_to(s.p.pos))},
		"medicine":s.market.medicine,"stock":s.camp_stock,"herbs":s.market.herbs,"water":s.garden.mode,"recent":f.brief}
	if s.has("careers"):
		status.career=vocation.info(g,id)
		status.motive=g.society.life.line(g,id)
		status.society=g.society.summary(g,id)
		var freight=g.society.assignment(g,id)
		if freight:
			var partners=freight.crew.filter(func(who):return who!=id)
			status.actual_partner="、".join(partners.map(b.tag)) if partners else "无"
			status.current="前往取货" if freight.stage=="pickup" else "运货途中"
			status.shipment={"编号":freight.id,"提货":g.supply.NAMES[freight.src],"送达":g.supply.NAMES[freight.dst],
				"货物":g.supply.GOODS[freight.good],"数量":freight.qty,"总运费":freight.fee,"进度":status.current}
	status.values=g.People.R.VALUES[id]
	if f.has("shore"): status.reflections=f.shore.past.slice(-2)
	return parley.annotate(g,id,status,chat)

func team_fact(g,id):
	var f=g.s.folk[id]
	for i in range(f.mem.size()-1,-1,-1):
		var entry=f.mem[i]
		if entry.key in ["pair","join","team","band","rally","split"]: return entry.result
	return "无结伴记录"

func ground(g,id,choice,line):
	if choice=="talk" and g.tales.held(g,id): return line
	# A seller, neighbour or witness does not become a party member.
	var b=g.guild
	var f=g.s.folk[id]
	var mate=b.partner(g,id)
	if choice=="talk" and (team_fact(g,id)!="无结伴记录" or mate!=""):
		for denial in ["没结伴","没和谁结伴","没组队","没跟谁组队","没同伴","没搭伙","独自过的西桥"]:
			if denial in line:
				return "我现在和"+b.tag(mate)+"同行。" if mate!="" else "上次"+team_fact(g,id)+"。我现在自己走。"
	var cited=false
	for who in b.IDS:
		if who!=id and b.tag(who) in line: cited=true
	if cited:
		for word in ["同去","搭伙","搭的伙","搭把手","组队","结伴","一起走","同行","一块去"]:
			if not word in line: continue
			var last=team_fact(g,id)
			if choice=="talk":
				if mate!="": return "我现在和"+b.tag(mate)+"同行。"
				return "上次"+last+"。" if last!="无结伴记录" else "我还没和他们组过队。"
			if mate!="": return "我正和"+b.tag(mate)+"同行。"
			return "打算"+TITLES.get(choice,b.ROUTES.get(choice,"先歇脚"))+"，结伴的事见面再定。"
	if choice=="talk" and ("干粮剩" in line or "口粮剩" in line):
		return "我手里有 %d 份干粮。"%f.rations+("驿站还需要药草。" if id=="tao" and g.s.market.herbs<3 else "")
	return line

func log_choice(g,id,kind,choice,source,say,review=false):
	var s=g.s
	var b=g.guild
	var f=s.folk[id]
	var name_=ORDERS.get(choice.trim_prefix("party_"),TITLES.get(choice,b.ROUTES.get(choice,choice)))
	if choice in Intents.LABEL: name_=Intents.LABEL[choice]
	if choice=="compose": name_="自主计划"
	var social=parley.title(g,choice)
	if social!="": name_=social
	if review: name_="保留志向" if choice=="decline" else "生涯 · "+vocation.NAMES[vocation.ACTIONS[choice]]
	if kind=="field" and parley.held(g,id) and s.saga.dialog:
		var d=s.saga.dialog
		if choice=="decline": name_="拒绝结伴"
		name_="对"+b.tag(d.b if id==d.a else d.a)+" · "+name_
	if choice.begins_with("invite_"): name_="邀你去"+b.LABEL[choice.trim_prefix("invite_")]
	if choice.begins_with("invite_seek_") and f.jobs and f.jobs[0]=="meet": name_="邀你去"+b.invitation_target(f)
	if choice=="stay_course": name_="继续同行"
	var text=say.left(80)
	f.brief=name_
	if source in ["云端","本机模型"]: f.clouds+=1
	if choice!="talk" and not (review and choice=="decline"):
		f.origin=source
		f.decision=choice
	f.phrase=text
	f.dialog_version+=1
	f.dialog.append({"time":int(s.clock),"who":source,"text":text,"action":name_})
	if f.dialog.size()>6: f.dialog.pop_front()
	s.dispatch_log.append({"who":id,"when":int(s.clock),"action":name_,"line":text,"source":source})
	if s.dispatch_log.size()>18: s.dispatch_log.pop_front()

func broadcast(g,id,kind,choice,source,say):
	var s=g.s
	var b=g.guild
	var name_=s.folk[id].brief
	var text=say.left(80)
	applied.emit(id,kind,choice,source,text)
	if b.watch==id or (b.watch=="" and g.near(b.actor(s,id).pos,7)):
		b.announce(g,id,text)
	if kind=="chat" or source in ["云端","本机模型","模拟"]:
		g.radio.show(g,id,source,text,name_,9.0 if kind=="chat" else 6.2,kind=="chat")

func apply(g,id,choice,say,source,kind):
	var s=g.s
	var b=g.guild
	if id not in b.IDS: return false
	var f=s.folk[id]
	if (kind=="field" and id!=vocation.reviewing and Intents.field(g,id)) or (kind=="chat" and Intents.chat(g,id) and source!="本地"):
		return Intents.apply(g,id,kind,choice,say,source)
	if kind=="field" and id==vocation.reviewing:
		return apply_review(g,id,choice,source,say)
	if kind=="field" and g.currents.held(g,id):
		return g.currents.decide(g,id,choice,source,say)
	if kind=="field" and parley.held(g,id):
		if not parley.options(g,id).has(choice): return false
		var terms=parley.spoken(g,id,choice,say)
		if not g.tales.answer(g,id,choice,say,source): return false
		b.pending.erase(id)
		broadcast(g,id,kind,choice,source,terms)
		return true
	# Ordinary conversation remains verbatim. A refusal conveys no promise.
	if choice=="decline" and preload("res://voice511.gd").reason(say)=="": say="我先不接这件事。"
	if source=="本地": say=ground(g,id,choice,say)
	var before=s.duplicate(true)
	var c=detail(g,id,kind,"")
	if c.is_empty() or (choice!="decline" and not c.options.has(choice)): return false
	var cancelling=false
	var investigation=c.status.has("inquiry")
	var guide=investigation and c.status.with_player and choice.begins_with("invite_seek_")
	if choice=="decline" and kind=="chat" and g.tales.held(g,id): pass # Player speech cannot answer another traveller.
	elif choice=="decline":
		if blocked(g,id): return false
		if f.jobs and f.jobs[0]=="meet":
			b.advance(g,f)
			cancelling=true
		f.refuse=maxf(f.refuse,s.clock+35)
		if id=="xia": s.decline_until=maxf(s.get("decline_until",0.0),f.refuse)
		if f.jobs.is_empty() and not (id=="xia" and s.joined):
			f.at=f.refuse
			f.mission="decline"
		b.remember(g,id,"decline","决定暂不接受新安排")
	elif choice in ["talk","stay_course"] or guide: pass
	elif investigation and choice.trim_prefix("invite_") in g.voyages.START:
		if not g.voyages.depart(g,id,choice,source,say): return false
	elif investigation and choice.trim_prefix("invite_") in g.wild.inquiry.TRIPS:
		if not g.wild.inquiry.selected(g,id,choice,source,say): return false
	elif choice.begins_with("invite_"):
		if kind!="plan": f.at=s.clock
		if not b.accept(g,id,choice.trim_prefix("invite_"),say,source,false):
			g.s=before
			b.refresh(g)
			return false
		start_meet(g,id)
	elif choice=="meet_up": start_meet(g,id)
	elif choice=="resume":
		f.stance=""
		f.until=0.0
	elif choice.begins_with("party_"):
		if id!="xia" or not s.joined or not g.order(choice.trim_prefix("party_")): return false
	elif choice in ["break","screen","push","cautious","wait"]:
		f.stance=choice
		f.until=s.clock+(8 if choice=="wait" else 20)
		b.remember(g,id,"tactic",TITLES[choice]+" · "+b.state(g,id))
	elif choice in ["share","survey_stop","gather_stop"]:
		if f.jobs.is_empty(): f.jobs.append("sleep")
		if choice=="share": f.aid_deadline=s.clock+24.0
		f.jobs.push_front({"share":"aid","survey_stop":"survey","gather_stop":"forage"}[choice])
		f.work=0.0
		f.stuck=0.0
		b.remember(g,id,"detour",TITLES[choice])
	elif choice=="turn_back": b.fail(g,id,"中途决定带伤撤回")
	else:
		if kind!="plan": f.at=s.clock
		if not b.accept(g,id,choice,say,source,false):
			g.s=before
			b.refresh(g)
			return false
	if investigation and c.status.inquiry.has("个人调查") and choice=="decline": f.rounds.proposal512=int(s.clock+260)
	if investigation: f.rounds.ask575=int(s.clock+185)
	b.pending.erase(id)
	if choice!="talk":
		f.agenda+=1
		f.revision+=1
	log_choice(g,id,kind,choice,source,say)
	if not g.save():
		g.s=before
		b.refresh(g)
		return false
	if guide: g.wild.inquiry.propose(g,id,choice,say,source)
	if cancelling: g.radio.dismiss_invite(id)
	broadcast(g,id,kind,choice,source,say)
	return true

func apply_review(g,id,choice,source,intent=""):
	var ctx=vocation.context(g,id)
	if ctx.is_empty() or (choice!="decline" and choice not in ctx.options): return false
	var old=g.s.duplicate(true)
	var f=g.s.folk[id]
	var key=vocation.ACTIONS.get(choice,"")
	var text=vocation.decide(g,id,key,source,"",intent)
	g.guild.pending.erase(id)
	if key!="":
		f.agenda+=1
		f.revision+=1
		if key=="trade": text+=vocation.seek_trade(g,id)
	log_choice(g,id,"field",choice,source,text,true)
	if not g.save():
		g.s=old
		g.guild.refresh(g)
		vocation.release(id)
		return false
	vocation.release(id)
	g.guild.refresh(g)
	broadcast(g,id,"field",choice,source,text)
	return true

func local_chat(g,id,line):
	var b=g.guild
	var s=g.s
	var f=s.folk[id]
	var ctx=detail(g,id,"chat",line)
	var opts=ctx.options
	var action="talk"
	var text={"shi":"西桥北面有药圃。你别冲太快，我开路。","mi":"我能冻住冲过来的兽。请留些水给种园。","wu":"霜籽谁先找到就归谁。带两块矿石来谈吧。","tao":"没粮了就来柜台。上山之前别把精力用光。","xia":"我想再看看回水铜管，光听说可不算数。"}.get(id,g.guild.PEOPLE[id][2]+"，这是我上路的理由。")
	var commands={"来找我":"meet_up","一起走":"meet_up","给我送干粮":"share","帮我破防":"break","掩护我":"screen","慢一点":"cautious","快一点":"push","等我":"wait","先去采药":"gather_stop","去采药":"forage","去巡查":"watch"}
	var clean=line.strip_edges().trim_suffix("。").trim_prefix("请")
	var experience=b.roam.account(f)
	for key in opts:
		if key in b.roam.MISSIONS or key in b.apprentice.ACTIONS:
			commands[b.ROUTES[key]]=key
			commands["去"+b.LABEL[key]]=key
		if key.begins_with("invite_book_"):
			commands["一起去"+b.LABEL[key.trim_prefix("invite_")]]=key
	if id=="xia" and s.joined:
		for action_id in ORDERS:
			var phrase=ORDERS[action_id]
			commands[phrase]="party_"+action_id
		commands.merge({"跟我走":"party_follow","守住这里":"party_hold","去调查":"party_scout","去采集":"party_gather","帮我开绞盘":"party_assist","你先回驿站":"party_retreat"})
	if s.market.team==id and clean=="跟我走": commands[clean]="resume"
	if b.actor(s,id).hp<=0:
		text="我倒下了，靠近后用干粮帮我一把。" if g.party.id(g)==id else "我得先包扎伤口。"
	elif commands.has(clean):
		if opts.has(commands[clean]):
			action=commands[clean]
			text="好，我来"+ORDERS.get(action.trim_prefix("party_"),TITLES.get(action,b.ROUTES.get(action,action)))+"。"
			if action.begins_with("invite_"): text="我先来找你，一起去"+b.LABEL[action.trim_prefix("invite_")]+"吗？"
		else: text="现在办不到。"+("我得先休息。" if blocked(g,id) else "我眼下在"+b.state(g,id)+"。")
	elif clean.begins_with("这次调查你觉得") and g.s.currents.open and id in g.s.currents.open.crew:
		text=g.currents.status(g,id)+"。"+g.s.currents.open.cause
	elif clean.begins_with("你现在最拿手") and g.currents.road.proof(s,id)!="":
		text=g.currents.road.proof(s,id)+"。"+b.state(g,id)
	elif g.wild.recollect(g,id,clean)!="":
		text=g.wild.recollect(g,id,clean)
	elif mentions(clean,["最近怎么样","新鲜事","约定","梦想","近况"]):
		var life=g.Social.context(g,id,clean)
		var part=life["尚未解决"]+life["重要亲历"]
		text=(part[0]+"。" if part else "")+"我的打算是"+life["人生志向"]
	elif f.has("arc") and f.arc.state!="" and mentions(clean,["到哪一步","进度","达成","办得怎样","卡在"]):
		text=g.Agent.Goals.summary(g,id)+"。"+(f.arc.log.back().right(35) if f.arc.state=="review" and f.arc.log else "我想"+f.arc.title.left(32))
	elif f.has("arc") and f.arc.state=="active" and g.party.id(g)!=id and mentions(clean,["为什么","打算","下一步"]):
		text=f.arc.reason.left(44)+"。我眼下在"+b.state(g,id)+"。"
	elif ctx.status.has("career") and mentions(clean,["志向","生涯","职业","长期","将来","以后想"]):
		text=ctx.status.career+"。"+ctx.status.motive
	elif mentions(clean,["几单","运费","收入","行会","团资"]) and ctx.status.has("society"):
		text=ctx.status.society
	elif ctx.status.has("shipment") and mentions(clean,["去哪","运单","送货","取货","运货","同伴","同行"]):
		var o=ctx.status.shipment
		var leg="要从"+o["提货"]+"取货" if o["进度"]=="前往取货" else "已经提货"
		text="我要给%s运%d份%s，%s。"%[o["送达"],o["数量"],o["货物"],leg]
		if ctx.status.actual_partner!="无": text+="和我同行的是"+ctx.status.actual_partner+"。"
	elif ask_trade(clean):
		var fact=ctx.status.get("last_trade","")
		text="我记得，"+fact+"。" if fact!="" else "记不清这笔交易了。"
	elif ctx.status.has("company") and mentions(clean,["跟谁","同行","同伴","队友","带队","领队","组队","队长","你在哪"]):
		text="这趟由"+ctx.status.company["领队"]+"领队，和我同行的是"+ctx.status.actual_partner+"。"
	elif ctx.status.get("team_history","")!="" and mentions(clean,["上次","同伴","队友","搭伙","组队","领队","师徒","同行","师傅","跟谁学","谁教"]):
		text=ctx.status.team_history.left(80)
	elif experience!="" and ("上次" in clean or "远行" in clean or "去过" in clean or "有什么收获" in clean):
		text="我"+experience+"。"
	elif b.roam.destination(f)!="" and ("为什么" in clean or "打算" in clean or "想去" in clean):
		text="我想"+b.roam.PROFILES[id][f.mission]+"。这趟要"+b.ROUTES[f.mission]+"。"
	elif clean in ["为什么","为什么？","然后呢","然后呢？","接着呢","接着呢？"] and not g.radio.context(id).is_empty():
		text="刚才说的是"+f.brief+"。"+b.PEOPLE[id][2]+"，所以我得留心物资和路况。"
	elif "记得" in clean or "上次" in clean:
		var memories=b.recall(g,id,f.mission,"player",1)
		text="我记得，"+memories[0] if memories else "我们还没一起出过门呢。"
	elif "哪" in clean or "在做" in clean:
		if id=="xia" and s.joined: text=g.partner_goal()
		elif s.market.team==id and f.jobs.is_empty(): text="我在这里等你。" if f.stance=="wait" and s.clock<f.until else "我跟你走，路上互相照应。"
		elif not f.jobs.is_empty():
			var stage=f.jobs[0]
			var next_stop=b.LABEL[stage]
			var voices={"shi":"走，去%s。我来探路。","mi":"我去%s，先看清路再动身。","wu":"我正赶去%s，可别抢先。","xia":"去%s，得亲眼确认。","tao":"下一站是%s，驿站得备好补给。"}
			text=voices.get(id,"我正往%s去，等我回港再聊。")%next_stop
			if stage=="meet": text="我正赶来和你会合。碰上你就好。"
			if stage=="sleep": text="这一趟先歇脚。等会儿再动身。"
			if stage=="report": text="我要回柜台交差，折枝驿见。"
			if stage=="buy": text="先买好干粮，再"+b.ROUTES.get(f.mission,"出发")+"。"
			if stage=="cook": text="刚打了井水，我在给大家做饭。"
			if stage in ["supplies","cook","east_pier"] and f.mission in b.roam.MISSIONS:
				text="先到"+next_stop+"，然后"+b.ROUTES[f.mission]+"。"
		elif blocked(g,id): text="刚才说好了，我要再歇一会儿。"
		elif id in g.People.R.ISLAND and g.People.on_duty(g,id):
			var a=f.shore
			var place=g.sea.Coast.SITES[a.dest][1]
			text="我在"+g.map.area(f.actor.pos)+"，下一站是"+place+"。" if not g.society.busy(g,id) else b.state(g,id)
		else: text="我在"+g.map.area(b.actor(s,id).pos)+"歇脚。"+text
	var ok=apply(g,id,action,text,"本地","chat")
	if ok: g.radio.remember(id,line,g.s.folk[id].dialog.back().text,"本地")
	return ok
