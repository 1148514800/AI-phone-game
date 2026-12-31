extends RefCounted
# Three places with separate witnesses. A field report can make another
# route possible, but never completes the player's own expedition.
const FIRST=preload("res://first_path.gd")
const BOOK=["kiln","den","post"]
const START=["voy_kiln","voy_den","voy_post"]
const END=["end_kiln","end_den","end_post"]
const STORY={"kiln":"最后一炉春天","den":"灰尾走失的那晚","post":"没有收信人的船"}
const SITE={"kiln":["烧裂的陶枕","岔烟窑"],"den":["挂毛的兽夹","灰尾窝"],"post":["搁浅的邮筒","引航镜","风旗台"]}
const POS={"kiln":[Vector2(39,94),Vector2(23,95)],"den":[Vector2(101,95),Vector2(89,83)],"post":[Vector2(163,116),Vector2(166,109),Vector2(166,99)]}
const LEAD={"kiln":"沿溪向西 · 药圃东边找两股白烟","den":"向西北循绒毛 · 林道拐角有兽窝","post":"沿海堤向北 · 找两座灯龛之间的风旗"}
const OUT={"flue":"接通暖道","pool":"开冷泉","feed":"留迁徙道","snare":"拆尽铁夹","beacon":"校准夜航灯","chart":"摹出航线"}
const KEYS={"flue":"weave","pool":"scout","feed":"aid","snare":"guard","beacon":"aid","chart":"scout"}
const SPELL={"flue":"fire","pool":"spike","feed":"gale","snare":"quake","beacon":"bolt","chart":"tide"}
const METHODS={"kiln":["flue","pool"],"den":["feed","snare"],"post":["beacon","chart"]}
const COLOR={"kiln":"ffac66","den":"caff9a","post":"83ecff"}
const FOE="ironjaw512"
var points={}
var next_hint=0.0
var seen={}
var quiet={}

func setup(g):
	for k in BOOK:
		points[k]=POS[k].map(func(p):return g.map.safe(p))
		for key in ["voy_"+k,"end_"+k]:
			g.guild.LABEL[key]=SITE[k][0 if key.begins_with("voy_") else -1]
			g.guild.ROUTES[key]="调查"+g.guild.LABEL[key]
	g.guild.LABEL.read_mirror="引航镜"
	g.guild.ROUTES.read_mirror="读取引航镜"
	if not g.s.has("voyages"):
		g.s.voyages={"pin":"","clue":{},"methods":{},"reports":{},"links":{},"dial":0,"bait":false,"scared":false}

func strike(s,who,final):
	if who!="player" and not s.folk.has(who): return
	var v=s.voyages
	if not v.has("jaw60"): v.jaw60={}
	v.jaw60[who]="last" if final else "hit"

func role(s,who):
	var hits=s.voyages.get("jaw60",{})
	if hits.get(who)=="last": return "亲自击退守夹兽"
	if hits.has(who):
		return "协助击退守夹兽" if "last" in hits.values() else "与守夹兽交过手"
	if done(s,"den",who)=="snare": return "现场拆夹，未有参战凭据"
	return ""

