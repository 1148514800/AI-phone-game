extends RefCounted
# One short-lived field expedition beside the existing guild, freight and island stories.
# Only the engine may advance a stop. All references to sites come from this catalog.
const R=preload("res://registry.gd")
const UI=preload("res://current_ui58.gd")
const TYPES=["dew","echo","wake"]
const TITLE={"dew":"白霜药圃","echo":"倒响风脉","wake":"雾中归灯"}
const SITES={
	"dew":[["回水铜管",Vector2(60,87)],["北门水槽",Vector2(36,110)],["西桥药圃",Vector2(20,95)],["逆泉眼",Vector2(33,90)]],
	"echo":[["荧穗滩",Vector2(87,81)],["风轮泵",Vector2(110,71)],["蜜蜡巢",Vector2(121,82)],["隐树洞",Vector2(128,60)]],
	"wake":[["白帆渡",Vector2(150,118)],["祭织屋",Vector2(156,114)],["南灯龛",Vector2(166,104)],["北灯龛",Vector2(166,94)]]}
const SPELL={"dew":"fire","echo":"gale","wake":"bolt"}
const ALT={"dew":"spike","echo":"quake","wake":"tide"}
const EQUIP={"dew":"guard","echo":"blade","wake":"lens"}
const SIGNS={"dew":["顺着暖流，打开东闸","水槽结冰，打开西闸"],"echo":["回声短促，敲两拍","回声绵长，敲三拍"],"wake":["雾里两声短哨，挂低灯","风里一声长哨，挂高灯"]}
const HAND={"dew":["开东闸","开西闸"],"echo":["敲两拍","敲三拍"],"wake":["挂低灯","挂高灯"]}
const SKILL={"dew":"润霜","echo":"返风","wake":"引灯"}
const EFFECT={"dew":"蜡纹轻甲 · 冰锥冻湿敌时回水","echo":"鸣铁护手 · 风刃挡刺时备好剑连击","wake":"星砂棱镜 · 连雷导电时点亮护盾"}
const OPTION={"solo_ward":"独自施术","solo_trace":"独自查证","ask_traveler":"邀旅人合勘","assist_field":"结伴分工","share_field":"分粮合勘","take_reading":"依痕迹应变","hold_ward":"施术应变","decline":"放下本次调查"}
const PURPOSE={"dew":"疏通冻住的药圃水道","echo":"止住矿车震出的逆风","wake":"给失航的渡船引路"}
const FAV={"dew":["tao","mi","xia"],"echo":["wu","shi"],"wake":["mi","xia","wu"]}
const PHASE=["open","scout","reply","offer","walk","review"]
var road=preload("res://waystones.gd").new()
var lab=preload("res://field59.gd").new()
const relief=preload("res://relief511.gd")
var pulse=0.0
var wait=0.0
var opened=-1
var test_trace:Callable

func setup(g):
	var s=g.s
	s.merge({"currents":{"n":0,"next":maxf(s.clock+16,205.0),"open":{},"after":{},"book":[],"lore":{},"seen":{"dew":s.market.season,"echo":s.econ.sent.ore,"wake":s.sea.turns},"missed":[]}})
	pulse=s.clock
	lab.setup(s)
	road.setup(s.currents)
	wait=0.0
	s.currents.merge({"cooling":0.0})
	opened=-1

static func number(v):
	return (v is float or v is int) and is_finite(v) and v>=0

static func valid(s):
	var c=s.get("currents")
	if c is Dictionary and not preload("res://waystones.gd").valid(c,s.get("clock",INF)): return false
	if not c is Dictionary or not c.has_all(["n","next","open","after","book","lore","seen","missed"]): return false
	if not c.n is int or c.n<0 or not number(c.next) or not c.open is Dictionary or not c.after is Dictionary or not c.seen is Dictionary or not c.lore is Dictionary: return false
	if not c.book is Array or c.book.size()>36 or not c.missed is Array or c.missed.size()>3: return false
	if not number(c.get("cooling",0)): return false
	for k in c.missed:
		if k not in TYPES or c.missed.count(k)>1: return false
	if c.seen.size()!=3: return false
	for k in TYPES:
		if not c.seen.get(k) is int or c.seen[k]<0: return false
	for k in c.after:
		var field=c.after[k]
		if k not in TYPES or not field is Dictionary or not number(field.get("until")) or not number(field.get("pulse")) or field.get("v") not in [0,1] or not field.get("won") is bool: return false
	for k in c.lore:
		if k not in TYPES or not c.lore[k] is String or c.lore[k] not in ["player"]+R.IDS: return false
	if not preload("res://field59.gd").valid(c): return false
	var prev=0
	for row in c.book:
		if not row is Dictionary or not row.get("n") is int or row.n<=prev or row.n>c.n or row.get("k") not in TYPES or not row.get("text") is String or row.text.length()>140 or not number(row.get("t")) or not row.get("cause") is String or row.cause.length()>64: return false
		if row.get("v",0) not in [0,1]: return false
		prev=row.n
	if not relief.valid(c): return false
	var e=c.open
	if e.is_empty(): return s.get("navigation","")!="current"
	if not s.get("folk") is Dictionary or prev>=c.n or not e.has_all(["k","v","cause","born","end","stage","due","crew","lead","steps","phase","scan","signed","miss","try","way","source","share","said","read","tactic","clue"]): return false
	if e.k not in TYPES or not e.v is int or e.v not in [0,1] or not e.clue is int or e.clue not in [0,1] or e.phase not in PHASE or not e.cause is String or e.cause.length()>64: return false
	if not number(e.end) or not number(e.born) or e.end<=e.born or e.end>e.born+301 or not number(e.due) or not e.stage is int or e.stage<0 or not e.try is int or e.try<0 or e.try>4: return false
	if not e.scan is bool or not e.read is bool or not e.signed is bool or not e.share is bool or e.tactic not in ["spell","trace","pair","experiment"] or not e.source is String or not e.said is String or e.said.length()>80 or not e.way is String: return false
	if not e.crew is Array or e.crew.size()>2 or not e.steps is Dictionary or not e.miss is Array or e.miss.size()>10: return false
	if (e.phase=="open")!=e.crew.is_empty() or e.lead!=("" if not e.crew else e.crew[0]): return false
	if e.phase=="reply" and e.crew.size()!=2 or e.phase in ["offer","scout"] and e.crew.size()!=1: return false
	if e.signed and (e.phase!="walk" or e.crew.size()!=1 or e.tactic!="pair") or e.read and e.phase not in ["walk","review"]: return false
	if e.tactic=="experiment" and (e.phase not in ["walk","review"] or e.signed or e.crew.size()!=1): return false
	if e.phase=="walk" and ((e.crew.size()==2 or e.signed)!=(e.tactic=="pair")): return false
	if e.phase=="review" and (not e.read or e.crew.size()!=1): return false
	if not number(e.get("ember",0)) or not number(e.get("shot_at",0)) or not number(e.get("pulse",0)): return false
	if e.has("shot_at") and (not e.get("aim") is Vector2 or not e.aim.is_finite()): return false
	if e.steps.size()!=e.crew.size() or e.share and e.crew.size()!=2: return false
	for id in e.miss:
		if id not in R.IDS+["player"] or e.miss.count(id)>1: return false
	if e.has("rethink"):
		if not e.rethink is String or not e.miss.any(func(id):return e.rethink==("旅人" if id=="player" else R.CAST[id])): return false
	for id in e.crew:
		if id not in R.IDS or e.crew.count(id)!=1 or not s.folk.has(id) or not e.steps.get(id) is Dictionary: return false
		var a=e.steps[id]
		if not a.get("leg") is int or a.leg not in [0,1,2,3,4] or not number(a.get("work")) or not number(a.get("stall")): return false
		if id in e.miss or e.read!=(a.leg==3) or a.leg==4: return false
		if s.folk[id].jobs or s.market.team==id or (id=="xia" and s.joined): return false
	return true

