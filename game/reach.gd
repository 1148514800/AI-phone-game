extends RefCounted
# Original valley coordinates stay valid. The eastern road is part of the same nav grid.
const SITES={
	"post":[Vector2(56,119),"东行路牌"],"caravan":[Vector2(71,116),"山口货车"],
	"pier":[Vector2(88,118),"灯河车站"],"hall":[Vector2(99,111),"灯河公会"],
	"smith":[Vector2(112,118),"铁匠岚铎"],"tutor":[Vector2(121,109),"术师铃禾"],
	"inn":[Vector2(102,123),"灯岸客栈"],"gate":[Vector2(100,101),"镇北门"],
	"campfire":[Vector2(99,90),"铃林营火"],"reed":[Vector2(87,81),"荧穗滩"],
	"hive":[Vector2(121,82),"蜜蜡巢"],"mill":[Vector2(110,71),"风轮泵"],
	"pond":[Vector2(91,59),"月潭藏书"],"glade":[Vector2(128,60),"隐树洞"],
	"steps":[Vector2(108,50),"地宫井梯"],"mouth":[Vector2(108,42),"井底升降台"],
	"west":[Vector2(91,31),"风室"],"east":[Vector2(124,32),"炉室"],
	"bell":[Vector2(108,20),"沉钟"],"vault":[Vector2(129,11),"封库宝箱"],"rift":[Vector2(87,12),"回声碑"]}
const HERBS=[Vector2(94,76),Vector2(114,87),Vector2(120,66),Vector2(100,62)]
const ROOMS=["west","east"]
const STOPS=["post","pier","campfire","mouth"]
const GEAR={"trail":"寻迹铃","arc":"月弧剑","shell":"晴岩甲","blade":"鸣铁护手","guard":"蜡纹轻甲","lens":"星砂棱镜"}
const ZONES={"home":"折枝驿","town":"灯河镇","wood":"鸣铃林","deep":"沉钟地宫"}
const GUARDS=[[100,80,"moth"],[118,75,"warden"],[106,65,"warden"],[120,58,"moth"],[96,33,"warden"],[117,27,"moth"],[108,15,"bell"]]
var book=preload("res://waybook.gd").new()
var check_at=0.0
var distant={}
var active_herbs=[]
var crop_key=[]

func setup(g):
	var s=g.s
	if not s.has("reach"):
		var number=1+posmod(str(s.world).hash(),999999)
		s.reach={"seed":number,"regions":{"home":1},"region":"home","news":[],"seen":{},"flow":"","rung":false,
			"task":"","mark":"","credit":3,"herbs":0,"gear":[],"worn":"","tuned":[],"book":false,
			"supply_season":-1,"crop":{},"alarm":0,"matures":0.0,"outfitted":false,"meal":0.0}
	# A save from another journey can be loaded in the same process.
	crop_key.clear()
	active_herbs=[]
	distant.clear()
	check_at=0.0

static func valid(s):
	if not s.has("reach"): return s.get("navigation")!="east"
	var r=s.reach
	if not r is Dictionary: return false
	if not r.get("supply_season",-1) is int: return false
	for k in ["seed","credit","herbs","alarm"]:
		if not r.get(k) is int or r[k]<0: return false
	for k in ["matures","meal"]:
		if typeof(r.get(k)) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(r[k]): return false
	for k in ["regions","seen","crop"]:
		if not r.get(k) is Dictionary: return false
	for k in ["gear","tuned","news"]:
		if not r.get(k) is Array: return false
	for k in ["rung","book","outfitted"]:
		if not r.get(k) is bool: return false
	if r.get("flow") not in ["","wood","town"] or r.get("task") not in ["","pump","bell"]: return false
	if r.get("region") not in ZONES or r.alarm>2 or r.tuned.size()>2: return false
	for id in r.regions:
		if id not in ZONES or not r.regions[id] is int: return false
	for n in r.crop:
		if not n is int or n<0 or n>=HERBS.size(): return false
	for t in r.crop.values():
		if not t is float or not is_finite(t): return false
	for line in r.news:
		if not line is String: return false
	for id in r.gear:
		if id not in GEAR: return false
	var tones=["west","east"] if (r.seed/2)%2==0 else ["east","west"]
	if r.tuned!=tones.slice(0,r.tuned.size()): return false
	if r.book and not r.rung: return false
	if r.outfitted and not s.monsters.any(func(m):return m.id=="deep_bell"): return false
	if r.get("worn")!="" and r.get("worn") not in r.gear: return false
	return r.get("mark")=="" or r.get("mark") in SITES

func zone(pos):
	if pos.x<80: return "home"
	if pos.y>=100: return "town"
	if pos.y>=48: return "wood"
	return "deep"

func news(g,txt):
	var lines=g.s.reach.news
	lines.append(str(int(g.s.clock/60))+"分  "+txt.left(29))
	if lines.size()>12: lines.pop_front()