static func valid(s):
	if not s.has("voyages"):
		if s.get("navigation")=="voyage": return false
		for f in s.folk.values():
			if f.mission in START or f.jobs.any(func(j):return j in START or j in END or j=="read_mirror"): return false
		return true
	var v=s.voyages
	if not v is Dictionary or not v.has_all(["pin","clue","reports","methods","links","dial","bait","scared"]): return false
	var hits=v.get("jaw60",{})
	if not hits is Dictionary or hits.values().count("last")>1: return false
	for who in hits:
		if (who!="player" and not s.folk.has(who)) or hits[who] not in ["last","hit"]: return false
	if hits:
		var beast=s.monsters.filter(func(a):return a is Dictionary and a.get("id")==FOE)
		if beast.size()!=1 or (beast[0].get("hp",-1)==0)!=("last" in hits.values()): return false
	if v.pin!="" and v.pin not in BOOK: return false
	if v.dial not in [0,1] or not v.bait is bool or not v.scared is bool: return false
	for a in [v.clue,v.methods,v.reports,v.links]:
		if not a is Dictionary: return false
	for k in v.clue:
		if k not in BOOK or not v.clue[k] is int or v.clue[k]<1 or v.clue[k]>=SITE[k].size(): return false
	if not v.reports.get("player",{}) is Dictionary: return false
	if v.pin!="" and (not v.clue.has(v.pin) or v.reports.get("player",{}).has(v.pin)): return false
	for who in v.reports:
		if (who!="player" and who not in s.folk) or not v.reports[who] is Dictionary: return false
		for k in v.reports[who]:
			if k not in BOOK or v.reports[who][k] not in METHODS[k]: return false
	if v.bait and (not v.clue.has("den") or v.reports.get("player",{}).has("den")): return false
	if v.scared and not v.bait: return false
	for who in v.links:
		if who not in s.folk or not v.links[who] is Dictionary: return false
		for k in v.links[who]:
			if k not in BOOK or not v.reports.get(who,{}).has(k) or v.links[who][k]!=v.reports[who][k]: return false
	for who in v.methods:
		if who not in s.folk or s.folk[who].mission not in START: return false
	for who in s.folk:
		var f=s.folk[who]
		if f.mission not in START and not v.methods.has(who):
			if not ("voy_kiln" in f.jobs or "voy_den" in f.jobs or "voy_post" in f.jobs or "end_kiln" in f.jobs or "end_den" in f.jobs or "end_post" in f.jobs or "read_mirror" in f.jobs): continue
			return false
		var jobs=f.jobs.filter(func(j):return j in START or j in END or j=="read_mirror")
		if not jobs:
			if v.methods.has(who) or (f.mission in START and f.jobs!=["sleep"]): return false
			continue
		if f.mission not in START or f.lost or f.jobs.back()!="sleep" or f.mind.mode!="": return false
		var k=f.mission.trim_prefix("voy_")
		var route=[f.mission,"read_mirror","end_post"] if k=="post" else [f.mission,"end_"+k]
		if jobs!=route.slice(route.size()-jobs.size()) or v.methods.get(who,"") not in METHODS[k] or v.reports.get(who,{}).has(k): return false
		for j in f.jobs:
			if j not in route and j not in ["sleep","meet","aid","survey","forage","supplies","cook"]: return false
			if f.jobs.count(j)>1: return false
	return true

func done(s,k,who="player"):
	return s.voyages.reports.get(who,{}).get(k,"")

func peer(g,at):
	var id=g.party.id(g)
	if id=="": return ""
	var a=g.guild.actor(g.s,id)
	return id if a.hp>0 and a.pos.distance_to(at)<4 and g.clear(a.pos,at) else ""

func witness(s,k,method=""):
	for id in s.voyages.reports:
		if id!="player" and done(s,k,id)!="" and (method=="" or done(s,k,id)==method): return id
	return ""

func guide(g):
	var v=g.s.voyages
	var k=v.pin
	if k=="den" and v.scared: return "惊跑了 · 回兽夹安抚，不用再投粮"
	if k=="den" and v.bait: return "带幼兽走 · 别冲刺、别出剑，避开敌人"
	if k=="post" and v.clue.post==1: return "循断旗向北 · 先看南灯龛南边的镜子"
	return LEAD[k] if k!="" else ""

func goal(g):
	var v=g.s.voyages
	var i=0 if v.pin=="den" and v.scared else v.clue[v.pin]
	return [SITE[v.pin][i],points[v.pin][i]]

func nearby(g,list):
	if FIRST.focus(g): return
	for k in BOOK:
		for i in points[k].size():
			var at=points[k][i]
			if g.in_reach(at,2.25): list.append(["voyage_"+k+str(i),SITE[k][i],at])

func tick(g):
	var s=g.s
	var v=s.voyages
	if v.bait and not v.scared and (s.p.swing>0 or s.roll>0 or s.p.hp<=0 or s.p.pos.distance_squared_to(points.den[0])>625):
		v.scared=true
		g.save_next=true
		g.notice.emit("幼兽逃回兽夹 · 回去安抚即可","alert")
	if s.clock<next_hint: return
	next_hint=s.clock+0.56
	if FIRST.focus(g) or g.enemy(s.p.pos,6)!=null or g.radio.active(g): return
	for k in BOOK:
		if seen.has(k) or s.voyages.clue.has(k) or not g.near(points[k][0],8): continue
		seen[k]=true
		g.wild.speak(g,{"kiln":"路边有半只陶枕，还冒着热气。","den":"夹齿上有灰毛。听，灌木里有叫声。","post":"海鸟在啄一只漂上岸的邮筒。"}[k])
		break

