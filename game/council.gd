extends RefCounted
# Wall-clock rate limits belong to Advisor. This queue only picks the traveller.
const ORDERS={"assist":"转动绞盘","hold":"原地守位","follow":"回到身边","cover":"攻击威胁","scout":"检查线索","gather":"搜集补给","retreat":"先回驿站","rescue":"救援"}
const TITLES={"meet_up":"前来会合","push":"赶路","cautious":"谨慎行进","share":"送出干粮","supply":"送粮到火塘","break":"协助破防","screen":"贴身掩护",
	"survey_stop":"顺道查水槽","gather_stop":"顺道采药","turn_back":"折返休养","decline":"暂缓","talk":"交谈","wait":"原地等候","resume":"继续同行"}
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
	var party=g.party.id(g)==id
	if not party and f.jobs.is_empty():
		if s.clock>=f.at and a.hp>=35: return 4
		# An experienced traveller may plan a little before departure.
		if f.trips>0 and f.at-s.clock<=3 and a.hp>=45: return 3
		return 0
	if party and g.combat.boss.nearby(g)!=null and g.party.together(g,6):
		return 5 if f.stance not in ["break","screen"] else 0
	# Make a high-level choice at departure. A long road and its intermediate
	# stops do not generate extra automatic requests off screen.
	if b.distant(g,id) or (f.mission in b.roam.MISSIONS and not party): return 0
	if not f.jobs or f.work>0 or f.stance!="" or f.jobs[0] in ["pair","meet","aid","cook","sleep","buy","remedy","supplies","report"]: return 0
	var far=a.pos.distance_to(b.route(g,id))
	if far<15: return 0
	if a.hp<68 or (not party and (s.p.hp<55 or s.food<2) and f.rations>0 and a.pos.distance_to(s.p.pos)<30): return 3
	if can_invite(g,id) or (far>=32 and not party): return 1
	return 0

var considered={}

func dispatch(g,ai,start=""):
	if not ai.supports_plans: return false
	var pool=ai.pool if ai.has_method("flights") else null
	var worker=pool.planning(ai) if pool!=null else ai
	if worker==null or not worker.ready_for_plan() or not worker.pending.is_empty(): return false
	if start=="" and g.s.clock<scan: return false
	scan=g.s.clock+0.35
	var order=[]
	var ranks={}
	for id in g.guild.IDS:
		if start!="" and start!=id: continue
		if pool!=null and pool.active(ai,id): continue
		var f=g.s.folk[id]
		var rank=priority(g,id)
		if rank<=0: continue
		if rank!=4 and g.s.clock<field_backoff.get(id,0): continue
		if rank==1 and considered.get(id,[])==[f.trips,f.mission,f.jobs[0]]: continue
		ranks[id]=rank
		order.append(id)
	order.sort_custom(func(a,b):
		if ranks[a]!=ranks[b]: return ranks[a]>ranks[b]
		return g.s.folk[a].turn<g.s.folk[b].turn)
	for id in order:
		var f=g.s.folk[id]
		var mode="plan" if ranks[id]==4 else "field"
		if mode=="field" and (not worker.supports_dialog or start!=""): continue
		if worker.request_plan(id,g,"",mode):
			if pool!=null: pool.dispatched()
			turn(g,id)
			current=id
			if f.jobs.is_empty() and g.party.id(g)!=id: g.guild.pending[id]=g.s.clock+10.0
			if ranks[id]==1: considered[id]=[f.trips,f.mission,f.jobs[0]]
			field_backoff[id]=g.s.clock+(8.0 if ranks[id]==5 else 18.0)
			return true
	return false

func resolved(g,id,kind,ok):
	current=""
	if not ok and g.guild.pending.has(id):
		if g.s.clock<g.s.folk[id].at or g.s.folk[id].jobs or g.council.blocked(g,id): g.guild.pending.erase(id)
		else: g.guild.pending[id]=g.s.clock

