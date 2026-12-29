extends RefCounted
# A proposal names one action, never a reward. The traveller still has to reach
# its site and qualify there. No samples, currency or spells are reserved.
const BOOKS={"book_frost":"frost","book_basalt":"basalt","book_reed":"reed","book_spark":"spark","book_ember":"ember"}
const ACTIONS={
	"book_frost":"spike","book_basalt":"quake","book_reed":"gale","book_spark":"bolt","book_ember":"fire",
	"study_fire":"fire","study_spike":"spike","study_bolt":"bolt","study_gale":"gale","study_quake":"quake",
	"research_fire":"fire","research_spike":"spike","research_bolt":"bolt","research_gale":"gale","research_quake":"quake",
	"equip_blade":"blade","equip_guard":"guard","equip_trail":"trail","equip_arc":"arc","equip_shell":"shell","equip_lens":"lens",
	"wear_blade":"blade","wear_guard":"guard","wear_trail":"trail","wear_arc":"arc","wear_shell":"shell","wear_lens":"lens"}
const SHOP=["blade","guard","trail"]
const INTERESTS=preload("res://registry.gd").INTERESTS
const PRIORITIES=preload("res://registry.gd").GEAR
const PURPOSE=preload("res://registry.gd").PURPOSE

func register(g):
	var b=g.guild
	var t=g.study
	for key in ACTIONS:
		var item=ACTIONS[key]
		if key in BOOKS:
			b.LABEL[key]=t.SITES[BOOKS[key]][1]
			b.ROUTES[key]="去读"+b.LABEL[key]+"，学"+t.NAMES[item]+"与进阶术式"
		elif key.begins_with("study_"):
			b.LABEL[key]="拜师学"+t.NAMES[item]
			b.ROUTES[key]="到灯河镇付 3 灯铢，向铃禾学"+t.NAMES[item]
		elif key.begins_with("research_"):
			b.LABEL[key]="研究"+t.NAMES[item]
			b.ROUTES[key]="去读"+t.SITES[t.site_for(item)][1]+"，研究"+t.FORMS[item]
		elif key.begins_with("wear_"):
			b.LABEL[key]="换戴·"+t.GEAR[item]
			b.ROUTES[key]="在驿站换上自己的"+t.GEAR[item]
		else:
			b.LABEL[key]="换装·"+t.GEAR[item]
			b.ROUTES[key]=("到铁铺付 4 灯铢购买" if item in SHOP else "去"+("隐树洞" if item=="lens" else t.SITES[t.site_for(item)][1])+"寻找")+t.GEAR[item]

static func valid(id,f,has_reach):
	var tasks=f.jobs.filter(func(k):return k in ACTIONS)
	if f.mission not in ACTIONS: return tasks.is_empty()
	if not has_reach or not f.get("study") is Dictionary: return false
	if f.mission.begins_with("equip_") and not ACTIONS[f.mission] in PRIORITIES[id]: return false
	if f.mission.begins_with("wear_"):
		return "report" not in f.jobs and (tasks.is_empty() or (tasks==[f.mission] and f.jobs.slice(-2)==[f.mission,"sleep"]))
	if tasks.is_empty(): return "report" not in f.jobs or f.mission in f.known
	return tasks==[f.mission] and f.jobs.slice(-3)==[f.mission,"report","sleep"]

func away(f):
	return f.mission in ACTIONS and not f.lost and "report" in f.jobs

func site(g,key):
	if key.begins_with("study_"): return g.reach.SITES.tutor[0]
	if key.begins_with("wear_"): return g.DESK
	var item=ACTIONS[key]
	if item in SHOP: return g.reach.SITES.smith[0]
	if item=="lens": return g.reach.SITES.glade[0]
	return g.study.SITES[g.study.site_for(item)][0]

func facts(g,id):
	var t=g.study
	var p=t.profile(g,id)
	var spells=[]
	var notes=[]
	var spare=[]
	for skill in p.skills:
		var form="·"+t.FORMS[skill] if t.advanced(g,id,skill) else ""
		spells.append("%s%s %d/%d"%[t.NAMES[skill],form,p.xp.get(skill,0),t.NEED])
	for skill in p.notes: notes.append(t.NAMES[skill]+"·"+t.FORMS[skill])
	for item in p.gear:
		if not t.equipped(g,id,item): spare.append(t.GEAR[item])
	return {"灯铢":p.credit,"法术":"、".join(spells) if spells else "无","笔记":"、".join(notes) if notes else "无",
		"武器":t.GEAR.get(p.slots.weapon,"无"),"护甲":t.GEAR.get(p.slots.armor,"无"),"饰品":t.GEAR.get(p.slots.charm,"无"),
		"备用装备":"、".join(spare) if spare else "无"}

