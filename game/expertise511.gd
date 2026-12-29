extends RefCounted
# Only attested results are persisted. A single fight or repeating a single
# action can never supply both the breadth and the time needed for a craft.
const R=preload("res://registry.gd")
const DEEDS={
	"guard":{"evade":"避开蓄击","parry":"格挡重击","interrupt":"打断扑击","duel":"近战制敌","thorn":"近斩棘藤","champion":"击破强敌"},
	"scout":{"find_rill":"查泉痕","find_chime":"查铃痕","find_foam":"查潮痕","clue_first":"实查首印","clue_second":"实查次印",
		"trace_dew":"循水迹","trace_echo":"循风迹","trace_wake":"循潮迹","repair_dew":"补勘水路","repair_echo":"补勘林道","repair_wake":"补勘航路"},
	"weave":{"master_fire":"掌握余焰","master_bolt":"掌握回响","master_gale":"掌握回锋","master_spike":"掌握霜扇","master_quake":"掌握石阵","master_tide":"掌握回澜",
		"duo_dew":"雾衣共鸣","duo_echo":"回风共鸣","duo_wake":"引航共鸣","test_dew":"试雾衣","test_echo":"试回风阵","test_wake":"试引航焰"},
	"aid":{"rescue":"救起同伴","screen":"替人挡刺","joint":"合校潮纹","relief":"送米汤","medicine":"配药","teach":"授术","share":"共研遗迹",
		"pair_dew":"合勘水路","pair_echo":"合勘林道","pair_wake":"合勘航路","teach_dew":"教雾衣","teach_echo":"教回风阵","teach_wake":"教引航焰"}}
const ADVANTAGE={"guard":"截刺后短暂架盾","weave":"接续命中可隔六秒","scout":"远辨古迹线索","aid":"授术可传进阶笔记"}
const GAP=45.0
const TENURE=180.0
const LIMIT=6

static func enough(track):
	return track and track.drills>=2 and track.deeds.size()>=2

static func trained(s,id,key):
	return enough(s.currents.get("expertise",{}).get(id,{}).get("skills",{}).get(key,{}))

# Weathering another attack or joining another identical expedition proves
# persistence. A new method and a completed learning cycle count separately.
static func strength(track):
	var areas={}
	var deeds=track.deeds
	for deed in deeds:
		var area=deed.get_slice("_",0)
		if area=="thorn": area="duel"
		elif area=="joint": area="pair"
		elif area=="medicine": area="relief"
		areas[area]=true
	var applied="champion" in areas and ("interrupt" in areas or "parry" in areas)
	for k in ["dew","echo","wake"]:
		if "test_"+k in deeds and "duo_"+k in deeds: applied=true
		if "pair_"+k in deeds and "teach_"+k in deeds: applied=true
		if "trace_"+k in deeds and "repair_"+k in deeds: applied=true
	if "trace_wake" in deeds and "find_foam" in deeds and "clue" in areas: applied=true
	return mini(areas.size(),3)*2+mini(track.drills,4)+int(applied)*2

static func valid(c,now=INF):
	if not c.has("expertise"): return true
	if not c.expertise is Dictionary or not c.has("habits"): return false
	for id in c.expertise:
		var p=c.expertise[id]
		if id not in R.OWNERS or not p is Dictionary or p.size()!=5 or not p.get("skills") is Dictionary: return false
		if not p.get("best") is String or not p.get("pick") is String: return false
		if p.pick!="" and id!="player": return false
		if not p.get("since") is float or not is_finite(p.since) or p.since<0 or p.since>now: return false
		if not p.get("changes") is int or p.changes<0: return false
		var learned=false
		for key in p.skills:
			var track=p.skills[key]
			if key not in DEEDS or not track is Dictionary or track.size()!=3 or not track.get("deeds") is Array: return false
			if not track.get("drills") is int or track.drills<1 or track.drills>LIMIT: return false
			if not track.get("at") is float or not is_finite(track.at) or track.at<(track.drills-1)*GAP or track.at>now: return false
			if not track.deeds or track.deeds.size()>DEEDS[key].size(): return false
			for deed in track.deeds:
				if deed not in DEEDS[key] or track.deeds.count(deed)!=1: return false
			if enough(track): learned=true
		if not p.skills or learned!=(p.best!=""): return false
		if learned and p.since<GAP+TENURE*p.changes: return false
		if not learned and (p.since!=0 or p.changes): return false
		for key in [p.best,p.pick]:
			if key!="" and not enough(p.skills.get(key,{})): return false
	return true

static func add(s,id,key,deed):
	if deed not in DEEDS[key]: return false
	var c=s.currents
	if not c.has("expertise"): c.expertise={}
	if not c.expertise.has(id): c.expertise[id]={"skills":{},"best":"","pick":"","since":0.0,"changes":0}
	var p=c.expertise[id]
	if not p.skills.has(key): p.skills[key]={"deeds":[],"at":-GAP,"drills":0}
	var track=p.skills[key]
	var qualified=enough(track)
	if deed not in track.deeds: track.deeds.append(deed)
	if track.drills<LIMIT and s.clock>=track.at+GAP:
		track.drills+=1
		track.at=float(s.clock)
	if not enough(track): return false
	# Keep an earned vocation on ties. An alternative needs sustained
	# evidence, never an ordering preference, a borrowed seal or a streak.
	if p.best=="" or (key!=p.best and s.clock>=p.since+TENURE and strength(track)>=strength(p.skills[p.best])+2):
		if p.best!="": p.changes+=1
		p.best=key
		if p.pick==key: p.pick=""
		p.since=float(s.clock)
	return not qualified

static func facts(s,id,key):
	var track=s.currents.get("expertise",{}).get(id,{}).get("skills",{}).get(key,{})
	if not track: return ""
	var deeds=track.deeds
	var labels=deeds.slice(0,3).map(func(d):return DEEDS[key][d])
	return "、".join(labels)+("等" if deeds.size()>3 else "")

static func next_style(s):
	var p=s.currents.get("expertise",{}).get("player",{})
	if not p or p.best=="" or "carry" in s.currents.stones.values(): return ""
	var options=[p.best]
	for key in DEEDS:
		if key!=p.best and trained(s,"player",key): options.append(key)
	if options.size()<2: return ""
	var active=p.pick if p.pick!="" else p.best
	return options[(options.find(active)+1)%options.size()]

static func choose(g):
	var choice=next_style(g.s)
	if choice=="": return
	var p=g.s.currents.expertise.player
	var old=p.pick
	p.pick=choice if choice!=p.best else ""
	if not g.save(): p.pick=old
