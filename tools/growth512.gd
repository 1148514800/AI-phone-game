extends "branches58.gd"
# Engine comparisons, no model. Location, supply, clock and selected deeds
# are controlled. Both sides of each field comparison reload identical bytes.
const Road=preload("res://waystones.gd")
const Craft=Road.Craft
var initial=""

class World extends "res://expedition.gd":
	func fresh():
		var state=super()
		state.world="575057505750575057505750"
		return state

func run():
	var g=World.new(slot)
	g.s.first={"active":false,"chart":true}
	# Isolate field choices from random combat interruption.
	for m in g.s.monsters:
		for p in [Vector2(33,90),Vector2(36,110),Vector2(50,91)]:
			if m.pos.distance_to(p)<8: m.pos=Vector2(39,120)
	initial=snapshot(g)
	legacy(OS.get_cmdline_user_args()[0].replace("\\","/"))
	paths()
	guard()
	spring()
	survey()
	teaching()
	msg("SUMMARY",{"checks":checks,"failures":issues,"cold_reads":boots,"copies":serial,"controlled":true})
	quit(int(not issues.is_empty()))

func legacy(path):
	var g=fork(path)
	var old=g.vault.restore()
	var c=g.s.currents
	if not check(c.has("expertise") and c.expertise==old.currents.expertise,"unchanged 5.11 career data"): return
	check(g.vault.seq==int(path.get_file().left(12)) and c.habits==old.currents.habits,"legacy load without save or renaming a habit")
	var records=[]
	for who in c.expertise:
		var p=c.expertise[who]
		for key in p.skills:
			var t=p.skills[key]
			check(not t.has("route512"),"actual earlier schema")
			if t.deeds.size()>=2 and t.drills>=2:
				check(Road.trained(g.s,who,key),"5.11 qualification kept")
				records.append([who,key])
	check(records.size()>c.expertise.size(),"legacy second arts present")
	for pair in records:
		Road.adventure(g,pair[0],pair[1])
	g=boot(g)
	for pair in records:
		check(Road.trained(g.s,pair[0],pair[1]),"old art after new work and restart")
	msg("LEGACY",{"file":path.get_file(),"sha256":FileAccess.get_sha256(path),"people":c.expertise.size(),"retained":records.size()})

func drill(g,who,key,deeds):
	for deed in deeds:
		g.s.clock+=Craft.GAP
		Road.record(g,who,key,deed)

func paths():
	var g=fork(initial)
	var s=g.s
	var annals=s.annals.duplicate(true)
	for who in ["mi","wu","player"]:
		drill(g,who,"scout",["find_chime","find_rill"])
		drill(g,who,"guard",["duel","thorn","evade"])
		drill(g,who,"aid",["pair_dew","pair_wake","teach_echo"])
		drill(g,who,"weave",["master_fire","master_spike","test_echo","duo_wake"])
		for key in Craft.DEEDS: check(Road.trained(s,who,key)==(key=="scout"),"unrelated experiences stay in ledger "+who+" "+key)
		check(Road.habit(s,who)=="weave" and Road.specialty(s,who)=="scout","recent != earned "+who)
		check(Road.adventure(g,who,"guard") and Road.trained(s,who,"guard"),"one expedition paired with evasion")
		var before=s.duplicate(true)
		check(not Road.adventure(g,who,"guard") and before==s,"repeated expedition gives no evidence or drill")
		check(not Road.adventure(g,who,"unknown") and not Road.adventure(g,"ghost","guard"),"no phantom awards")
	check(s.annals==annals,"role and life ambition are independent")
	drill(g,"mi","weave",["duo_echo"])
	drill(g,"wu","aid",["teach_wake"])
	check(Craft.applied(s,"mi","weave") and not Craft.applied(s,"wu","weave"),"matching experiment and resonance")
	check(Craft.applied(s,"wu","aid") and not Craft.applied(s,"mi","aid"),"matching survey and lesson")
	g=boot(g)
	s=g.s
	var bad=s.duplicate(true)
	bad.currents.expertise.player.skills.aid.erase("route512")
	check(not g.vault.write(bad),"missing new route cannot look like legacy training")
	bad=s.duplicate(true)
	bad.currents.expertise.player.skills.aid.route512="applied"
	check(not g.vault.write(bad),"reject false mastery")
	bad=s.duplicate(true)
	bad.currents.expertise.player.skills.weave.route512="first"
	check(not g.vault.write(bad),"reject second shortcut")
	bad=s.duplicate(true)
	bad.currents.expertise.player.skills.scout.deeds.append("verify_dew")
	check(not g.vault.write(bad),"no audit without trace")
	msg("PATHS",{"mi":s.currents.expertise.mi,"wu":s.currents.expertise.wu,"player":s.currents.expertise.player})

