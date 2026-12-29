extends RefCounted
# Only attested results are persisted. A single fight or repeating a single
# action can never supply both the breadth and the time needed for a craft.
const R=preload("res://registry.gd")
const DEEDS={
	"guard":{"venture":"险途护卫","evade":"避开蓄击","parry":"格挡重击","interrupt":"打断扑击","duel":"近战制敌","thorn":"近斩棘藤","champion":"击破强敌"},
	"scout":{"venture":"险途寻路","find_rill":"查泉痕","find_chime":"查铃痕","find_foam":"查潮痕","clue_first":"实查首印","clue_second":"实查次印",
		"verify_dew":"验稳水路","verify_echo":"验稳林道","verify_wake":"验稳航路",
		"trace_dew":"循水迹","trace_echo":"循风迹","trace_wake":"循潮迹","repair_dew":"补勘水路","repair_echo":"补勘林道","repair_wake":"补勘航路"},
	"weave":{"venture":"险途施术","master_fire":"掌握余焰","master_bolt":"掌握回响","master_gale":"掌握回锋","master_spike":"掌握霜扇","master_quake":"掌握石阵","master_tide":"掌握回澜",
		"duo_dew":"雾衣共鸣","duo_echo":"回风共鸣","duo_wake":"引航共鸣","test_dew":"试雾衣","test_echo":"试回风阵","test_wake":"试引航焰"},
	"aid":{"venture":"险途协作","rescue":"救起同伴","screen":"替人挡刺","joint":"合校潮纹","relief":"送米汤","medicine":"配药","teach":"授术","share":"共研遗迹",
		"pair_dew":"合勘水路","pair_echo":"合勘林道","pair_wake":"合勘航路","teach_dew":"教雾衣","teach_echo":"教回风阵","teach_wake":"教引航焰"}}
const ADVANTAGE={"guard":"截刺后短暂架盾","weave":"接续命中可隔六秒","scout":"远辨古迹线索","aid":"授术可传进阶笔记"}
const USE={"guard":"收剑也能截下同伴身边的飞刺","scout":"循迹时预防复查才出现的新压力","weave":"单术可借已验证的共鸣加固","aid":"同场合勘后能传授一门基础术"}
const BEGIN={"guard":"闪开蓄击，再试试近身制敌","scout":"亲查两种遗迹的线索","weave":"练成一组配对法术的两招进阶式","aid":"教会同伴一招，再结伴合勘"}
const LESSON={"guard":"格挡或击破强敌，配合打断","scout":"查旧迹后补勘，或独自循迹稳住险情",
	"weave":"同一术理现场验证并在战斗中共鸣","aid":"同一异象合勘并示范，或救人后授术"}
const SITES={"dew":"rill","echo":"chime","wake":"foam"}
const FORMS={"dew":["fire","spike"],"echo":["gale","quake"],"wake":["bolt","fire"]}
const GAP=45.0
const TENURE=180.0
const LIMIT=6

static func practice(track):
	return track and track.drills>=2 and track.deeds.size()>=2

static func enough(track):
	# A 5.11 track without a route keeps its original graduation forever.
	return practice(track) and track.get("route512","legacy")!=""

static func trained(s,id,key):
	return enough(s.currents.get("expertise",{}).get(id,{}).get("skills",{}).get(key,{}))

static func has_one(d,options):
	for item in options:
		if item in d: return true
	return false

# The first discipline follows a pair of related experiences. Surveying two
# old sites is enough to take up scouting, but cannot qualify as a second art.
static func foundation(key,d):
	match key:
		"guard": return has_one(d,["parry","evade"]) and has_one(d,["duel","thorn","interrupt","champion"])
		"scout":
			if "find_foam" in d and has_one(d,["clue_first","clue_second"]): return true
			return d.filter(func(v):return v.begins_with("find_")).size()>=2
		"weave":
			for pair in FORMS.values():
				if "master_"+pair[0] in d and "master_"+pair[1] in d: return true
		"aid":
			if "joint" in d and "relief" in d: return true
			return has_one(d,["teach","rescue","share","screen"]) and has_one(d,["pair_dew","pair_wake","pair_echo","joint"])
	return false