func lesson(g,who,k,m):
	var v=g.s.voyages
	if done(g.s,k,who)!="": return ""
	if not v.reports.has(who): v.reports[who]={}
	v.reports[who][k]=m
	var spell=SPELL[m]
	var note=g.study.study_hint(g,who,spell)
	var field=KEYS[m]
	if m=="snare" and not v.get("jaw60",{}).has(who): field="scout"
	g.currents.road.adventure(g,who,field)
	var label=g.study.NAMES[spell]
	if g.study.advanced(g,who,spell): return " · "+label+"「"+g.study.FORMS[spell]+"」已掌握"
	if spell not in g.study.skills(g,who): return " · "+label+"笔记已存，先习得此术"
	return " · "+label+("新笔记" if note else "笔记已存")+" · 施术 %d/%d"%[g.study.profile(g,who).xp.get(spell,0),g.study.NEED]

func bond(g,id,k,m):
	var v=g.s.voyages
	if not v.links.has(id): v.links[id]={}
	if v.links[id].has(k): return
	v.links[id][k]=m
	g.guild.remember(g,id,"inquiry","和旅人在"+SITE[k][-1]+OUT[m],"player",1)
	if g.study.study_hint(g,"player",SPELL[m]): g.notice.emit(g.guild.tag(id)+"与你共记了"+g.study.NAMES[SPELL[m]]+"笔记","collect")

func dispatch(g,who):
	var v=g.s.voyages
	var lines=[]
	for k in BOOK:
		if done(g.s,k,who)!="": lines.append(SITE[k][-1]+"·"+OUT[done(g.s,k,who)]+("（旅人在场）" if v.links.get(who,{}).has(k) else "（独立）"))
	var credit=role(g.s,who)
	if credit!="": lines.append(credit)
	return lines

func story(g,page):
	var k=page.trim_prefix("voyage_").left(-1)
	var i=int(page.right(1))
	var s=g.s
	var v=s.voyages
	var lines=[]
	var buttons=[]
	var clue=v.clue.get(k,0)
	var who=peer(g,points[k][i])
	var first=witness(s,k)
	var finish=done(s,k)
	if finish!="":
		lines=[OUT[finish]+" · "+ending(finish),g.study.NAMES[SPELL[finish]]+"的笔记留在术页里。"]
	elif i>clue:
		lines=[["压印缺了一半。向东找烧成半截的陶枕。","夹子通向东南的林桥，那里有一只走失的幼兽。","沿海堤向南找搁浅的邮筒。"][BOOK.find(k)] if not clue else "往南看，倒下的桅杆上有一面镜子。"]
	elif i==0:
		if k=="kiln":
			lines=["旧窑不烧瓷。这里的人把春天封进枕里，送给雪线的孩子。","窑工刻了三道痕，东边日出，西边日落，北边有霜。","枕底小字「先开迎日的风门，再关掉霜来的那扇。」"]
		elif k=="den":
			lines=["幼兽在舔夹边的盐。窝在西北，铁夹边潜着吐刺的兽。","喂它走安全的小路，勿出剑、闪避或离开太远。","也可空手去拆夹，先躲过守夹兽的飞刺。"]
			if not v.bait: buttons.append(["引路 · 干粮 1","v_feed",1])
			elif v.scared: buttons.append(["轻声安抚","v_soothe",1])
		else:
			lines=["船上只有写给岸上的家书，没写收信人。","「我们去看不见灯的地方。把舷号照回来就好。」","镜框上的灯信，短一下是点，长一下是横。"]
		buttons.append(["循迹" if not clue else "再看路线","v_begin"])
	elif k=="kiln":
		lines=["空窑的热风能温路，冷凝水也能留作泉眼。","陶枕写着「先迎日，再关霜」。风门 · 东日、西暮、北霜。","已开东门 · 该关哪扇？" if v.dial else "选风门接暖道（火球笔记），或用水开泉（冰锥笔记）。"]
		buttons=[["东","v_east"],["西","v_west"],["北","v_north"],["开泉 · 水 1","v_pool"]]
	elif k=="den":
		var beast=g.by_id(FOE)
		lines=["铁夹围着一窝失去气味的幼兽。","送幼兽穿过兽径，记下风刃术理。拆掉夹阵，记下地脉术理。"]
		if v.scared: lines.append("幼兽躲回去了。回兽夹轻声安抚，或留下迎战。")
		if v.bait and not v.scared: buttons.append(["送回幼兽","v_home",1])
		if who!="" and "gale" in g.study.skills(g,who): buttons.append([g.guild.tag(who)+"引风","v_wind"])
		if beast==null: buttons.append(["拆夹迎战","v_fight"])
		elif beast.hp<=0: buttons.append(["取下夹阵","v_snare",1])
		else: lines.append("守夹兽还在近处，贴身绕开飞刺，空隙中反攻。")
	elif i==1:
		lines=["把邮筒压上镜沿，折光映出三个间隔。","短　短　长。海上等的，是同样的回信。","再向北越过南灯龛，去两座灯之间的风旗台。"]
		buttons=[["抄下灯信","v_read",1]]
	else:
		lines=["风旗尖指向沉船。回信让船靠岸，海图能带后来者出海。","复原镜中灯信（连雷笔记），或趁退潮摹海图（退潮笔记）。","潮已退，海床可见。" if g.wild.low(s) else "正涨潮。带懂退潮的人，或等海床露出。"]
		buttons=[["· — ·","v_dot"],["· · —","v_beacon"],["— · ·","v_dash"],["临摹海图","v_chart"]]
	if k=="kiln" and i==1 and (finish=="pool" or witness(s,k,"pool")!="") and s.water<3:
		buttons.append(["装满水囊","v_fill"])
	if first!="" and lines.size()<5: lines.append(g.guild.tag(first)+"曾来过 · "+OUT[done(s,k,first)]+"。"+("这里还留着另一条路。" if finish=="" else ""))
	if not buttons: buttons=[["离开","close"]]
	return [STORY[k]+"  /  "+SITE[k][i],lines,buttons]