func guard():
	var g=fork(initial)
	var s=g.s
	s.joined=true
	s.p.pos=Vector2(36,119)
	s.x.pos=s.p.pos+Vector2.RIGHT*3.2
	drill(g,"player","guard",["duel","evade"])
	s.shots=[{"pos":s.x.pos+Vector2.RIGHT},{"pos":s.x.pos+Vector2.RIGHT*3}]
	Road.sweep(g,"player",s.p)
	check(s.shots.size()==2,"ordinary block cannot sweep distant projectiles")
	drill(g,"player","guard",["interrupt","champion"])
	Road.sweep(g,"player",s.p)
	check(s.shots.size()==1 and s.shots[0].pos.distance_to(s.x.pos)>2,"advanced block intercepts only the threat near the ally")
	s.x.pos+=Vector2.RIGHT*2
	s.shots=[{"pos":s.x.pos}]
	Road.sweep(g,"player",s.p)
	check(s.shots.size()==1,"no remote interception")
	msg("GUARD",{"before":2,"after":1,"at_distance":1,"source":Road.proof(s,"player")})

func spring():
	var g=fork(initial)
	var s=g.s
	var relic=g.wild
	var h=Harness.new(g)
	s.p.pos=relic.pos.rill[0]
	h.page="relic_rill"
	relic.action(h,"wild56_trace")
	s.p.pos=relic.pos.rill[1]
	s.water=0
	s.energy=28
	if not check(relic.at_spring(g),"actual water/ice control available at spring"): return
	var base=snapshot(g)
	s.energy=13
	g.cast(false)
	check(s.energy==13 and not s.wild.trails.rill.wet,"decline exhausted cast")
	s.energy=28
	g.cast(true)
	check(s.energy==28 and not s.wild.trails.rill.wet,"no ice without water")
	g.vault.damaged=true
	g.cast(false)
	g.vault.damaged=false
	s=g.s
	check(s.energy==28 and not s.wild.trails.rill.wet,"failed write refunds energy and wet flag")
	g.cast(false)
	check(s.energy==14 and s.wild.trails.rill.wet and s.wild.trails.rill.step==1,"water cast uses spring")
	g.cast(true)
	check(s.energy==14 and s.wild.trails.rill.step==1,"respect previous cast lock")
	s.p.cast=0
	g.cast(false)
	check(s.energy==14,"duplicate water free of charge")
	g=boot(g)
	s=g.s
	g.cast(true)
	check(s.energy==0 and s.water==0 and s.wild.trails.rill.step==2,"ice impression without water bag")
	check(not g.wild.at_spring(g) and s.navigation=="wild" and s.wild.pin=="rill","return to next actual relic")
	var other=fork(base)
	h=Harness.new(other)
	for id in ["wild56_water","wild56_ice"]:
		h.page="relic_rill"
		check(other.wild.copy(other,h.page)[2].any(func(opt):return opt[1]==id),"menu offers "+id)
		other.wild.action(h,id)
		if id=="wild56_water": other.s.p.cast=0
	check(other.s==s,"water and ice button path identical to site menu")
	msg("SPRING",{"start":FileAccess.get_sha256(base),"energy":[28,14,s.energy],"water":s.water,"step":s.wild.trails.rill.step,"next":g.wild.aim(g,"rill")[0]})