# Return the actual pair for the character sheet. Methods must transfer to
# the same problem: testing one combo and fighting with another won't work.
static func application(key,d):
	for k in SITES:
		var a={"weave":"test_"+k,"aid":"pair_"+k,"scout":"find_"+SITES[k]}.get(key,"")
		if a not in d: continue
		var b={"weave":"duo_"+k,"aid":"teach_"+k,"scout":"verify_"+k}[key]
		if b in d: return [a,b]
		if key=="scout" and "repair_"+k in d: return [a,"repair_"+k]
	if key=="guard" and "interrupt" in d and has_one(d,["parry","champion"]):
		return ["interrupt","champion" if "champion" in d else "parry"]
	if key=="aid" and "rescue" in d and has_one(d,["teach","screen"]):
		return ["rescue","teach" if "teach" in d else "screen"]
	if "venture" in d:
		for deed in d:
			var area=deed.get_slice("_",0)
			if area in {"guard":["parry","evade","interrupt"],"scout":["find","repair","trace"],
					"weave":["duo"],"aid":["teach","rescue","share","pair"]}[key]:
				return ["venture",deed]
	return []

static func applied(s,id,key):
	var t=s.currents.get("expertise",{}).get(id,{}).get("skills",{}).get(key,{})
	return enough(t) and not application(key,t.deeds).is_empty()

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
		var first=0
		var tagged=0
		for key in p.skills:
			var track=p.skills[key]
			if key not in DEEDS or not track is Dictionary or track.size()!=3+int(track.has("route512")) or not track.get("deeds") is Array: return false
			if not track.get("drills") is int or track.drills<1 or track.drills>LIMIT: return false
			if not track.get("at") is float or not is_finite(track.at) or track.at<(track.drills-1)*GAP or track.at>now: return false
			if not track.deeds or track.deeds.size()>DEEDS[key].size(): return false
			for deed in track.deeds:
				if deed not in DEEDS[key] or track.deeds.count(deed)!=1: return false
				if deed.begins_with("verify_") and "trace_"+deed.get_slice("_",1) not in track.deeds: return false
			if track.has("route512"):
				tagged+=1
				if track.route512 not in ["","first","applied","legacy"]: return false
				if track.route512!="" and not practice(track): return false
				if track.route512=="first":
					if not foundation(key,track.deeds): return false
					first+=1
				elif track.route512=="legacy":
					if track.deeds.filter(func(d):return d!="venture" and not d.begins_with("verify_")).size()<2: return false
					first+=1
				elif (track.route512=="applied")!=(practice(track) and not application(key,track.deeds).is_empty()): return false
			elif track.deeds.any(func(d):return d=="venture" or d.begins_with("verify_")): return false
			if enough(track): learned=true
		if tagged!=0 and tagged!=p.skills.size(): return false
		if first>1 and p.skills.values().any(func(t):return t.get("route512")=="first"): return false
		if not p.skills or learned!=(p.best!=""): return false
		if learned and p.since<GAP+TENURE*p.changes: return false
		if not learned and (p.since!=0 or p.changes): return false
		for key in [p.best,p.pick]:
			if key!="" and not enough(p.skills.get(key,{})): return false
	return true

static func add(s,id,key,deed,drill=true):
	if deed not in DEEDS[key]: return false
	var c=s.currents
	if not c.has("expertise"): c.expertise={}
	if not c.expertise.has(id): c.expertise[id]={"skills":{},"best":"","pick":"","since":0.0,"changes":0}
	var p=c.expertise[id]
	# Upgrade a person's whole ledger together, only on an actual event.
	# This also makes a missing route on a new secondary a validation error.
	for prior in p.skills.values():
		if not prior.has("route512"): prior.route512="legacy" if practice(prior) else ""
	if not p.skills.has(key): p.skills[key]={"deeds":[],"at":-GAP,"drills":0,"route512":""}
	var track=p.skills[key]
	var qualified=enough(track)
	if not qualified: track.route512=""
	if deed not in track.deeds: track.deeds.append(deed)
	if drill and track.drills<LIMIT and s.clock>=track.at+GAP:
		track.drills+=1
		track.at=float(s.clock)
	if not qualified and practice(track):
		if application(key,track.deeds): track.route512="applied"
		elif p.best=="" and foundation(key,track.deeds): track.route512="first"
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
	var pair=application(key,deeds)
	var labels=(pair if pair else deeds.slice(0,3)).map(func(d):return DEEDS[key][d])
	return "、".join(labels)+("等" if not pair and deeds.size()>3 else "")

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