func tick(g,ai):
	dispatch(g,ai)
	for id in g.guild.IDS:
		var f=g.s.folk[id]
		if f.stance!="" and f.until<=g.s.clock: f.stance=""

func can_invite(g,id):
	var s=g.s
	var f=s.folk[id]
	var a=g.guild.actor(s,id)
	if s.p.hp<=0 or s.joined or s.market.team!="" or f.lost or f.mate!="" or blocked(g,id): return false
	if not g.guild.viable(g,f) or f.met>=s.market.season or a.hp<45 or a.pos.distance_to(s.p.pos)>=18: return false
	if s.food<g.guild.food_needed(g,id): return false
	if g.enemy(s.p.pos,6)!=null: return false
	for other in g.guild.IDS:
		if "meet" in s.folk[other].jobs: return false
	return true

func routes(g,id,opts):
	# Both solo and shared variants must still be possible on arrival of the reply.
	if not can_invite(g,id): return
	var choices=opts.keys()
	var eastern=choices.filter(func(k):return k in g.guild.roam.MISSIONS)
	if eastern and choices.size()>5:
		choices.erase(eastern.front())
		choices.push_front(eastern.front())
	for key in choices:
		if key not in ["forage","survey","seed","pipe","note","botany","garden","bridge","watch","supply"] and key not in g.guild.roam.MISSIONS: continue
		if id!="tao" and not g.guild.affordable(g.s.folk[id],key): continue
		if opts.size()>=10: break
		opts["invite_"+key]="先当面邀旅人，再"+g.guild.ROUTES[key]+"。被拒仍可独行"

func start_meet(g,id):
	var f=g.s.folk[id]
	f.met=g.s.market.season
	f.invite_until=0.0
	f.meet_deadline=g.s.clock+22.0
	f.jobs.push_front("meet")
	f.work=0.0
	f.stuck=0.0
	g.guild.remember(g,id,"detour","前往旅人身旁，邀请同行")

func ask_trade(line):
	return "岚铎" in line or "铁匠" in line or "交易" in line or "换了" in line or "铁铺" in line

func last_trade(f):
	for i in range(f.mem.size()-1,-1,-1):
		if f.mem[i].key=="east_market": return f.mem[i].result
	return ""