func held(g,id):
	return id in g.s.get("currents",{}).get("open",{}).get("crew",[])

func site(e,finish):
	return SITES[e.k][e.v+(2 if finish else 0)]

func target(g):
	var e=g.s.currents.open
	if not e: return g.story_target()
	var point=site(e,e.scan)
	return [("处置 · " if e.scan else "查访 · ")+point[0],point[1]]

func tell(g,text):
	if not preload("res://first_path.gd").focus(g):
		g.wild.speak(g,text)

func checkpoint(g,e):
	e.stage+=1
	g.save_next=true
	if test_trace.is_valid(): test_trace.call(g,e)

func spawn(g):
	var s=g.s
	var c=s.currents
	var cause={}
	var weather=g.sea.Folk.weather(s)
	var ore=s.econ.sent.ore
	if s.market.season>c.seen.dew and (s.market.patch<3 or s.market.herbs<2 or s.camp_stock<2):
		cause.dew="火塘只剩%d份粮，山民来取药时看见白霜"%s.camp_stock if s.camp_stock<2 else "药圃余%d株，柜台余%d株 · 灌渠结霜"%[s.market.patch,s.market.herbs]
	if ore-c.seen.echo>=2:
		cause.echo="铁铺新收%d块矿，矿车过林惊起回声"%(ore-c.seen.echo)
	if s.sea.turns>c.seen.wake and weather in [1,2]:
		cause.wake=g.sea.Folk.WEATHER[weather]+"漫过渡口，灯船偏离航道"
	if not cause:
		c.next=s.clock+18.0
		g.world_dirty=true
		return
	# Oldest unresolved pressure first, with another region taking precedence
	# over an immediate repeat. Counts are consumed only when a case is opened.
	for zone in cause.keys():
		if c.stones.get(zone)=="local" and zone not in c.missed:
			for i in range(c.book.size()-1,-1,-1):
				if c.book[i].k==zone:
					if s.clock-c.book[i].t<510: cause.erase(zone)
					break
	if cause.is_empty():
		c.next=s.clock+18.0
		g.world_dirty=true
		return
	var keys=cause.keys()
	var last={}
	for r in c.book: last[r.k]=r.n
	keys.sort_custom(func(a,b):return last.get(a,0)<last.get(b,0))
	var k=str(keys[0])
	if c.book and c.book[-1].k==k and s.clock-c.book[-1].t<310:
		c.next=s.clock+30.0
		g.world_dirty=true
		return
	var stress=relief.opening(s,k,ore-c.seen.echo,weather)
	c.seen[k]=int({"dew":s.market.season,"echo":ore,"wake":s.sea.turns}[k])
	var v=int({"dew":s.garden.mode=="split" or s.market.patch<2,"echo":s.econ.shops.smith.stock.ore>0,"wake":weather==1}[k])
	if k in c.missed:
		for i in range(c.book.size()-1,-1,-1):
			if c.book[i].k==k:
				v=1-int(c.book[i].get("v",v))
				break
	c.n+=1
	c.open={"k":k,"v":v,"load511":stress,"cause":cause[k],"born":s.clock,"end":s.clock+250.0,"stage":0,"due":s.clock+3,
		"crew":[],"lead":"","steps":{},"phase":"open","scan":false,"signed":false,"miss":[],"try":0,"way":"","source":"","said":"","share":false,"read":false,"tactic":"trace",
		"clue":posmod(c.seen[k]+v+s.market.herbs,2)}
	if k in c.missed: c.open.cause="上回未解，异象移位。"+cause[k]
	if c.strain[k]: c.open.cause=(lab.PROBLEM[k]+" · "+c.open.cause).left(64)
	checkpoint(g,c.open)
	tell(g,TITLE[k]+" · "+site(c.open,false)[0]+"有异象，点寻迹")