func label(g,id):
	var r=g.s.reach
	if id=="glade" and not id in r.seen and g.s.p.pos.distance_to(SITES[id][0])>3: return ""
	if id=="mill" and r.flow!="": return "风轮泵 · 已修"
	if id=="bell" and r.rung: return "沉钟 · 已鸣"
	if id in r.tuned: return SITES[id][1]+" · 已调"
	if id=="glade" and "far_glade" in g.s.done: return "隐树洞 · 已探"
	if id in ["reed","hive","vault","caravan"] and "far_"+id in g.s.done: return ""
	return SITES[id][1]

func gather_spots(g):
	var r=g.s.reach
	var key=[r.seed,r.flow,r.crop.keys()]
	if key!=crop_key:
		crop_key=key
		active_herbs=[]
		for i in HERBS.size():
			if r.flow!="wood" and posmod(i-r.seed,4)>=2: continue
			if not r.crop.has(i): active_herbs.append(HERBS[i])
	return active_herbs

func order(r):
	return ["west","east"] if (r.seed/2)%2==0 else ["east","west"]

func need(r):
	return "reed" if r.seed%2==0 else "hive"

# A changing demand at the hall. Resolve against real stock at the time of sale.
func demand(g):
	var s=g.s
	var r=s.reach
	if r.flow=="" or r.get("supply_season",-1)>=s.market.season: return ""
	if s.market.medicine<2 and ((r.seed+s.market.season)%2==1 or s.camp_stock>=3): return "medicine"
	if s.camp_stock<3: return "supply"
	return ""

func ready(g):
	var r=g.s.reach
	return "far_"+need(r) in g.s.done or "gale" in g.s.skills or "far_caravan" in g.s.done

func next_site(g):
	var r=g.s.reach
	if r.mark!="": return r.mark
	if r.task=="pump":
		if r.flow!="": return "hall"
		return "mill" if ready(g) else need(r)
	if r.task=="bell":
		if r.rung: return "hall"
		if r.tuned.size()==2 or fallen(g): return "bell"
		if "far_rift" not in g.s.done: return "rift"
		return order(r)[r.tuned.size()]
	match zone(g.s.p.pos):
		"home": return "pier" if g.s.p.pos.x>58 else "post"
		"town": return "gate" if r.flow!="" and not r.rung else "hall"
		"wood":
			if r.flow=="": return "mill" if ready(g) else need(r)
			return "mouth" if not r.rung else "glade" if not "far_glade" in g.s.done and "pond" in r.seen else "campfire"
		_:
			if r.rung: return "vault" if not "far_vault" in g.s.done else "mouth"
			if r.tuned.size()==2 or fallen(g): return "bell"
			if not "far_rift" in g.s.done: return "rift"
			return order(r)[r.tuned.size()]

func goal(g):
	var id=next_site(g)
	var title=SITES[id][1]
	var r=g.s.reach
	if id=="hall" and r.task!="": title="公会交付"
	if id=="mill" and r.flow=="": title="重启风轮泵"
	if id=="bell" and not r.rung: title="敲响沉钟"
	return [title,SITES[id][0]]

func hint(g):
	var r=g.s.reach
	if r.alarm==2 and r.flow=="": return "夜潮已至，修复风轮泵可驱散虫群"
	if g.s.p.pos.x<80: return "向东走或在路牌搭车 · 行旅图可选目的地"
	if r.task=="pump" and r.flow=="": return "找"+SITES[need(r)][1]+"，也能用风刃或车上的备件"
	if r.task=="bell" and not r.rung: return "回声碑记着调律顺序，也可与守钟兽交手"
	if r.region=="town": return "找公会接活，或直接向北穿过鸣铃林"
	if r.region=="wood": return "留意闪光的星草，客栈和铁匠都收"
	return "调好双室可平息守钟兽，封库在东北"

func nearby(g,list):
	if g.s.p.pos.x<53: return
	for id in SITES:
		var pos=SITES[id][0]
		if g.in_reach(pos,2.4):
			var title=label(g,id)
			if title!="": list.append(["far_"+id,title,pos])
	for pos in gather_spots(g):
		if g.in_reach(pos,2.1): list.append(["herb_"+str(HERBS.find(pos)),"采星草",pos])

func set_east(g,id=""):
	g.s.market.track=""
	g.s.reach.mark=id
	g.s.navigation="east"

func add_gear(r,id):
	if id not in r.gear: r.gear.append(id)
	r.worn=id

func learn(g,skill):
	if skill not in g.s.skills:
		g.study.learn(g,"player",skill)
		return "学会"+g.study.NAMES[skill]
	if not g.society.draw(g,2,true): return "已学会"+g.study.NAMES[skill]
	g.s.reach.credit+=2
	return "已有法术，换得 2 灯铢"