func detail(g,id,kind,message):
	var b=g.guild
	var s=g.s
	if id not in b.IDS: return {}
	if kind=="plan":
		if blocked(g,id): return {}
		var base=b.context(g,id)
		if base.is_empty(): return {}
		routes(g,id,base.options)
		base.status.merge(situation(g,id))
		return base
	var f=s.folk[id]
	var a=b.actor(s,id)
	var d=b.PEOPLE[id]
	var opts={}
	if kind=="chat": opts.talk="只回应，不改变已经答应的安排"
	var party=(s.joined and id=="xia") or s.market.team==id
	var idle=f.jobs.is_empty() and not party
	var ready=not blocked(g,id) and not f.lost and a.hp>0
	if ready and idle and (s.clock>=f.at or (f.trips>0 and s.clock+14>f.at) or kind=="chat"):
		opts.merge(b.options(g,id))
		if kind=="field": routes(g,id,opts)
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
		if job not in ["report","buy","pair","aid","meet","remedy","east_home","east_market"] and f.work==0.0 and can_invite(g,id):
			opts.meet_up="暂时绕到旅人身旁，邀请加入前往"+b.LABEL[job]+"的行程；只有旅人能确认"
		if f.stance!="push": opts.push="加速走向"+b.LABEL[job]+"，先抵达再整备"
		if f.stance!="cautious": opts.cautious="慢行至"+b.LABEL[job]+"，提前吃粮并扩大戒备范围"
		if s.market.team==id and f.stance!="wait": opts.wait="停步等旅人，遭遇敌人仍会迎战"
		if job not in ["buy","pair","report","aid","supply","meet","remedy"] and f.work==0 and f.mate=="" and not party:
			if a.hp<68: opts.turn_back="放弃"+b.LABEL[job]+"，带上已有物品回驿疗伤"
			if not "survey" in f.known and a.pos.distance_to(b.LOC.survey)<30 and not f.jobs.has("survey"):
				opts.survey_stop="先探查浅槽，再去"+b.LABEL[job]
			if s.market.patch>0 and s.market.herbs<3 and f.harvest<s.market.season and not f.jobs.has("forage") and a.pos.distance_to(b.PLOT)<30:
				opts.gather_stop="绕到西桥带草药，再去"+b.LABEL[job]
	if ready and f.rations>0 and not f.jobs.has("aid") and not f.jobs.has("meet") and not party and b.partner(g,id)=="":
		if (s.food<2 or s.p.hp<55) and a.pos.distance_to(s.p.pos)<36 and a.hp>42:
			opts.share="赶到旅人身边，交出自己的一份干粮"
	if kind=="field" and f.jobs and f.work>0 and f.jobs[0] not in ["buy","pair"]:
		opts.erase("push")
		opts.erase("cautious")
	if opts.is_empty(): return {}
	while opts.size()>10: opts.erase(opts.keys().back())
	var status=situation(g,id)
	if kind=="chat": status.conversation=g.radio.context(id)
	status.merge({"life":a.hp,"food":f.rations,"gear":f.tool,"xp":f.xp,"inventory":f.bag.slice(-6),"bonds":f.trust.duplicate(),
		"place":g.map.area(a.pos),"checked_sites":f.known.duplicate()})
	var recalled=b.recall(g,id,f.mission,"player",5)
	if message!="":
		for e in f.mem:
			if e.key in b.LABEL and b.LABEL[e.key].right(2) in message:
				recalled.push_front(e.result)
		if ask_trade(message):
			var fact=last_trade(f)
			if fact!="":
				status.last_trade=fact
				recalled.push_front("最近一次铁铺交易 · "+fact)
	return {"name":d[0],"revision":f.agenda,"traits":d[1]+"，"+d[3],"goal":d[2],"options":opts,"memories":recalled.slice(0,6),"status":status}

func situation(g,id):
	var s=g.s
	var f=s.folk[id]
	var b=g.guild
	var a=b.actor(s,id)
	var allies=[]
	for other in b.IDS:
		if other!=id and a.pos.distance_to(b.actor(s,other).pos)<10:
			allies.append(b.tag(other)+"·"+s.folk[other].tool+"·"+b.state(g,other))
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
	return {"journey":b.roam.describe(f,id),"destination":b.roam.destination(f),
		"engagement":engagement,"recent_outcomes":f.mem.slice(-3).map(func(e):return e.result),"nearby_people":allies,"actual_partner":b.tag(b.partner(g,id)) if b.partner(g,id)!="" else "无","last_team":team_fact(g,id),"stock_personal":f.rations,"threat":"无" if foe==null else g.combat.boss.title(foe) if foe.get("elite",false) else b.enemy_name(foe),
		"current":b.state(g,id) if not b.pending.has(id) else "准备路线","route":f.jobs.map(func(job):return b.LABEL[job]),
		"with_player":s.market.team==id or (id=="xia" and s.joined),"traveller":{"task":"、".join(tasks),"unaccompanied":not s.joined and s.market.team=="","health":s.p.hp,"energy":int(s.energy),"meals":s.food,"distance":int(a.pos.distance_to(s.p.pos))},
		"medicine":s.market.medicine,"stock":s.camp_stock,"herbs":s.market.herbs,"water":s.garden.mode,"recent":f.brief}

func team_fact(g,id):
	var f=g.s.folk[id]
	for i in range(f.mem.size()-1,-1,-1):
		var entry=f.mem[i]
		if entry.key=="pair": return entry.result
	return "无结伴记录"

func ground(g,id,choice,line):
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

