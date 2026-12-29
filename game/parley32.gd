extends RefCounted
# One invitation belongs to two specific actors and a particular incident.
# A proposed lesson, ration or reward is never booked on speech alone.
const LABELS={"rally":"提议均分","claim":"领队多一份","barter":"议价换粮","counter":"改议分配","agree":"接受条件"}
const RANK=7
var can_wait=false
var sent=[]

func mark_sent(g,id):
	var d=g.s.saga.dialog
	sent=[id,d.seq,d.step]

func rank(g,id):
	if id!=g.tales.speaker(g): return 0
	var d=g.s.saga.dialog
	return 0 if sent==[id,d.seq,d.step] else RANK

func title(g,choice):
	if choice.begins_with("teach_"):
		return "提议教"+g.study.NAMES.get(choice.trim_prefix("teach_"),"法术")
	return LABELS.get(choice,"")

func observe(ai,g=null):
	# Leave the second reply a chance after both lanes cool down. Normal
	# conversation, account backoffs and the global sliding cap still win.
	can_wait=false
	if not ai.has_method("flights") or not ai.supports_dialog or ai.mode=="" or ai.blocked(): return
	if ai.pool==null: return
	if ai.get("direct")!=null and (not ai.pool.autonomous(ai) or (Time.get_ticks_msec()+2000<ai.pool.next_major and not ai.pool.paired(g))): return
	var plans=ai.pool.plan_times
	can_wait=ai.pool.quiet_until<=Time.get_ticks_msec()+2000 and (plans.size()<ai.pool.MAX_PLANS or Time.get_ticks_msec()-plans.front()>ai.pool.COOLDOWN-2000)

func waiting(g,id):
	if not can_wait or id!=g.tales.speaker(g): return false
	var d=g.s.saga.dialog
	return sent!=[id,d.seq,d.step] and g.s.clock<minf(d.ready+13.5,d.until-9.0)

func held(g,id):
	# Couriers are also unavailable to the guild, but have no right to
	# answer a party invitation in the middle of their shipment.
	if not g.s.has("saga"): return false
	var d=g.s.saga.dialog
	return g.tales.member(g,id) or id in [d.get("a"),d.get("b")]

func valid_offer(g,d,offer):
	var a=g.s.folk[d.a]
	var b=g.s.folk[d.b]
	if offer in ["rally","claim"]: return true
	if offer=="barter": return a.rations>0 and b.coin>0
	return offer.begins_with("teach_") and offer.trim_prefix("teach_") in g.study.NAMES and g.tales.can_teach(g,d.a,d.b,offer.trim_prefix("teach_"))

func split_text(split):
	return "领队两份，其他人各一份" if split=="lead" else "全队平分"

func terms(g,d,offer,split):
	var a=g.guild.tag(d.a)
	var b=g.guild.tag(d.b)
	var line=a+("领队拿两份，其他人各一份" if split=="lead" else "领队，全队平分")
	if offer=="barter": line+="。"+a+"出一份干粮，"+b+"付一枚铜钱"
	elif offer.begins_with("teach_"): line+="。"+a+"教"+b+g.study.NAMES[offer.trim_prefix("teach_")]
	return line

# Both the speech bubble and saved records derive from the same *pre-action*
# offer. The speaker cannot make a binding claim through the free-text channel.
func spoken(g,id,choice,_say):
	var d=g.s.saga.dialog
	if choice=="decline" and preload("res://voice511.gd").reason(_say)!="": return _say
	if choice=="decline": return "这趟我不跟"+g.guild.tag(d.b if id==d.a else d.a)+"结伴，条件作罢。"
	var offer="提议"+terms(g,d,choice,"lead" if choice=="claim" else "equal")+"？"
	if choice=="agree": offer="同意！"+terms(g,d,d.offer,d.split)
	if choice=="counter": offer="改成"+terms(g,d,d.offer,"equal" if d.split=="lead" else "lead")+"？"
	# Keep only a short subjective motive, never model-supplied deal terms.
	var idea=_say.get_slice("。",0)
	if idea.length() in range(4,23) and RegEx.create_from_string("^我(担心|怕|想先|在意|看重|更在意|更看重|盼着)").search(idea) and not RegEx.create_from_string("[0-9一二三四五六七八九十两份铢钱付给教分粮买卖换队已过撤拒不]|答应|成交|记得|同意|承诺|分成").search(idea):
		return offer+"　"+idea+"。"
	return offer

func options(g,id):
	if id=="" or id!=g.tales.speaker(g): return {}
	var s=g.s
	var d=s.saga.dialog
	if s.clock>=d.until or s.clock<d.ready or s.saga.event.is_empty(): return {}
	for who in [d.a,d.b]:
		if g.council.blocked(g,who) or g.guild.actor(s,who).hp<=0: return {}
	var opts={}
	if d.step=="open":
		opts.rally=terms(g,d,"rally","equal")
		opts.claim=terms(g,d,"claim","lead")
		if valid_offer(g,d,"barter"): opts.barter=terms(g,d,"barter","equal")
		for key in s.folk[d.a].study.skills:
			if g.tales.can_teach(g,d.a,d.b,key):
				opts["teach_"+key]=terms(g,d,"teach_"+key,"equal")
	else:
		if not valid_offer(g,d,d.offer): return {}
		opts.agree="同意"+terms(g,d,d.offer,d.split)
		if d.step=="reply":
			opts.counter="改议"+terms(g,d,d.offer,"equal" if d.split=="lead" else "lead")+"，待对方确认"
	opts.decline="不结伴，各做自己的打算"
	return opts