func eligible(g,id):
	var f=g.s.folk[id]
	if id in R.ISLAND and (f.shore.aim!="" or f.shore.partner!="" or f.shore.offer!=""): return false
	return id in R.IDS and (f.trips>0 or id in R.ISLAND) and not g.tales.held(g,id) and g.tales.at_rest(g,id) and f.mind.mode=="" and f.mind.retry_at<=g.s.clock and g.council.vocation.reviewing!=id

func spell(g,id,k):
	for key in [SPELL[k],ALT[k]]:
		if key in g.study.skills(g,id): return key
	return ""

func rating(g,e,id):
	var f=g.s.folk[id]
	var a=g.guild.actor(g.s,id)
	var points=4*int(id in FAV[e.k])+3*int(spell(g,id,e.k)!="")+2*int(f.rations>=1)
	points+=int(g.s.annals.people[id].role in ["venture","research"])*2
	points+=int(g.study.equipped(g,id,EQUIP[e.k]))*2
	points+=R.VALUES[id].study*.32
	points-=minf(6,f.rounds.get("field58_"+e.k,0)*.65)
	if e.k=="wake" and id in R.ISLAND: points+=3
	if g.s.currents.strain[e.k]:
		var prior=g.s.currents.lab.get(id,{}).get(e.k,{})
		if prior and lab.level(prior): points+=4
		if "tide" in f.bag: points+=2
		if lab.ready(g,id,e.k) and a.get("focus31",100)>=26: points+=2
	if e.lead!="" and e.lead!=id and relief.complements(g,e.k,e.lead,id): points+=3
	var habit=road.style(g.s,id)
	if habit=="aid" and e.lead!="" and e.lead!=id: points+=1
	if habit=="weave" and lab.ready(g,id,e.k): points+=1
	if habit=="guard" and e.k=="echo": points+=1
	if habit=="scout" and e.k in g.s.currents.missed: points+=1
	if e.lead!="" and e.lead!=id:
		points+=mini(4,f.trust.get(e.lead,0)+g.s.folk[e.lead].trust.get(id,0))
	return points-a.pos.distance_to(site(e,false)[1])/40.0

func candidates(g,e):
	var ids=[]
	for id in R.IDS:
		if id in e.miss or not eligible(g,id): continue
		if e.lead!="" and (g.s.folk[id].trust.get(e.lead,0)<0 or g.s.folk[e.lead].trust.get(id,0)<0): continue
		ids.append(id)
	ids.sort_custom(func(a,b):return rating(g,e,a)>rating(g,e,b))
	return ids

func add(g,e,id):
	e.crew.append(id)
	e.steps[id]={"leg":2,"work":0.0,"stall":0.0}
	var f=g.s.folk[id]
	f.revision+=1
	f.agenda+=1

func waiting(e):
	if not e: return ""
	if e.phase=="reply": return e.crew[1]
	if e.phase in ["scout","review"]: return e.lead
	return ""

func priority(g,id):
	var e=g.s.currents.open
	if waiting(e)!=id or id in g.guild.pending: return 0
	return 9 if e.phase=="reply" else 8

func stamp(g):
	var c=g.s.currents
	return [g.s.world,c.n,c.open.get("stage",-1)]

func info(g,id):
	var f=g.s.folk[id]
	var text=g.guild.tag(id)+" · "+str(f.rations)+"粮"
	var k=spell(g,id,g.s.currents.open.k)
	if k!="": text+=" · "+g.study.NAMES[k]
	var e=g.s.currents.open
	if id!=e.lead and e.lead!="" and relief.complements(g,e.k,e.lead,id): text+=" · 互补"
	return text