func ending(m):
	return {"flue":"北门到溪谷，暖风为赶路的人回精。","pool":"窑边涌出清泉，靠近可装满水囊。","feed":"走在鸣铃林里，顺风赶路回精更快。","snare":"林中滑步耗能减少。","beacon":"灯信引雷，在海岸施放连雷少耗 4 精力。","chart":"看懂了暗流，岸边滑步耗能减少。"}[m]

func action(app,id):
	if not id.begins_with("v_"): return false
	var g=app.g
	var page=app.page
	if page.begins_with("voyage_") and g.s.p.hp>0 and g.nearby().any(func(a):return a[0]==page):
		if story(g,page)[2].any(func(button):return button[1]==id):
			perform(g,page,id)
	app.show_page("")
	return true

func perform(g,page,id):
	var k=page.trim_prefix("voyage_").left(-1)
	var i=int(page.right(1))
	var at=points[k][i]
	var s=g.s
	var v=s.voyages
	var who=peer(g,at)
	var before=s.duplicate(true)
	var msg=""
	var m=""
	match id:
		"v_begin","v_feed","v_soothe","v_read":
			if id=="v_feed":
				if s.food<=0:
					g.notice.emit("没有干粮 · 还可以空手去拆夹","alert")
					return
				v.bait=true
				s.food-=1
			if id=="v_soothe": v.scared=false
			v.clue[k]=maxi(i+1,v.clue.get(k,0))
			v.pin=k
			s.navigation="voyage"
			msg=guide(g)
		"v_pool":
			if s.water<1:
				g.notice.emit("缺一囊水 · 也可按枕上刻痕调风门","alert")
				return
			s.water-=1
			m="pool"
		"v_east","v_west","v_north":
			if v.dial==1 and id=="v_north": m="flue"
			else:
				v.dial=1 if id=="v_east" else 0
				msg="东门送来热风 · 再关一道" if v.dial else "烟倒灌，风门复位 · 朝日的一侧先开"
		"v_fight":
			var foe=g.make_enemy(FOE,g.map.safe(at+Vector2(-1,-2)),true)
			s.monsters.append(foe)
			msg="守夹兽跃出 · 侧身避刺，贴近反击"
		"v_home": m="feed"
		"v_wind":
			if not spend_wind(g,who):
				g.notice.emit("等同伴恢复精力，靠近再试","alert")
				return
			m="feed"
		"v_snare": m="snare"
		"v_chart":
			if not g.wild.low(s) and not "tide" in s.skills and not (who!="" and "tide" in g.study.skills(g,who)):
				g.notice.emit("潮头盖住暗礁 · 待潮退再摹","alert")
				return
			m="chart"
		"v_beacon": m="beacon"
		"v_dot","v_dash":
			g.notice.emit("远船没有应答 · 回南面照镜核对长短","alert")
			return
		"v_fill":
			if s.water>=3: return
			s.water=3
			msg="冷凝泉 · 补满三囊水"
		_: return
	if m!="":
		if k=="den":
			v.bait=false
			v.scared=false
		if v.pin==k:
			v.pin=""
			if s.navigation=="voyage": s.navigation="auto"
		msg=OUT[m]+lesson(g,"player",k,m)
		if who!="" and not v.methods.has(who) and done(s,k,who)=="":
			lesson(g,who,k,m)
			bond(g,who,k,m)
		g.record("path512_"+k,STORY[k]+" · "+OUT[m],who=="xia",at)
	if g.commit(before,"",msg) and m!="": g.wild.speak(g,ending(m))