func local_choice(g,id):
	var opts=options(g,id)
	if opts.is_empty(): return ""
	var s=g.s
	var d=s.saga.dialog
	var peer=d.b if id==d.a else d.a
	var f=s.folk[id]
	var p=s.folk[peer]
	var rel=link(g,id,peer)
	var trust=f.trust.get(peer,0)+g.Social.reliability(g,id,peer)
	var wary=trust<0 or rel.get("rival",0)>rel.get("shared",0)
	if trust<=-3 or g.guild.actor(s,id).hp<35: return "decline"
	if d.step=="open":
		if not p.rations and f.rations>1 and opts.has("barter") and (id=="tao" or wary or f.coin<2): return "barter"
		if not wary:
			for key in g.guild.apprentice.INTERESTS[peer]:
				if opts.has("teach_"+key): return "teach_"+key
		if (id=="wu" and trust<1) or wary: return "claim"
		return "rally"
	if d.step=="reply":
		if d.offer=="barter" and f.rations>=2 and trust<1: return "decline"
		if d.split=="lead" and (trust<2 or id=="wu" or wary): return "counter"
		if wary and trust<=-2: return "decline"
	if d.step=="counter" and (wary or (id=="wu" and f.coin<=0)): return "decline"
	return "agree"

func link(g,id,peer):
	return g.s.saga.links.get(id+"_"+peer,{})

func relationship(g,id,peer):
	var rel=link(g,id,peer)
	return {"共同约定":g.Social.tie(g,id,peer),"信任":g.s.folk[id].trust.get(peer,0),"共同行程":rel.get("shared",0),"交易":rel.get("deals",0),
		"竞争":rel.get("rival",0),"向对方学过":rel.get("mentor",[]).map(func(k):return g.study.NAMES.get(k,k)),
		"教过对方":link(g,peer,id).get("mentor",[]).map(func(k):return g.study.NAMES.get(k,k))}

func describe(g,id):
	var s=g.s
	var b=g.guild
	var d=s.saga.dialog
	var peer=d.b if id==d.a else d.a
	var other=s.folk[peer]
	var e=s.saga.event
	var topic={"事件编号":e.serial,"协商编号":d.seq,"委托":e.title,"缘由":e.why,"报酬池":str(e.purse)+"灯铢，余数按战斗贡献分配","存活敌人":e.foes.filter(func(k):return g.by_id(k)!=null and g.by_id(k).hp>0).size(),
		"发起人":b.tag(d.a),"固定领队":b.tag(d.a),"发言对象":b.tag(peer),"阶段":{"open":"主动提议","reply":"应邀表态","counter":"考虑还价"}[d.step],
		"关系":relationship(g,id,peer),"对方信任":other.trust.get(id,0),"对方目标":b.PEOPLE[peer][2],"对方干粮":other.rations,
		"对方志向":g.council.vocation.info(g,peer),"对方铜钱":other.coin,"对方生命":b.actor(s,peer).hp,"对方法术":b.apprentice.facts(g,peer)["法术"]}
	if d.step!="open":
		topic["当前条件"]=terms(g,d,d.offer,d.split)
		topic["对方原话"]=d.line
		topic["对方来源"]=d.source
	return topic

func context(g,id):
	var opts=options(g,id)
	opts.erase("decline")
	if not opts: return {}
	var b=g.guild
	var d=b.PEOPLE[id]
	var topic=describe(g,id)
	var f=g.s.folk[id]
	var status=g.council.situation(g,id)
	status.negotiation=topic
	status.current="正在"+topic["阶段"]
	var memories=g.council.memories(g,id,topic["发言对象"]+"的关系与传授",status)
	return {"name":d[0],"revision":f.agenda,"traits":d[1]+"，"+d[3],"goal":d[2],"options":opts,"memories":memories,"status":status}

func annotate(g,id,status,chat):
	if not g.s.has("saga"): return status
	var saga=g.s.saga
	var t=saga.team
	var b=g.guild
	if chat:
		var past=g.tales.history(g,id)
		if past!="": status.team_history=past.left(260)
		var links={}
		for other in b.IDS+["player"]:
			if other!=id and (link(g,id,other) or link(g,other,id)): links[b.tag(other)]=relationship(g,id,other)
		if links: status.relationships=links
	if t:
		if t.player: status.traveller.unaccompanied=false
		if id in t.ids:
			var peers=[]
			for other in t.ids:
				if other!=id: peers.append(b.tag(other))
			if t.player: peers.append("旅人")
			status.actual_partner="、".join(peers) if peers else "无"
			status.with_player=t.player
			status.current={"prep":"整备","out":"赴约","return":"回程"}.get(t.phase,"同行")
			status.company={"领队":b.tag(t.lead),"分配":split_text(t.split),"委托":saga.event.get("title","")}
	elif held(g,id):
		status.current="商议同行，尚未成队"
	return status