func available(g,id,key):
	var t=g.study
	var d=t.profile(g,id)
	var item=ACTIONS[key]
	if key in BOOKS: return item not in d.skills
	if key.begins_with("study_"): return item not in d.skills and d.credit>=3
	if key.begins_with("research_"): return item in d.skills and item not in d.notes
	if key.begins_with("wear_"): return item in d.gear and not t.equipped(g,id,item)
	if item not in PRIORITIES[id] or item in d.gear: return false
	if item=="shell":
		var sentinel=g.by_id("spectrum")
		return sentinel!=null and sentinel.hp<=0
	return d.credit>=4 if item in SHOP else true

# Pick alternatives from different activities. Their ordering is stable while
# the proposal is pending, but changes with practice, field history and stock.
func candidates(g,id):
	var s=g.s
	var t=g.study
	var d=t.profile(g,id)
	var f=s.folk[id]
	var trouble=f.mem.slice(-9).any(func(e):return e.key in ["lost","heal","aid","recover"])
	var fought=f.mem.slice(-12).any(func(e):return e.key in ["battle","boss"])
	var best={}
	for key in ACTIONS:
		if not available(g,id,key): continue
		var kind=key.get_slice("_",0)
		var item=ACTIONS[key]
		var score=0
		var why=PURPOSE[id]
		if kind=="wear":
			# Switching must solve a current problem. Keep the other item
			# available for a later itinerary without charging a second time.
			score=16
			if item=="trail" and not fought and not trouble:
				score=51
				why="这阵子路上太平，赶路要紧"
			if item=="lens" and fought and d.skills.size()>=2:
				score=68
				why="施法频繁，先省些精力"
			if item in ["guard","blade"] and trouble: score=57
			if score<40: continue
		elif kind=="equip":
			score=66-PRIORITIES[id].find(item)*6
			if d.slots[t.SLOT[item]]!="": score-=24
			if item in ["shell","guard"] and trouble:
				why="上趟受了伤，得加固防具"
				score+=44
			if item in ["arc","blade"] and fought: score+=14
			if item=="trail" and f.trips>=3: score+=14
			if item=="lens" and d.skills.size()>1: score+=22
			if item not in SHOP and f.xp<3: score-=42
			if item=="lens" and "east_cache" in f.known: score+=21
			if item=="shell" and "east_vault" in f.known: score+=21
		else:
			score=55-INTERESTS[id].find(item)*6
			if kind=="research":
				var used=d.xp.get(item,0)
				score+=used*13
				if used>0: why="已练过%d次，想补上进阶术式"%used
			elif kind=="study":
				score+=12 if trouble or f.rations==0 else -7
				if trouble: why="上趟遇了险，先向铃禾请教"
				if fought and d.skills.size()==1:
					score+=24
					why="只靠"+t.NAMES[d.skills[0]]+"遇到克制就难办了"
			elif kind=="book":
				if BOOKS[key]==t.current_site(g):
					score+=20
					why="趁星辉还在多练一次"
				if item=="bolt" and "east_echo" in f.known: score+=22
				if item=="fire" and "east_pump" in f.known: score+=22
				if item in ["bolt","quake"] and f.xp<2: score-=16
				if d.credit<3 or f.rations>=2: score+=12
		if not best.has(kind) or best[kind].score<score:
			best[kind]={"key":key,"why":why,"score":score}
	var rows=best.values()
	rows.sort_custom(func(a,b):return a.score>b.score)
	return rows

func offer(g,id,out):
	if g.guild.actor(g.s,id).hp<45: return
	var rows=candidates(g,id)
	# Reserve an invitation candidate even if shopping or tuition ranks higher.
	var books=rows.filter(func(row):return row.key in BOOKS)
	if books:
		rows.erase(books[0])
		rows.push_front(books[0])
	for row in rows.slice(0,3):
		out[row.key]=g.guild.ROUTES[row.key]+"。"+row.why

func local_choice(g,id,options,prior):
	var f=g.s.folk[id]
	if prior in ["seed","bridge","remedy"] and prior not in f.known: return prior
	if id=="tao" and prior=="supplies" and f.rations<4: return prior
	if f.retry_route or f.trips==0: return prior
	# Weigh a fresh lead, a low purse and local needs against the benefit
	# of a lesson or an upgrade. A recent study trip favours field practice.
	var priority=40
	if prior in g.guild.roam.MISSIONS:
		if prior not in f.known: priority+=17
		if f.study.credit<4: priority+=22
	elif prior=="forage" and g.s.market.herbs<2: priority+=22
	if f.rounds.get("study_trip",-1)==f.trips: priority+=30
	var rows=candidates(g,id)
	for row in rows:
		if not options.has(row.key): continue
		return row.key if row.score>=priority else prior
	return prior

func plan(f):
	if f.mission.begins_with("wear_"):
		f.jobs.append_array([f.mission,"sleep"])
		return
	if f.rations<2: f.jobs.append_array(["supplies","cook"])
	f.jobs.append_array([f.mission,"report","sleep"])