func opening(g):
	var s=g.s
	s.market.season+=1
	s.market.patch=1
	s.market.herbs=0
	s.clock+=1
	g.currents.spawn(g)
	var e=s.currents.open
	if not check(e.get("k")=="dew" and e.get("v")==1,"real opening at spring"): return ""
	s.market.herbs=1
	s.p.pos=g.currents.site(e,false)[1]
	click(g,"scan")
	s.p.pos=g.currents.site(e,true)[1]
	s.x.pos=s.p.pos
	check(e.scan and g.s.water>0,"water and sign collected")
	return snapshot(g)

func survey():
	var g=fork(initial)
	var start=opening(g)
	if not check(start!="","saved comparison input"): return
	for arm in ["trace","familiar","reserve","prepared","held","steady","spell","woven","pair","duplicate","late","relief"]:
		g=fork(start)
		var s=g.s
		var c=s.currents
		var e=c.open
		var w=g.currents
		var action=str(e.clue)
		if arm in ["familiar","reserve","prepared","held","steady"]:
			drill(g,"player","scout",["find_chime","find_rill"])
			if arm in ["reserve","held"]: Road.adventure(g,"player","scout")
			if arm in ["prepared","held","steady"]:
				g.study.learn(g,"player","spike")
				for i in 3:
					w.lab.hit(g,"player","fire")
					w.lab.hit(g,"player","spike")
				check(w.lab.level(w.lab.note(s,"player","dew"))==1,"controlled hits establish real combo "+arm)
		elif arm in ["spell","woven"]:
			action="spell"
			g.study.learn(g,"player","spike")
			drill(g,"player","weave",["master_fire","master_spike"])
			if arm=="woven": drill(g,"player","weave",["test_dew","duo_dew"])
		elif arm in ["pair","duplicate"]:
			action="pair"
			s.joined=true
			s.folk.xia.trust.player=1
			if arm=="duplicate": s.folk.xia.study.skills=["fire"]
		s.clock=e.born+190
		s.energy=26
		var focus=s.x.get("focus31",100.0)
		var before=s.water
		click(g,action)
		if not check(c.open.is_empty() and c.after.has("dew"),"real close "+arm): continue
		var f=c.after.dew
		var layers=f.strength
		var token=c.book.back().n
		if arm=="late":
			g.study.learn(g,"player","spike")
			w.lab.active="dew"
			var h=Harness.new(g)
			h.page="research59"
			w.lab.action(h,"bind59")
			var done=s.duplicate(true)
			w.lab.action(h,"bind59")
			check(g.s==done and h.tip=="本轮已验证过 · 等待复查","stale click prioritizes completed transaction")
			s=g.s
			c=s.currents
			f=c.after.dew
			check(s.energy==0 and f.strength==4 and c.book.back().trials.size()==1,"exact cost once")
		if arm in ["reserve","held"]:
			check(f.get("forecast512")==3,"forecast recorded")
			var bad=s.duplicate(true)
			bad.currents.after.dew.forecast512=4
			check(not w.valid(bad),"reject invalid forecast")
			check(g.save() and g.vault.restore()==g.s,"prepared survey can be reloaded")
		var extra=arm in ["familiar","reserve","prepared","held"]
		if extra: s.market.herbs=0
		var habits=c.habits.get("player",[]).duplicate()
		var drills=c.get("expertise",{}).get("player",{}).get("skills",{}).get("scout",{}).get("drills",0)
		s.clock=f.audit
		w.lab.tick(g)
		check(not f.has("audit") and c.checks59==1,"single audit "+arm)
		var won=arm in ["pair","woven","late","held","steady"]
		check(f.won==won,"expected audit "+arm)
		if extra: check(f.strength==layers+int(arm in ["reserve","held"]) and f.need511==4,"one level only, never an automatic win")
		if action==str(e.clue):
			var scout=c.expertise.player.skills.scout
			check(habits==c.habits.player and drills==scout.drills,"audit never repeats the action")
			check(("verify_dew" in scout.deeds)==(arm in ["steady","held"]),"external reinforcement is not solo evidence")
		if arm=="relief":
			var point=w.relief.POINT.dew
			s.p.pos=point
			var h=Harness.new(g)
			h.page="post_trail_dew"
			var right=w.relief.puzzle("dew",f)[3]
			var key="trail511_%d_%d"%[token,right]
			var wrong="trail511_%d_%d"%[token,(right+1)%3]
			w.action(h,wrong)
			check(c.strain.dew==1 and not f.won,"wrong solution cannot repair")
			w.action(h,key)
			check(c.strain.dew==0 and f.won and f.get("side511"),"one genuine recovery")
			var saved=s.duplicate(true)
			h.page="post_trail_dew"
			w.action(h,key)
			check(g.s==saved and not w.relief.active(g,"dew"),"closed valve cannot pay twice")
		check(g.save() and g.vault.restore()==g.s,"durable "+arm)
		msg("SURVEY",{"arm":arm,"start":FileAccess.get_sha256(start),"need":f.need511,"initial_strength":layers,"final_strength":f.strength,
			"energy":26-s.energy,"helper_focus":focus-s.x.get("focus31",100.0),"water":before-s.water,"follow":c.book.back().follow})