func context(g,id):
	var s=g.s
	var e=s.currents.open
	if waiting(e)!=id or g.council.blocked(g,id): return {}
	var f=s.folk[id]
	var b=g.guild
	var a=b.actor(s,id)
	var place=site(e,false)[0]
	var actions={}
	var reason={"第二站":site(e,true)[0],"当前状态":"刚核实第一站，考虑是否调整方法" if e.read else "尚未出发。先备粮与核实，再到第二站协作或独立处置","线索（待证）":e.cause,"异象":TITLE[e.k],"第一站":place,"打算":PURPOSE[e.k],"局面":e.phase,"序":s.currents.n,"阶段":e.stage,"自己":info(g,id)}
	var k=e.k
	var study=s.currents.lab.get(id,{}).get(k,{})
	reason["行动习惯"]=road.TRAIN.get(road.style(s,id),"尚未定型")
	reason["当地守印"]=road.NAME[k]+"守护复查" if s.currents.stones.get(k)=="local" else "无"
	reason["上回亲历"]=s.currents.book.filter(func(row):return row.k==k and id in row.get("actors",[])).slice(-1).map(func(row):return [row.text,row.get("follow","未复查").get_slice("｜",0)])
	reason.merge(relief.brief(g,id,k,false))
	reason["研究"]=[lab.NAME[k],lab.idea(g,k),study.get("proof",0),study.get("why",""),"上回余患",s.currents.strain[k]]
	if e.phase=="scout":
		if e.has("rethink"): reason["改案"]=e.rethink+"已婉拒。算上所余口粮与同伴的专长，另寻合作、自己去或放弃。"
		if lab.ready(g,id,k) and a.get("focus31",100)>=26:
			actions.solo_test="先辨纹再用26精力试验"+lab.NAME[k]+"，未必成功"
		reason["旅人"]="在"+g.map.area(s.p.pos)+" · "+("懂"+g.study.NAMES[spell(g,"player",e.k)] if spell(g,"player",e.k)!="" else "未学对应术")+" · 信任%d"%f.trust.get("player",0)
		actions.solo_trace="独自辨纹找解法，省下施法精力"
		if spell(g,id,e.k)!="" and a.get("focus31",100)>=26: actions.solo_ward="自己循迹后用单术修复，耗26精力，不验证组合"
		for who in candidates(g,e).slice(0,5):
			actions["seek_peer_"+who]="邀"+info(g,who)+"共同查证，各备一粮，共享观察。信任%d"%f.trust.get(who,0)
		if "player" not in e.miss and f.trust.get("player",0)>=0 and s.p.hp>0:
			actions.ask_traveler="邀旅人实地合勘，未答应前不能算作同行"
	elif e.phase=="reply":
		reason["邀者原意"]=e.said
		reason["提议"]=info(g,e.lead)+"想和你一起查，领队辨纹，你协助定向，各一粮，同享见闻"
		actions.assist_field="同意，自己备粮"
		if f.rations>=2: actions.share_field="在第一处给领队一粮，两人同享成果"
	else:
		reason["亲历"]=SIGNS[e.k][e.clue]
		if (e.tactic=="experiment" or relief.prior_station(g,k,e.v)!="") and lab.ready(g,id,k) and a.get("focus31",100)>=26:
			actions.solo_test="在第二站用26精力验证"+lab.idea(g,k)
		actions.take_reading="改用刚看到的印记，不冒险耗法力"
		if spell(g,id,e.k)!="" and a.get("focus31",100.0)>=26: actions.hold_ward="靠自己的法术消去异象"
	return {"name":b.tag(id),"goal":s.annals.people[id].purpose,"traits":R.PEOPLE[id][1]+"，"+R.PEOPLE[id][3],"revision":f.agenda,
		"options":actions,"memories":b.recall(g,id,"venture58","player",3),
		"status":{"异象调查":reason,"life":a.hp,"food":f.rations,"place":g.map.area(a.pos),"实际搭档":e.crew.duplicate() if e.phase in ["walk","review"] else [],"提议中":e.crew.duplicate() if e.phase=="reply" else [],"规则":"独行、邀请或放弃由你选择。邀请未必成功，尚未发生的事只说打算。"}}

func consider(g,e):
	var ids=candidates(g,e)
	if not ids: return
	var id=ids[0]
	add(g,e,id)
	e.lead=id
	e.phase="scout"
	e.due=g.s.clock+12.0
	checkpoint(g,e)

func release(g,e,id,why=""):
	var f=g.s.folk[id]
	var a=g.guild.actor(g.s,id)
	e.crew.erase(id)
	e.steps.erase(id)
	g.guild.pending.erase(id)
	if why!="": g.guild.remember(g,id,"lost",why)
	f.agenda+=1
	f.revision+=1
	f.at=g.s.clock+10.0
	if a.hp<=0 or a.hp<26:
		f.lost=true
		f.jobs=["sleep"]
		f.stuck=0.0
		f.work=0.0

func depart(g,e):
	e.phase="walk"
	for id in e.crew:
		var f=g.s.folk[id]
		# The supporter carries a second meal only if the agreement says so.
		var food=1 if not e.share else 0 if id==e.lead else 2
		var phase=2
		if f.rations<food: phase=1 if "water" in f.bag else 0
		e.steps[id]={"leg":phase,"stall":0.0,"work":0.0}
		f.agenda+=1
		g.guild.remember(g,id,"purpose","准备去"+site(e,false)[0]+"查"+TITLE[e.k])
	checkpoint(g,e)

func decline(g,e,id):
	if id not in e.miss: e.miss.append(id)
	if id!="player":
		g.guild.remember(g,id,"decline","不接这次"+TITLE[e.k])
		release(g,e,id)
	if id==e.lead:
		e.erase("rethink")
		e.lead=""
		e.phase="open"
		e.due=g.s.clock+8
		e.read=false
		e.try+=1
		e.share=false
		checkpoint(g,e)
	else:
		var who="旅人" if id=="player" else g.guild.tag(id)
		# A single new round. A late refusal or a second refusal cannot
		# consume the rest of the event. miss excludes every past invitee.
		if not e.has("rethink") and e.end-g.s.clock>=64 and e.lead!="":
			e.rethink=who
			e.phase="scout"
			e.share=false
			e.said=""
			e.way="另作打算"
			e.due=g.s.clock+12
			g.s.folk[e.lead].agenda+=1
			g.guild.remember(g,e.lead,"replan",who+"婉拒合勘，重新权衡人选和办法")
			checkpoint(g,e)
			return
		if e.lead!="": g.guild.remember(g,e.lead,"replan",who+"没有同行，决定独行")
		depart(g,e)

func consistent(g,id,key,say):
	var e=g.s.currents.open
	if not e or waiting(e)!=id: return false
	if RegEx.create_from_string("已(经)?(解决|修好|点亮|查完|领到|平息)|你已答应").search(say): return false
	if key.begins_with("seek_peer_"):
		var peer=key.trim_prefix("seek_peer_")
		for other in R.IDS:
			if other!=peer and other!=id and R.CAST[other] in say: return false
		if "独行" in say or "独自" in say: return false
	if key=="solo_test" and ("单术" in say or "不施法" in say or "只辨纹" in say): return false
	if key.begins_with("solo_") and ("一起去" in say or "同行吗" in say): return false
	if key=="ask_traveler" and ("独自" in say or "独行" in say): return false
	if key=="decline" and ("答应" in say or "我去" in say or "一起去" in say): return false
	if key=="assist_field" and ("分粮" in say or "粮我出" in say): return false
	return true