func log_choice(g,id,kind,choice,source,say):
	var s=g.s
	var b=g.guild
	var f=s.folk[id]
	var name_=ORDERS.get(choice.trim_prefix("party_"),TITLES.get(choice,b.ROUTES.get(choice,choice)))
	if choice.begins_with("invite_"): name_="邀你去"+b.LABEL[choice.trim_prefix("invite_")]
	var text=say.left(64)
	f.brief=name_
	if source=="云端": f.clouds+=1
	if choice!="talk":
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
	var text=say.left(64)
	applied.emit(id,kind,choice,source,text)
	if b.watch==id or (b.watch=="" and g.near(b.actor(s,id).pos,7)):
		b.announce(g,id,text)
	if kind=="chat" or source in ["云端","模拟"]:
		g.radio.show(g,id,source,text,name_,9.0 if kind=="chat" else 6.2,kind=="chat")

func apply(g,id,choice,say,source,kind):
	var s=g.s
	var b=g.guild
	if id not in b.IDS: return false
	var f=s.folk[id]
	say=ground(g,id,choice,say)
	var before=s.duplicate(true)
	var c=detail(g,id,kind,"")
	if c.is_empty() or (choice!="decline" and not c.options.has(choice)): return false
	var cancelling=false
	if choice=="decline":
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
	elif choice=="talk": pass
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
	b.pending.erase(id)
	if choice!="talk":
		f.agenda+=1
		f.revision+=1
	log_choice(g,id,kind,choice,source,say)
	if not g.save():
		g.s=before
		b.refresh(g)
		return false
	if cancelling: g.radio.dismiss_invite(id)
	broadcast(g,id,kind,choice,source,say)
	return true

func local_chat(g,id,line):
	var b=g.guild
	var s=g.s
	var f=s.folk[id]
	var ctx=detail(g,id,"chat",line)
	var opts=ctx.options
	var action="talk"
	var text={"shi":"西桥北面有药圃。你别冲太快，我开路。","mi":"我能冻住冲过来的兽。请留些水给种园。","wu":"霜籽谁先找到就归谁。带两块矿石来谈吧。","tao":"没粮了就来柜台。上山之前别把精力用光。","xia":"我想再看看回水铜管，光听说可不算数。"}[id]
	var commands={"来找我":"meet_up","一起走":"meet_up","给我送干粮":"share","帮我破防":"break","掩护我":"screen","慢一点":"cautious","快一点":"push","等我":"wait","先去采药":"gather_stop","去采药":"forage","去巡查":"watch"}
	var clean=line.strip_edges().trim_suffix("。").trim_prefix("请")
	var experience=b.roam.account(f)
	for key in opts:
		if key in b.roam.MISSIONS:
			commands[b.ROUTES[key]]=key
			commands["去"+b.LABEL[key]]=key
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
		else: text="现在办不到。"+("我得先休息。" if blocked(g,id) else "我眼下在"+b.state(g,id)+"。")
	elif ask_trade(clean):
		var fact=last_trade(f)
		text="上次我"+fact+"。" if fact!="" else "我还没有在灯河铁铺换过东西。"
	elif experience!="" and ("上次" in clean or "远行" in clean or "去过" in clean or "有什么收获" in clean):
		text="我"+experience+"。"+("岚铎还帮我修过"+f.tool+"。" if f.rounds.has("east_market") else "")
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
			text=voices[id]%next_stop
			if stage=="sleep": text="这一趟先歇脚。等会儿再动身。"
			if stage=="report": text="我要回柜台交差，折枝驿见。"
			if stage=="buy": text="先买好干粮，再"+b.ROUTES.get(f.mission,"出发")+"。"
			if stage=="cook": text="刚打了井水，我在给大家做饭。"
			if stage in ["supplies","cook","east_pier"] and f.mission in b.roam.MISSIONS:
				text="先到"+next_stop+"，然后"+b.ROUTES[f.mission]+"。"
		elif blocked(g,id): text="刚才说好了，我要再歇一会儿。"
		else: text="我在折枝驿歇脚。"+text
	var ok=apply(g,id,action,text,"本地","chat")
	if ok: g.radio.remember(id,line,g.s.folk[id].dialog.back().text,"本地")
	return ok