func spend_wind(g,id):
	if id=="" or not "gale" in g.study.skills(g,id): return false
	var a=g.guild.actor(g.s,id)
	var need=g.combat.cost(g,"gale",id)
	if a.hp<=0 or a.get("focus31",100.0)<need or g.s.clock<a.get("spell_ready31",0.0): return false
	a.focus31=a.get("focus31",100.0)-need
	a.cast=.3
	a.recover32=g.s.clock+1.35
	a.spell_ready31=g.s.clock+g.combat.COOL.gale
	g.combat._effect(g.s,"snow",a.pos,.36)
	return true

# Costs and effects persist as properties of a route. Two alternative
# rewards cannot be stacked by re-entering or by following a second scout.
func district(at):
	if at.x>=132: return "post"
	if at.x>=80 and at.y>=48 and at.y<100: return "den"
	if at.x<65 and at.y>=83 and at.y<=109: return "kiln"
	return ""

func boost(s):
	var k=district(s.p.pos)
	if k=="": return false
	return done(s,k) in ["flue","feed"]

func proposal(g,id):
	var s=g.s
	if s.clock<180 or FIRST.focus(g) or g.party.id(g)==id: return {}
	# Don't crowd out apprenticeships. A new observation by the traveller
	# can, however, give a young scout a personal reason to leave early.
	if s.market.season<4 and not s.voyages.clue: return {}
	var f=s.folk[id]
	if s.voyages.reports.get(id,{}).size()>=BOOK.size(): return {}
	if f.jobs or f.at>s.clock+4 or f.rounds.get("proposal512",0)>s.clock or f.retry_route: return {}
	if not f.trips and not (f.has("shore") and s.clock>300): return {}
	if not g.wild.inquiry.can_depart(g,id) or g.currents.held(g,id): return {}
	var life=s.annals.people[id]
	var fav=INTEREST[id]
	var options={}
	var best=""
	var score=-100.0
	var scores={}
	var v=s.voyages
	var know=g.study.skills(g,id)
	var notes=f.study.notes
	for k in BOOK:
		if done(s,k,id)!="" or f.rounds.get("avoid512_"+k,-1)>=s.market.season: continue
		if f.has("shore") and k!="post" and not f.rounds.has("east_trip") and done(s,"post",id)=="": continue
		if k=="post" and not f.has("shore") and not (s.sea.stage>0 or f.rounds.has("east_trip")): continue
		var at=g.guild.actor(s,id).pos
		var rank=5 if k==fav[0] else 1
		if life.role in {"kiln":["trade","lead"],"post":["research","venture"],"den":["mentor","care"]}[k]: rank+=4
		if witness(s,k)=="": rank+=3
		if vouch(g,id,k): rank+=2
		var request=v.clue.has(k) and done(s,k)=="" and f.trust.get("player",0)>0
		if f.rounds.has("miss512_"+k): rank+=2
		if s.voyages.clue.has(k) and done(s,k)=="": rank+=3
		for m in METHODS[k]:
			if m=="pool" and not ("spike" in know or f.bag.has("water") or k==fav[0] and m==fav[1]): continue
			if m=="feed" and f.rations<2 and "gale" not in know: continue
			if m=="snare" and g.guild.actor(s,id).hp<62: continue
			if f.rations<1: continue
			var new_method=witness(s,k,m)==""
			var missing=SPELL[m] in know and SPELL[m] not in notes
			# Already documented? Revisit only for a personal question,
			# a trusted partner, or to put a missing technique into practice.
			if not request and not missing:
				if not new_method and m!=fav[1]: continue
				if v.reports.has(id) and k!=fav[0] and not (new_method and vouch(g,id,k)): continue
			var value=rank+int(m==fav[1])*6+int(missing)*4+int(new_method)*3-int(SPELL[m] in notes)*2
			value-=int(m=="snare" and f.rounds.has("miss512_den"))*6
			value-=at.distance_to(points[k][0])/30.0
			if value>scores.get(k,-100.0):
				scores[k]=value
				options["voy_"+k]=m
			if value>score:
				score=value
				best=k
	if best=="": return {}
	var m=options["voy_"+best]
	var action="voy_"+best
	var costs={"flue":"辨陶枕风门","pool":"凝水开泉","feed":"引风或再花一粮送幼兽","snare":"冒险击退守夹兽","beacon":"复原灯信","chart":"候潮摹海图"}
	var offered={action:STORY[best]+" · "+costs[m]+"，行粮一份"}
	if g.council.can_invite(g,id) and not g.society.busy(g,"player") and f.trust.get("player",0)>=0 and not f.rounds.has("passed512_"+best):
		offered["invite_"+action]="先邀旅人同行，再"+costs[m]+"；被拒仍可独自去"
	var alt=scores.keys().filter(func(key):return key!=best)
	alt.sort_custom(func(a,b):return scores[a]>scores[b])
	var routes={action:m}
	if alt:
		var key="voy_"+alt[0]
		offered[key]=STORY[alt[0]]+" · "+costs[options[key]]+"，行粮一份"
		routes[key]=options[key]
	var b=g.guild
	var state={"inquiry":{"个人调查":STORY[best],"牵挂":fav[2],"方法":routes,"路线":SITE[best],"可能印证":g.study.NAMES[SPELL[m]],"曾失手":f.rounds.get("miss512_"+best,0),"实地记录":dispatch(g,id),"我会":know.duplicate(),"玩家信任":f.trust.get("player",0),"志向":life.purpose},"food":f.rations,"life":b.actor(s,id).hp,"with_player":false,"traveller":{"task":s.market.commission,"meals":s.food}}
	var setbacks=[]
	for event in f.mem:
		if event.key in ["passed","lost"] and event.source=="亲历":
			setbacks.append({"时间":event.time,"结果":event.result})
	if setbacks: state.inquiry["过往受阻或婉拒"]=setbacks.slice(-2)
	var unavailable=[]
	for site in BOOK:
		if f.rounds.has("passed512_"+site): unavailable.append(STORY[site])
	if unavailable: state.inquiry["旅人已婉拒同行"]=unavailable
	return {"options":offered,"status":state,"revision":f.revision,"name":b.tag(id),"traits":b.PEOPLE[id][1],"goal":life.purpose,"memories":b.recall(g,id,"inquiry","player",3)}