func decide(g,id,choice,source,say):
	var s=g.s
	var e=s.currents.open
	var d=context(g,id)
	if not d or not consistent(g,id,choice,say) or (choice!="decline" and not choice in d.options): return false
	var before=s.duplicate(true) if source!="本地" else null
	var name_=OPTION.get(choice,"邀"+R.CAST.get(choice.trim_prefix("seek_peer_"),"同伴")+"合勘")
	if choice=="solo_test": name_="独立验证"+lab.NAME[e.k]
	var agent=s.folk[id]
	g.guild.pending.erase(id)
	e.said=say.left(68)
	e.way=name_
	if e.phase=="scout": e.source=source
	if choice=="decline":
		if e.phase=="review":
			abandon(g,e,"决定中止复核")
		else: decline(g,e,id)
	elif e.phase=="reply":
		e.share=choice=="share_field"
		e.tactic="pair"
		depart(g,e)
	elif e.phase=="review":
		e.tactic="experiment" if choice=="solo_test" else "spell" if choice=="hold_ward" else "trace"
		e.phase="walk"
		checkpoint(g,e)
	elif choice=="ask_traveler":
		e.phase="offer"
		e.due=s.clock+32
		tell(g,g.guild.tag(id)+"邀你查"+TITLE[e.k]+" · 点邀约回应")
		checkpoint(g,e)
	elif choice.begins_with("seek_peer_"):
		var other=choice.trim_prefix("seek_peer_")
		add(g,e,other)
		e.phase="reply"
		e.due=s.clock+12
		checkpoint(g,e)
	else:
		e.tactic="experiment" if choice=="solo_test" else "spell" if choice=="solo_ward" else "trace"
		depart(g,e)
	if before!=null:
		g.council.log_choice(g,id,"field",choice,source,say)
		agent.brief=name_
		agent.dialog[-1].action=name_
		s.dispatch_log[-1].action=name_
		if not g.save():
			g.s=before
			g.guild.refresh(g)
			return false
		g.council.broadcast(g,id,"field",choice,source,say)
	return true

func local(g,e):
	var id=waiting(e)
	var d=context(g,id)
	if d.is_empty(): return abandon(g,e,"改约，先回驿")
	var f=g.s.folk[id]
	var choice=""
	if e.phase=="reply":
		choice="assist_field"
		if f.trust.get(e.lead,0)<0: choice="decline"
		elif "share_field" in d.options and g.s.folk[e.lead].rations==0: choice="share_field"
	elif e.phase=="review":
		choice="take_reading"
		if "solo_test" in d.options and g.guild.actor(g.s,id).hp>=55: choice="solo_test"
		elif (g.s.currents.strain[e.k] or e.get("load511",0)>0) and "hold_ward" in d.options and g.guild.actor(g.s,id).hp>=55:
			choice="hold_ward"
	else:
		var peers=d.options.keys().filter(func(t):return t.begins_with("seek_peer_"))
		var bond=f.trust.get("player",0)
		var known=g.s.currents.lab.get(id,{}).get(e.k,{})
		var mastery=int(not known.is_empty() and lab.level(known)>0)
		var need=relief.assessment(g,e.k,e).need
		var trace=1+lab.solo_bonus(g,id,e.k,"trace")+mastery
		var spell_power=2+lab.solo_bonus(g,id,e.k,"spell")+mastery
		var prior=relief.prior_station(g,e.k,e.v)!=""
		var matched=peers.filter(func(p):return relief.complements(g,e.k,id,p.trim_prefix("seek_peer_")))
		if "ask_traveler" in d.options and g.near(g.guild.actor(g.s,id).pos,10) and bond>=1 and not f.rounds.has("field58_"+e.k):
			choice="ask_traveler"
		elif road.style(g.s,id)=="scout" and trace>=need and trace>=spell_power: choice="solo_trace"
		elif "solo_test" in d.options and prior and (not matched or road.style(g.s,id)=="weave"): choice="solo_test"
		elif peers and g.s.currents.strain[e.k]:
			choice=matched[0] if matched else peers[0]
		elif "solo_test" in d.options and prior: choice="solo_test"
		elif peers and road.style(g.s,id)=="aid": choice=peers[0]
		elif "solo_test" in d.options and road.style(g.s,id)=="weave" and lab.level(g.s.currents.lab.get(id,{}).get(e.k,{"seen":0,"lesson":0,"proof":0}))<2: choice="solo_test"
		elif "solo_test" in d.options and R.VALUES[id].study>=7 and not lab.level(g.s.currents.lab.get(id,{}).get(e.k,{"seen":0,"lesson":0,"proof":0})): choice="solo_test"
		elif matched and need>maxi(trace,spell_power): choice=matched[0]
		elif peers and (not "solo_ward" in d.options or f.rations==0 or g.s.annals.people[id].role in ["lead","care"]): choice=peers[0]
		elif "solo_trace" in d.options and road.style(g.s,id)=="scout": choice="solo_trace"
		elif "solo_ward" in d.options: choice="solo_ward"
		else: choice="solo_trace"
	decide(g,id,choice,"本地","")

func abandon(g,e,reason):
	for id in e.crew.duplicate():
		if not id in e.miss: e.miss.append(id)
		release(g,e,id,TITLE[e.k]+" · "+reason)
	e.try+=1
	e.erase("rethink")
	if e.signed and not "player" in e.miss: e.miss.append("player")
	e.signed=false
	e.said=""
	e.source=""
	e.tactic="trace"
	e.share=false
	e.read=false
	e.lead=""
	e.phase="open"
	e.due=g.s.clock+9
	e.way=reason
	checkpoint(g,e)

func stop(g,e,id):
	var leg=e.steps[id].leg
	if leg==0: return ["应急井",g.guild.LOC.supplies]
	if leg==1: return ["柜台",g.guild.LOC.cook]
	return site(e,leg>=3)

func at(g,id,pos,dist=1.25):
	var a=g.guild.actor(g.s,id)
	return a.hp>0 and a.pos.distance_to(pos)<=dist and g.clear(a.pos,pos)