func teaching():
	var g=fork(initial)
	drill(g,"xia","aid",["pair_dew","teach_dew"])
	var start=opening(g)
	if start=="": return
	g=fork(start)
	var s=g.s
	s.joined=true
	s.folk.xia.trust.player=1
	s.food=1
	var w=g.currents
	var lab=w.lab
	lab.active="dew"
	check(not lab.field_lesson(g,"dew"),"no basic lesson on mere invitation")
	click(g,"pair")
	var offer=lab.field_lesson(g,"dew")
	if not check(offer and offer.teacher=="xia" and offer.spell=="spike","joint case opens complementary spell"): return
	check(lab.panel(g)[2].any(func(o):return o[1]==offer.action),"visible exact lesson")
	var h=Harness.new(g)
	h.page="research59"
	var initial_state=s.duplicate(true)
	lab.action(h,offer.action+"0")
	check(g.s==initial_state,"stale token refused")
	s.food=0
	lab.action(h,offer.action)
	check(not "spike" in s.skills and not offer.row.has("lesson512"),"ration required")
	s.food=1
	g.vault.damaged=true
	lab.action(h,offer.action)
	g.vault.damaged=false
	check(g.s==initial_state,"lesson save failure rolls back")
	lab.action(h,offer.action)
	check("spike" in g.s.skills and not g.study.advanced(g,"player","spike") and g.s.food==0,"one actual skill with no invented practice")
	check(not lab.note(g.s,"player","dew").proof,"lesson is not proof")
	for key in ["k","teacher","spell"]:
		var bad=g.s.duplicate(true)
		if key=="k": bad.currents.book.back().k="invalid"
		else: bad.currents.book.back().lesson512[key]="invalid"
		check(not w.valid(bad),"reject corrupt field lesson "+key)
	g=boot(g)
	g.s.food=1
	g.currents.lab.active="dew"
	h=Harness.new(g)
	h.page="research59"
	var after=g.s.duplicate(true)
	g.currents.lab.action(h,offer.action)
	check(g.s==after and not g.currents.lab.field_lesson(g,"dew"),"shared episode cannot be redeemed twice")
	msg("LESSON",{"teacher":"xia","before":initial_state.skills,"after":g.s.skills,"receipt":g.s.currents.book.back().get("lesson512",{}),"proof":g.s.currents.lab.player.dew.proof})