func interact(g,key):
	var s=g.s
	var r=s.reach
	if key.begins_with("herb_"):
		var i=int(key.trim_prefix("herb_"))
		if i<0 or i>=4 or HERBS[i] not in gather_spots(g): return
		var before=s.duplicate(true)
		r.crop[i]=s.clock+(78.0 if r.flow=="wood" else 155.0)
		var n=2 if g.study.equipped(g,"player","trail") else 1
		r.herbs+=n
		g.commit(before,"","星草 +%d · 可交给客栈或铁匠"%n)
		return
	var id=key.trim_prefix("far_")
	if not id in SITES: return
	var instant=id in ["caravan","reed","hive","glade","vault","pond","rift"]
	if not instant or key in s.done:
		if id=="glade" and r.mark==id: r.mark=""
		g.panel.emit("way_"+id)
		return
	var before=s.duplicate(true)
	var msg=""
	match id:
		"caravan": msg="拾到风轮备件 · 可直接修泵"
		"reed","hive":
			r.herbs+=1
			msg=("收集荧穗" if id=="reed" else "取得蜜蜡")+" · 星草 +1"
		"glade":
			g.study.equip(g,"player","lens")
			msg="发现星砂棱镜 · 施法省 5 精力"
		"vault":
			if not r.rung: return g.tell("听见沉钟的回声才能开库","")
			if not g.society.draw(g,4,true): return
			r.credit+=4
			r.book=true
			msg="习得余烬咒 · 火球命中会返还精力"
		"pond": msg="月潭手抄本 · "+learn(g,"gale")
		"rift": msg="回声碑残卷 · "+learn(g,"bolt")
	if r.mark==id: r.mark=""
	r.seen[id]=true
	if g.commit(before,key,msg,g.together()): g.panel.emit("way_"+id)

func fallen(g):
	var m=g.by_id("deep_bell")
	return m!=null and m.hp<=0

func spawn(g):
	var r=g.s.reach
	if r.outfitted: return
	for i in GUARDS.size():
		var spec=GUARDS[i]
		var breed=spec[2]
		var m=g.make_enemy("deep_bell" if breed=="bell" else "wild_"+str(i),Vector2(spec[0],spec[1]),breed=="moth",{"bell":488,"warden":94,"moth":61}[breed],breed=="bell")
		m.breed=breed
		g.s.monsters.append(m)
	r.outfitted=true
	g.save_next=true

func pulse(g):
	var s=g.s
	if s.clock<check_at: return
	check_at=s.clock+0.24
	var r=s.reach
	if not r.outfitted:
		if s.p.pos.x>=76: spawn(g)
		else:
			for a in g.guild.bodies:
				if a.pos.x>=76:
					spawn(g)
					break
	var key=r.region if s.p.pos.x>=132 else zone(s.p.pos)
	if key!=r.region:
		if r.region=="home" and key=="town" and r.mark=="post": r.mark=""
		r.region=key
		r.regions[key]=r.regions.get(key,0)+1
		if key=="home" and s.navigation=="east" and r.task=="" and r.mark=="": s.navigation="auto"
		if key!="home" and s.navigation=="auto" and s.market.team=="" and s.market.track=="" and s.market.commission=="": set_east(g)
		if key!="home" and r.alarm==0 and r.flow=="":
			r.matures=s.clock+42.0+(r.seed%25)
			r.alarm=1
			news(g,("风轮缺了引光的荧穗" if r.seed%2==0 else "风轮的蜡封被咬破了"))
		if s.clock>0.3 and g.enemy(s.p.pos,6)==null: g.notice.emit("抵达 · "+ZONES[key],"collect")
		g.save_next=true
	if s.p.pos.x>=52:
		for id in SITES:
			if id not in r.seen and g.in_reach(SITES[id][0],3.1):
				r.seen[id]=true
				g.save_next=true
	# The mill can fail while the player is in the snow garden. Its state is
	# independent of first contact with a station or a player visit.
	if r.flow=="" and r.alarm==0 and s.clock>=68.0:
		r.alarm=1
		r.matures=s.clock+42.0+(r.seed%25)
		news(g,"鸣铃林的风轮停转了，夜潮正在靠近")
		g.save_next=true
	if r.flow=="" and r.alarm==1 and s.clock>=r.matures:
		r.alarm=2
		var pt=Vector2(91,85) if r.seed%2==0 else Vector2(114,80)
		# Renew the same night encounter after temporary protection expires.
		s.monsters=s.monsters.filter(func(old):return old.id!="tide")
		var m=g.make_enemy("tide",pt,true,76)
		m.breed="moth"
		s.monsters.append(m)
		news(g,"夜潮漫过铃林，额外的荧刺蛾扑向林道")
		if key in ["town","wood"]: g.notice.emit("夜潮 · 林中出现荧刺蛾，修泵能驱散它","alert")
		g.save_next=true
	for k in r.crop.keys():
		if r.crop[k]<=s.clock: r.crop.erase(k)

func fight(g,m,dt):
	if m.hp<=0: return
	if m.id=="deep_bell" and g.s.reach.tuned.size()==2: return
	# Sleeping creatures cost one proximity scan per quarter second.
	if m.pos.distance_squared_to(g.s.p.pos)>400 and not m.get("burn",0) and not m.rush and not m.warn:
		if distant.get(m.id,0)>g.s.clock: return
		var awake=false
		for a in g.guild.bodies:
			if a.hp>0 and m.pos.distance_squared_to(a.pos)<144: awake=true
		if not awake:
			distant[m.id]=g.s.clock+0.25
			return
	g.combat.hostile(g,m,dt)