func journey(g,e,dt):
	var s=g.s
	var ready=true
	for id in e.crew:
		var f=s.folk[id]
		var a=g.guild.actor(s,id)
		if a.hp<26: return abandon(g,e,"伤重，换人接手")
		if a.hp<46 and f.rations>1 and not e.share and g.party.can_eat(g,a):
			f.rations-=1
			g.party.meal(g,a)
			a.hp=mini(g.party.max_hp(id),a.hp+28)
			g.save_next=true
		if g.guild.battle(g,id,dt):
			e.steps[id].work=0.0
			ready=false
			continue
		var row=e.steps[id]
		var pos=stop(g,e,id)[1]
		if not at(g,id,pos):
			row.work=0.0
			ready=false
			if g.guild.walk_to(g,a,pos,g.guild.speed(s,id)*dt): row.stall=0.0
			else:
				row.stall+=dt
				if row.stall>5: return abandon(g,e,"封路，另寻向导")
			continue
		a.cast=0.16
		row.work+=dt
		if row.work<1.6:
			ready=false
			continue
		if row.leg<2:
			ready=false
			if row.leg==0:
				if not "water" in f.bag: f.bag.append("water")
			else:
				if not "water" in f.bag: return abandon(g,e,"水不够，回驿备粮")
				f.bag.erase("water")
				f.rations+=2
				g.guild.remember(g,id,"cook","为"+TITLE[e.k]+"做了两份行粮")
			row.leg+=1
			row.work=0.0
			g.save_next=true
	if not ready: return
	if not e.read:
		if e.share:
			var helper=e.crew[1]
			if s.folk[helper].rations<2: return abandon(g,e,"行粮不足")
			s.folk[helper].rations-=1
			s.folk[e.lead].rations+=1
			g.guild.remember(g,e.lead,"share","在"+site(e,false)[0]+"收到一份行粮",helper,1)
			g.guild.remember(g,helper,"share","在"+site(e,false)[0]+"分出一份行粮",e.lead,1)
		for id in e.crew:
			if s.folk[id].rations<1: return abandon(g,e,"行粮不足")
		for id in e.crew:
			s.folk[id].rations-=1
			e.steps[id].leg=3
			e.steps[id].work=0.0
			g.guild.remember(g,id,"field58","在"+site(e,false)[0]+"辨出"+SIGNS[e.k][e.clue])
		e.read=true
		if e.tactic!="pair" and (e.k in s.currents.missed or g.guild.actor(s,e.lead).hp<55 or e.v==1 and e.clue==0 or e.get("load511",0)>1 and e.tactic=="trace"):
			e.phase="review"
			e.due=s.clock+10
		checkpoint(g,e)
		return
	if e.signed:
		# Leave time to choose how to finish, even when already on site.
		if e.steps[e.lead].work<32 and e.end-s.clock>2: return
		e.signed=false
		e.tactic="trace"
	var leader=g.guild.actor(s,e.lead)
	if e.tactic in ["spell","experiment"] and (leader.get("focus31",100.0)<26 or spell(g,e.lead,e.k)=="" or (e.tactic=="experiment" and not lab.ready(g,e.lead,e.k))):
		if e.tactic=="experiment":
			var n=lab.note(s,e.lead,e.k)
			n.miss+=1
			n.why="第二站精力不足，改议办法" if leader.get("focus31",100.0)<26 else "缺少组合前置术"
		e.steps[e.lead].work=0.0
		e.phase="review"
		e.due=s.clock+9
		e.tactic="trace"
		checkpoint(g,e)
		return
	finish(g,e,e.crew.duplicate(),false,e.tactic)

func teach(g,id,k,cast):
	var key=spell(g,id,k)
	if key=="": return
	g.study.study_hint(g,id,key)
	if cast:
		g.study.practice(g,id,key)
		if id!="player":
			var a=g.guild.actor(g.s,id)
			a.focus31=a.get("focus31",100.0)-26
			a.recover32=g.s.clock+1.5

func work_done(g,e):
	if e.phase!="walk" or not e.read or not e.crew or g.s.clock>=e.end: return false
	for id in e.crew:
		var row=e.steps[id]
		if row.leg!=3 or row.work<1.6 or g.guild.actor(g.s,id).hp<26 or not at(g,id,site(e,true)[1]): return false
	return true

func join_ready(g,e):
	return e.signed and e.crew.size()==1 and e.tactic=="pair" and work_done(g,e)