const INTEREST={
	"shi":["den","snare","采药人怕踩中旧夹，自己扛不扛得住飞刺？"],
	"mi":["den","feed","兽径上能找到失散的种子，别用火。"],
	"wu":["post","chart","想抄一条没人走过的近路。"],
	"xia":["kiln","flue","陶枕上的热痕能否证明山里曾经通暖？"],
	"tao":["kiln","pool","药圃旁若有水，过路人就少背一囊。"],
	"xiu":["post","beacon","织工从前拿长短信号等家人。"],
	"lian":["post","chart","哪条水道值得押一船盐？"],
	"yan":["kiln","pool","火窑能不能留住冷泉，想亲手试。"],
	"wan":["post","beacon","家人等的是回信，别只顾着测潮。"]}

func vouch(g,id,k):
	var first=witness(g.s,k)
	return first!="" and g.s.folk[id].trust.get(first,0)>0

func ready(g,id):
	if quiet.get(id,0)>g.s.clock: return false
	return not proposal(g,id).is_empty()

func valid_speech(g,id,choice,say):
	if choice=="decline": return not RegEx.create_from_string("保证|算我一份|交给我|说定了|约好了|我会带|我一定|一言为定").search(say)
	var k=choice.trim_prefix("invite_voy_").trim_prefix("voy_")
	if k not in BOOK: return false
	for other in BOOK:
		if other!=k and (STORY[other] in say or SITE[other].any(func(site):return site in say)): return false
	if not g.wild.inquiry.consistent(g,id,choice,say): return false
	if RegEx.create_from_string("已(经)?(查|接通|拆|完成|找到|送回|学会|抄下|发出|复原)|你(已|答应)|说定了|咱们约好").search(say): return false
	if choice.begins_with("invite_") and RegEx.create_from_string("我独自|我一个人|我自己去|不必同行|别跟来").search(say): return false
	return choice.begins_with("invite_") or not RegEx.create_from_string("一起去|同去|一起走|跟我|你来|要不要|同行吗").search(say)