func complete(g,id,key):
	var b=g.guild
	var s=g.s
	var t=g.study
	var f=s.folk[id]
	var d=t.profile(g,id)
	if key!=f.mission or not f.jobs or f.jobs[0]!=key or f.work<1.35: return
	var a=b.actor(s,id)
	if a.hp<=0 or a.pos.distance_to(site(g,key))>0.82 or not g.clear(a.pos,site(g,key)): return
	if not available(g,id,key): return b.fail(g,id,"进度或物资变了，先回驿重新打算")
	var item=ACTIONS[key]
	var shared=key in BOOKS and s.market.team==id and g.party.together(g,4.5) and g.in_reach(site(g,key),4.5)
	var peer="player" if shared else ""
	var trade={}
	var words=""
	if key.begins_with("study_"):
		if not t.learn(g,id,item): return
		f.focus_skill=item
		d.credit-=3
		g.supply.sale(g,id,"tutor",item,3)
		peer="tutor"
		words="付 3 灯铢向铃禾学会了"+t.NAMES[item]
		trade={"对方":"铃禾","交出":"3 灯铢","换回":t.NAMES[item]}
	elif key.begins_with("wear_"):
		if not t.equip(g,id,item): return
		words="从行囊里取出并换上"+t.GEAR[item]
	elif key.begins_with("equip_"):
		if not t.equip(g,id,item): return
		if item in SHOP:
			d.credit-=4
			g.supply.sale(g,id,"smith",item,4)
			peer="smith"
			trade={"对方":"岚铎","交出":"4 灯铢","换回":t.GEAR[item]}
			words="付 4 灯铢向岚铎买下并换上"+t.GEAR[item]
		else:
			words="在"+("隐树洞" if item=="lens" else t.SITES[t.site_for(item)][1])+"找到并换上"+t.GEAR[item]
	else:
		var source=t.site_for(item)
		var fresh=t.learn(g,id,item)
		f.focus_skill=item
		t.study_hint(g,id,item)
		if t.current_site(g)==source: t.practice(g,id,item)
		words=("和旅人一起" if shared else "")+"读了"+t.SITES[source][1]+("，学会"+t.NAMES[item] if fresh else "")+"，读懂"+t.FORMS[item]
		if shared: t.witness(g,id,source)
	if key not in f.known: f.known.append(key)
	f.rounds[key]=s.market.season
	if not key.begins_with("wear_"):
		f.xp+=1
		if f.rations>0: f.rations-=1
	b.remember(g,id,key,words,peer,int(peer!=""))
	if trade: f.mem.back().swap=trade
	b.announce(g,id,words)
	g.reach.news(g,b.tag(id)+words)
	b.advance(g,f)

func cast(g,id,m):
	var s=g.s
	var a=g.guild.actor(s,id)
	if m==null or a.cd>0 or a.cast>0 or a.get("spell_ready31",0)>s.clock: return false
	var t=g.study
	var d=t.profile(g,id)
	var f=s.folk[id]
	var best=-1
	var pick=""
	var dist=a.pos.distance_to(m.pos)
	var energy=a.get("focus31",100.0)
	if "tide" in d.skills and g.sea.ally_tide(g,id,m): return true
	for skill in d.skills:
		if skill=="tide": continue
		if dist>g.combat.REACH[skill] or energy<g.combat.cost(g,skill,id): continue
		if skill==m.get("resist",""): continue
		var score=12-INTERESTS[id].find(skill)
		if skill==f.get("focus_skill",""): score+=40
		if skill!=t.START[id]: score+=8
		if t.advanced(g,id,skill): score+=4
		var style=g.currents.road.style(s,id)
		if style=="weave" and skill in ["fire","gale","bolt"]: score+=6
		if style=="aid" and skill=="spike" and m.warn>0: score+=22
		if style=="guard" and dist<3 and skill=="quake": score+=15
		if skill=="gale" and m.get("breed","")=="moth" and m.warn>0: score+=28
		if skill=="bolt" and m.wet>0: score+=25
		if skill=="gale" and (m.frozen>0 or m.get("burn",0)>0): score+=25
		if skill=="spike" and m.warn>0: score+=18
		if skill=="fire" and m.thorn: score+=12
		if skill=="quake" and dist<=2.4: score+=12
		var lab=g.currents.lab
		var prior=lab.hits.get(id,[])
		for k in lab.KEYS:
			if not lab.ready(g,id,k): continue
			var pair=lab.PAIR[k]
			if prior and s.clock-prior[1]<=5 and prior[0]==pair[0] and skill==pair[1]: score+=88
			elif skill==pair[0] and k in s.currents.lab.get(id,{}): score+=12
		if score>best:
			best=score
			pick=skill
	if pick=="" or not g.combat.npc_cast(g,id,pick,m): return false
	a.cd=0.82
	if pick==f.get("focus_skill",""): f.focus_skill=""
	var key="cast_"+pick
	if f.rounds.get(key,-1)!=s.market.season:
		f.rounds[key]=s.market.season
		var foe=g.combat.boss.title(m) if m.get("elite",false) else g.guild.enemy_name(m)
		g.guild.remember(g,id,key,"对"+foe+"施展了"+t.NAMES[pick])
	g.world_dirty=true
	return true