func finish(g,e,participants,player,method):
	var s=g.s
	var c=s.currents
	if not c.open or not is_same(c.open,e): return false
	if method=="lost":
		if player or participants or s.clock<e.end: return false
	elif player:
		if not e.scan or s.p.hp<=0 or s.clock>=e.end or not g.in_reach(site(e,true)[1],2.5): return false
		if e.k=="wake" and s.clock>=e.get("ember",0): return false
		if method=="pair":
			if participants==e.crew and participants:
				if not join_ready(g,e): return false
			elif participants.size()!=1 or participants[0]!=ready_peer(g,e): return false
		elif participants or method not in ["spell","gear","trace"]: return false
	else:
		if e.signed or e.tactic!=method or participants!=e.crew or not work_done(g,e): return false
		if (method=="pair")!=(participants.size()==2): return false
		if method in ["spell","experiment"] and (spell(g,e.lead,e.k)=="" or g.guild.actor(s,e.lead).get("focus31",100)<26): return false
		if method=="experiment" and not lab.ready(g,e.lead,e.k): return false
	var k=e.k
	var won=method!="lost"
	var end=site(e,true)
	var names=[]
	if player: names.append("旅人")
	for id in participants: names.append(g.guild.tag(id))
	var group="、".join(names)
	var resolution={"experiment":"实验证实"+lab.NAME[k],"spell":"施术","trace":HAND[k][e.clue],"pair":"合勘","gear":"借装备校准","lost":"错过"}[method]
	var result={"dew":"渠水流回药圃","echo":"风墙挡住飞刺","wake":"归灯照亮潮路"}[k]
	var line=TITLE[k]+" · "+group+"在"+end[0]+resolution+"，"+result if won else TITLE[k]+"未能及时化解，留下余患"
	if won:
		c.missed.erase(k)
		if k=="dew": s.market.patch=mini(3,s.market.patch+1)
		for id in participants:
			var f=s.folk[id]
			var peer="player" if player else participants[1-participants.find(id)] if participants.size()==2 else ""
			f.rounds["field58_"+k]=f.rounds.get("field58_"+k,0)+1
			var support=player and method=="pair" and id not in e.crew
			teach(g,id,k,support or (method=="spell" and not player and id==e.lead))
			if support: g.combat._effect(s,lab.FX[k],end[1],.6)
			g.guild.remember(g,id,"venture58",line,peer,1)
			g.Social.credit(g,id,"research")
			if id in e.crew: f.trips+=1
		if player:
			teach(g,"player",k,method=="spell")
			if not c.lore.has(k): c.lore[k]=participants[0] if participants else "player"
			g.combat._effect(s,{"dew":"snow","echo":"gust","wake":"shell"}[k],end[1],.6)
	elif k not in c.missed: c.missed.append(k)
	c.after[k]={"until":s.clock+(310 if won else 110),"pulse":s.clock+1,"v":e.v,"won":won}
	c.book.append({"n":c.n,"k":k,"v":e.v,"cause":e.cause,"text":line,"t":s.clock,"method":method,"actors":participants.duplicate(),"player":player,"origin":e.source,"offer":e.way})
	if c.book.size()>36: c.book.pop_front()
	lab.finish(g,e,participants+(["player"] if player else []),method)
	for id in e.crew.duplicate():
		if not won: g.guild.remember(g,id,"lost","没赶上"+TITLE[k])
		elif id not in participants: g.guild.remember(g,id,"news",line,"",0,"驿站转述")
		release(g,e,id)
		var f=s.folk[id]
		f.jobs=["sleep"]
		f.work=0.0
		f.stuck=0.0
	c.open={}
	c.next=s.clock+(110.0 if not won else 165.0)
	if s.navigation=="current":
		s.navigation="auto"
		if not player:
			var next_step=" · 到"+end[0]+"可加固" if won and c.after[k].get("strength",4)<4 else ""
			g.notice.emit(TITLE[k]+(" · "+group+"已处置" if won else " · 已错过")+next_step,"collect")
	g.save_next=true
	if test_trace.is_valid(): test_trace.call(g,e)
	if not player: tell(g,line)
	return true

func tick(g,dt):
	var s=g.s
	var c=s.currents
	if s.clock>=pulse:
		pulse=s.clock+.5
		lab.tick(g)
		if not c.open and s.clock>=c.next: spawn(g)
		for k in c.after.keys():
			var field=c.after[k]
			if s.clock>=field.until:
				c.after.erase(k)
				continue
			var pos=SITES[k][2+field.v][1]
			if not field.won or s.clock<field.pulse: continue
			var side=field.get("side511",false)
			if k=="echo":
				for i in range(s.shots.size()-1,-1,-1):
					var shot=s.shots[i]
					if shot.pos.distance_to(pos)<7 and g.clear(pos,shot.pos) or side and shot.pos.distance_to(relief.POINT[k])<5 and g.clear(relief.POINT[k],shot.pos):
						if g.near(pos,14): g.combat._effect(s,"gust",shot.pos,.26)
						s.shots.remove_at(i)
				field.pulse=s.clock+1.5
			elif s.p.hp>0 and (g.in_reach(pos,4.5) or side and g.in_reach(relief.POINT[k],4.5)):
				if k=="dew" and s.water<3:
					s.water+=1
					g.combat._effect(s,"snow",s.p.pos,.45)
				elif k=="wake":
					s.p.protected_until=maxf(s.p.get("protected_until",0.0),s.clock+2)
					g.combat._effect(s,"shell",s.p.pos,.38,s.p.look)
				field.pulse=s.clock+9.0
	var e=c.open
	if not e: return
	if s.clock>=e.end:
		finish(g,e,[],false,"lost")
		return
	if e.scan and e.k=="wake" and s.clock>=e.get("ember",0):
		e.scan=false
		tell(g,"潮雾熄了引火 · 回"+site(e,false)[0]+"可再取")
		g.world_dirty=true
	if e.scan and e.k=="echo" and s.clock>=e.get("pulse",0):
		var pos=site(e,true)[1]
		var near=g.in_reach(pos,8.0)
		if e.has("shot_at"):
			if near and s.shots.size()<16:
				s.shots.append({"pos":pos,"v":pos.direction_to(e.aim)*6.7,"life":1.35,"damage":7,"elite":false})
			e.erase("shot_at")
			e.erase("aim")
			e.pulse=s.clock+4.5
		elif near and s.p.pos.distance_to(pos)>2.5:
			e.aim=s.p.pos
			e.shot_at=s.clock+1.1
			e.pulse=e.shot_at
			g.combat._effect(s,"gust",pos,.85,pos.direction_to(e.aim))
		else: e.pulse=s.clock+.35
	if e.phase=="walk":
		wait+=dt
		if wait<.16 and not g.near(g.guild.actor(s,e.lead).pos,15): return
		var span=wait
		wait=0.0
		journey(g,e,span)
		return
	if s.clock<e.due: return
	if e.phase=="open":
		if e.try<3 and e.end-s.clock>36:
			e.due=s.clock+2.5
			consider(g,e)
	elif e.phase=="offer":
		if not "player" in e.miss: e.miss.append("player")
		depart(g,e)
	else:
		var id=waiting(e)
		if s.clock>=g.guild.pending.get(id,0.0)+1:
			g.guild.pending.erase(id)
			local(g,e)