func depart(g,id,choice,source,say):
	var c=proposal(g,id)
	if not c or not c.options.has(choice) or not valid_speech(g,id,choice,say): return false
	var s=g.s
	var f=s.folk[id]
	var job=choice.trim_prefix("invite_")
	var k=job.trim_prefix("voy_")
	f.rounds.proposal512=int(s.clock+520)
	f.origin=source
	f.phrase=say.left(42)
	f.stance=""
	f.mission=job
	f.work=0.0
	f.stuck=0.0
	f.agenda+=1
	f.revision+=1
	f.jobs=[job,"end_"+k,"sleep"]
	if k=="post": f.jobs.insert(1,"read_mirror")
	s.voyages.methods[id]=c.status.inquiry["方法"][job]
	if s.voyages.methods[id]=="pool" and "spike" not in g.study.skills(g,id) and "water" not in f.bag:
		f.jobs.push_front("supplies")
	g.guild.remember(g,id,"route","想去"+SITE[k][0]+"查"+STORY[k],"",0,"未来计划")
	if choice.begins_with("invite_"): g.council.start_meet(g,id)
	g.world_dirty=true
	return true

func local(g,id):
	if g.s.clock<260 or g.s.folk[id].trips<2 and not g.s.folk[id].has("shore") or not ready(g,id): return false
	var c=proposal(g,id)
	var choice=c.options.keys()[0]
	if c.options.has("invite_"+choice) and (g.s.folk[id].trust.get("player",0)>0 or g.s.voyages.clue.has(choice.trim_prefix("voy_"))): choice="invite_"+choice
	return depart(g,id,choice,"本地",c.options[choice])

func suggest(g,id):
	var s=g.s
	var method=s.voyages.methods.get(id,"")
	var f=s.folk[id]
	# A traveller may propose a less risky approach. No new contract
	# unless the adventurer has means and reason to take that approach.
	if method=="snare" and (f.rations>=2 or "gale" in g.study.skills(g,id)) and (f.trust.get("player",0)>0 or f.rounds.has("miss512_den") or g.guild.actor(s,id).hp<70): return "feed"
	if method=="beacon" and "tide" in g.study.skills(g,id) and not "tide" in f.study.notes: return "chart"
	if method=="flue" and f.bag.has("water") and "spike" not in f.study.notes: return "pool"
	return ""

func route(job):
	if job=="read_mirror": return points.post[1]
	return points[job.get_slice("_",1)][0 if job in START else -1]

func setback(g,id):
	var f=g.s.folk[id]
	if not g.s.voyages.methods.has(id): return
	var k=f.mission.trim_prefix("voy_")
	f.rounds.proposal512=int(g.s.clock+70)
	f.rounds["avoid512_"+k]=g.s.market.season+1
	f.rounds["miss512_"+k]=f.rounds.get("miss512_"+k,0)+1
	g.s.voyages.methods.erase(id)

func arrive(g,id,job):
	var b=g.guild
	var s=g.s
	var f=s.folk[id]
	if f.work<1.25: return
	var a=b.actor(s,id)
	var k=f.mission.trim_prefix("voy_")
	var loc=route(job)
	var v=s.voyages
	if not v.methods.has(id) or not f.jobs or f.jobs.front()!=job or a.hp<=0 or a.pos.distance_to(loc)>.82 or not g.clear(a.pos,loc): return b.fail(g,id,"没能核对现场")
	if job not in END:
		b.remember(g,id,"inquiry","亲查过"+b.LABEL[job])
		b.advance(g,f)
		return
	var m=v.methods[id]
	if f.rations<1: return b.fail(g,id,"在"+SITE[k][-1]+"缺粮，下次须备双份")
	if m=="snare":
		var beast=g.by_id(FOE)
		if beast==null:
			s.monsters.append(g.make_enemy(FOE,g.map.safe(loc+Vector2(-1,-2)),true))
			g.save_next=true
			return
		if beast.hp>0:
			if f.work>12: b.fail(g,id,"守夹兽仍在，改日再拆")
			return
	if m=="chart" and not g.wild.low(s) and not "tide" in g.study.skills(g,id): return
	if m=="feed" and not spend_wind(g,id):
		if f.rations<2: return b.fail(g,id,"幼兽缺饵，得备粮或请懂风刃的人来")
		f.rations-=1
	if m=="pool" and not "spike" in g.study.skills(g,id):
		if not f.bag.has("water"): return b.fail(g,id,"没带水样，泉口辨不清")
		f.bag.erase("water")
	f.rations-=1
	v.methods.erase(id)
	lesson(g,id,k,m)
	f.trips+=1
	if g.party.id(g)==id and s.p.hp>0 and g.in_reach(loc,4.0): bond(g,id,k,m)
	else: b.remember(g,id,"inquiry","在"+SITE[k][-1]+OUT[m]+(" · "+role(s,id) if m=="snare" else ""))
	if g.near(loc,9): g.wild.speak(g,b.tag(id)+" · "+OUT[m])
	b.advance(g,f)
	g.save_next=true