func nearby(g,list):
	if not preload("res://first_path.gd").focus(g):
		relief.nearby(g,list)
		for k in g.s.currents.after:
			var f=g.s.currents.after[k]
			if not f.has("audit") or f.strength>=4 or g.s.clock>=f.audit: continue
			var pos=SITES[k][2+f.v][1]
			if g.in_reach(pos,3): list.append(["audit_"+k,"现场加固",pos])
	for k in road.POST:
		if road.close_to(g,k): list.append(["post_"+k,road.NAME[k],road.POST[k]])
	var e=g.s.currents.open
	if not e or preload("res://first_path.gd").focus(g): return
	var point=target(g)
	if g.in_reach(point[1],2.5): list.append(["current58",TITLE[e.k],point[1]])

func ready_peer(g,e):
	var peer=g.party.id(g)
	if peer=="" or g.council.blocked(g,peer) or not at(g,peer,site(e,true)[1],3.5): return ""
	if peer in e.crew or g.guild.actor(g.s,peer).hp<26 or g.guild.actor(g.s,peer).get("focus31",100)<26: return ""
	if g.s.folk[peer].trust.get("player",0)<0 or spell(g,peer,e.k)=="": return ""
	return peer

func available(g,k):
	var s=g.s
	return s.currents.lore.has(k) and g.study.equipped(g,"player",EQUIP[k])

func use(g,k):
	if not available(g,k) or g.s.clock<g.s.currents.cooling: return
	var s=g.s
	match k:
		"dew":
			if s.water>=3: return
			s.water+=1
		"echo":
			s.p.combo=1
			s.p.next_cut=s.clock+2.5
		"wake":
			s.p.protected_until=maxf(s.p.get("protected_until",0.0),s.clock+1.4)
			g.combat._effect(s,"shell",s.p.pos,.45,s.p.look)
	s.currents.cooling=s.clock+7
	g.combat._label(g,s.p,SKILL[k])

func status(g,id):
	var e=g.s.currents.open
	if e.phase=="offer": return "邀你查"+TITLE[e.k]
	if e.phase=="scout": return "研判"+TITLE[e.k]
	if e.phase=="reply": return "商议合勘"
	return "复核"+TITLE[e.k] if e.phase=="review" else "调查 · "+stop(g,e,id)[0]

func action(app,id):
	if relief.action(app,id): return true
	if road.action(app,id): return true
	if lab.action(app,id): return true
	if id=="history58":
		app.show_page(id)
		return true
	if id=="current58":
		app.show_page("current58")
		return true
	if not id.begins_with("cur58_"): return false
	var g=app.g
	var s=g.s
	var c=s.currents
	var e=c.open
	var key=id.trim_prefix("cur58_")
	if app.page!="current58" or not e or opened!=c.n or s.clock>=e.end or s.p.hp<=0: return true
	var before=s.duplicate(true)
	var msg=""
	if key in ["yes","no"]:
		if e.phase!="offer" or s.clock>=e.due: return true
		e.signed=key=="yes"
		if not e.signed:
			decline(g,e,"player")
			msg=g.guild.tag(e.lead)+("另作打算" if e.phase=="scout" else "将自行调查")
		else:
			e.tactic="pair"
			depart(g,e)
			s.navigation="current"
			msg="在"+site(e,true)[0]+"会合，先各自核对线索"
	elif key in ["track","unpin"]:
		s.navigation="current" if key=="track" else "auto"
		msg="追查"+TITLE[e.k] if key=="track" else "已放下追踪"
	elif not g.in_reach(site(e,e.scan)[1],2.5): return true
	elif g.enemy(s.p.pos,4)!=null:
		app.toast("先引开近处的魔物","")
		return true
	elif key=="scan" and not e.scan:
		e.scan=true
		if e.k=="dew": s.water=mini(3,s.water+1)
		if e.k=="wake": e.ember=s.clock+(70 if road.style(s,"player")=="scout" else 52)
		s.navigation="current"
		msg=SIGNS[e.k][e.clue]+" · 去"+site(e,true)[0]
		g.combat._effect(s,"gust",s.p.pos,.4)
	elif e.scan and key in ["0","1","pair","gear","spell","join"]:
		if e.k=="wake" and s.clock>=e.get("ember",0): return true
		var together=[]
		var approach="trace"
		var k=e.k
		if key=="pair":
			var who=ready_peer(g,e)
			if who=="": return true
			together.append(who)
			approach="pair"
		elif key=="join":
			if not join_ready(g,e): return true
			together=e.crew.duplicate()
			approach="pair"
		elif key=="gear":
			if not g.study.equipped(g,"player",EQUIP[k]): return true
			approach="gear"
		elif key=="spell":
			if spell(g,"player",k)=="" or s.energy<26 or s.spell_cd>0:
				app.toast("需要26精力，等法术冷却后再试","")
				return true
			s.energy-=26
			s.spell_cd=1.2
			s.recover_delay=1.6
			approach="spell"
		elif int(key)!=e.clue:
			app.toast("纹路反了 · "+SIGNS[k][e.clue],"")
			return true
		elif k=="dew":
			if s.water<1:
				app.toast("通渠需要一份水 · 到井边取水或用其他办法","")
				return true
			s.water-=1
		if not finish(g,e,together,true,approach):
			g.s=before
			g.guild.refresh(g)
			return true
		msg=SKILL[k]+" · "+EFFECT[k]
	else: return true
	if not g.save():
		g.s=before
		g.guild.refresh(g)
		return true
	app.show_page("")
	app.toast(msg,"success")
	return true