# Small pixel silhouettes and readable landmarks; only visible sites draw.
func draw(land):
	var g=land.g
	var s=g.s
	var t=land.t
	var ink=Color("211e32")
	for k in BOOK:
		for i in points[k].size():
			var pos=points[k][i]
			if not land.bounds.has_point(pos): continue
			var at=pos*16
			var cold=Color(COLOR[k])
			var c=cold if done(s,k)=="" else Color("ffe3a1")
			if i==0 and s.voyages.clue.has(k): c=Color("baa98c")
			land.draw_rect(Rect2(at+Vector2(-10,1),Vector2(20,4)),Color("11142691"))
			match k:
				"kiln":
					for j in (2 if i else 1):
						var b=at+Vector2(j*9-7,0)
						land.draw_rect(Rect2(b+Vector2(-1,-10),Vector2(10,12)),ink)
						land.draw_rect(Rect2(b+Vector2(0,-9),Vector2(8,8)),Color("be6641"))
						land.draw_rect(Rect2(b+Vector2(2,-5),Vector2(4,4)),c)
						for h in 3:
							var rise=fposmod(t*9+h*5+j*3,15.)
							land.draw_rect(Rect2((b+Vector2(4+sin(t+rise)*2,-10-rise)).round(),Vector2(4,3)),Color("f3dec0",.9-rise*.05))
				"den":
					for x in range(-9,10,4):
						land.draw_rect(Rect2(at+Vector2(x,-5-abs(x)/3),Vector2(4,8)),Color("835043"))
						land.draw_rect(Rect2(at+Vector2(x,-7-abs(x)/3),Vector2(3,3)),c)
					if (i==0 and (not s.voyages.bait or s.voyages.scared) and done(s,k)=="") or (i==1 and done(s,k)=="feed"): fox(land,at+Vector2(0,-4),t)
				"post":
					land.draw_rect(Rect2(at+Vector2(-3,-21),Vector2(5,24)),ink)
					land.draw_rect(Rect2(at+Vector2(-2,-20),Vector2(2,22)),Color("e5b268"))
					for x in 6:
						var flag=at+Vector2(2*x,-21+roundf(sin(t*4+x*.6)*1.6))
						land.draw_rect(Rect2(flag,Vector2(2,7)),c if x in [1,4] else Color("cb544e"))
					land.draw_rect(Rect2(at+Vector2(-7,-9),Vector2(14,8)),ink)
					land.draw_rect(Rect2(at+Vector2(-6,-8),Vector2(12,5)),Color("448ea6"))
					if i==1 or (i==2 and done(s,k)=="beacon") or fposmod(t,4.)<.3: land.draw_rect(Rect2(at+Vector2(-3,-9),Vector2(5,5)),Color.WHITE)
			for j in 3:
				var p=at+Vector2(12*sin(t+j*1.9),-10+15*cos(t+j*1.9))
				land.draw_rect(Rect2(p.round(),Vector2(2,2)),cold)
# Draw after the walkers. Prefer the trailing side away from the companion.
func escort(land):
	var g=land.g
	var s=g.s
	if not s.voyages.bait or s.voyages.scared: return
	var side=-1 if s.p.look.x>0 else 1
	var id=g.party.id(g)
	if id!="":
		var delta=g.guild.actor(s,id).pos-s.p.pos
		if delta.length()<2.5 and absf(delta.x)>.15: side=-1 if delta.x>0 else 1
	var foot=(s.p.pos*16+Vector2(17*side,4)).round()
	land.draw_rect(Rect2(foot+Vector2(-6,0),Vector2(13,3)),Color("1f203799"))
	fox(land,foot,land.t)

func fox(land,p,t):
	var at=p+Vector2(0,roundf(sin(t*8)))
	land.draw_rect(Rect2(at+Vector2(-5,-6),Vector2(10,7)),Color("738493"))
	for x in [-4,2]:
		land.draw_rect(Rect2(at+Vector2(x,-9),Vector2(3,4)),Color("b6c9d4"))
		land.draw_rect(Rect2(at+Vector2(x,-4),Vector2(2,2)),Color("ffe8b5"))
	land.draw_rect(Rect2(at+Vector2(-2,-1),Vector2(5,2)),Color("fff6dc"))
