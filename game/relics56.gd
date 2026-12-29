extends RefCounted
# Physical sites in the existing grid. Route hints point at the next clue,
# never at the final reward before its keeper has been encountered.
const R=preload("res://registry.gd")
const FIRST=preload("res://first_path.gd")
const KEYS=["rill","chime","foam"]
const TITLE={"rill":"逆游的银鱼","chime":"林中无声钟","foam":"浮灯归巢"}
const POINTS={
	"rill":[Vector2(54,91),Vector2(33,90),Vector2(20,83)],
	"chime":[Vector2(97,88),Vector2(114,85),Vector2(108,64)],
	"foam":[Vector2(159,115),Vector2(185,117),Vector2(181,93)]}
const SITE={"rill":["鱼骨刻痕","逆泉眼","冬卵石床"],"chime":["哑铃树","悬钟桩","蜡封祭坛"],"foam":["蓝沙脚印","沉船肋骨","星螺浅湾"]}
const HINT={"rill":["回水铜管西南，找逆流的鱼群","点逆泉眼引水，再用霜结留下鱼形","靠近冬卵石床，点石床再选「火球融封」","霜脊獾蓄力时侧闪，浸湿再连雷","银鳞可制成回流佩"],
	"chime":["鸣铃林营火西南，树影下有空铃","看树上的环数，由少至多敲响","用风扫蜡，或用火慢慢熔开","越过红圈靠近钟心，避开外环","空心蜡可制成鸣铎"],
	"foam":["白帆渡东侧，循微光找螺群","等潮退再揭帆，退潮术可以提前开路","引蓝光入巢，切勿惊散幼螺","红圈标出落雷，离开锁定位置","星螺壳可制成潮衣"]}
const TALE={"rill":["水停了，鱼骨却全都指向山上。","鱼鳃里的字倒着刻。冻成冰印就能读了。","‘给它们留一场冬天。’鱼卵还在发亮。","幼鱼撞着石床。守巢的獾从霜下冲了出来！","银鱼游进暗渠。原来冬泉也是育种庭的鱼道。"],
	"chime":["枝间挂着三只钟。西一环，东两环，中间三环。","钟舌上有蜂足。树脂封住了传粉的幼蛾。","蜡内刻着祭司的手记，‘让钟声替风送粉’。","空腹的钟蛾振翅。翅下安静，外圈满是蜂蜡。","新一代钟蛾衔着荧穗，把花粉带回了铃林。"],
	"foam":["小螺把船尾的灯当成了月亮，追进了深水。","帆上画着潮线。蓝沙埋着回家的星路。","老织工曾用一排浮灯，领迷路的幼螺回浅滩。","护群的鳐感到了脚步，沿着水影引来雷击。","小螺重返浅湾。船灯熄灭时，海底亮了起来。"]}
const GIFT={"rill":"回流佩","chime":"鸣铎","foam":"潮衣"}
const PERK={"rill":"霜结后用火融冰，回精并溅射邻敌","chime":"第三剑命中时吹散身边的飞刺，缩短闪避冷却","foam":"闪避落地点带起潮水，浸湿近敌并打断蓄力"}
const NAME={"rill":"霜脊獾","chime":"空腹钟蛾","foam":"引雷鳐"}
const TONE={"rill":"86edff","chime":"ffcf66","foam":"a8ffdd"}
const INVITE={"venture":"我想查清这条路。","trade":"或许能找到旧商道。","research":"我想解开那些刻痕。","mentor":"把它教给大家吧。","lead":"值得我们走一趟。","care":"弄清了，后来人就安全了。"}
const SKILL={"rill":"fire","chime":"gale","foam":"tide"}
var pos={}
var next=0.0
var quiet=0.0
var line=""
var until=0.0
var inquiry=preload("res://inquiry575.gd").new()
var flagged={}
var offer={}

func setup(g):
	inquiry.setup(g)
	for k in KEYS:
		pos[k]=POINTS[k].map(func(at):return g.map.safe(at))
	if g.s.has("wild"):
		for m in g.s.monsters:
			if m.has("wild") and not m.has("phase57"):
				m.phase57=2 if m.hp<=ceili(m.max_hp*.34) else 1 if m.hp<=ceili(m.max_hp*.68) else 0
		return
	var w={"pin":"","worn":"","trails":{},"notes":{}}
	for k in KEYS: w.trails[k]={"step":0,"dial":0,"wet":false,"aid":"","shared":"","first":"","result":""}
	g.s.wild=w

static func valid(s):
	if not s.has("wild"): return s.get("navigation")!="wild" and not s.monsters.any(func(m):return m.has("wild"))
	var w=s.wild
	if not w is Dictionary or w.get("pin") not in KEYS+[""] or w.get("worn") not in KEYS+[""]: return false
	if s.get("navigation")=="wild" and w.pin=="": return false
	for m in s.monsters:
		if m.has("wild") and (m.wild not in KEYS or m.id!="wild_"+m.wild): return false
	if not w.get("notes") is Dictionary or not w.get("trails") is Dictionary: return false
	for id in w.notes:
		if id not in s.folk or not w.notes[id] is Dictionary: return false
		for k in w.notes[id]:
			if k not in KEYS or not w.notes[id][k] is int or w.notes[id][k] not in [1,2]: return false
	for k in KEYS:
		var t=w.trails.get(k)
		if not t is Dictionary or not t.get("step") is int or t.step<0 or t.step>5: return false
		if t.get("wet")==true and (k!="rill" or t.step<1): return false
		if not t.get("wet") is bool or not t.get("dial") is int or t.dial not in [0,1,2]: return false
		for key in ["aid","first","shared"]:
			if t.get(key) not in R.IDS+[""]: return false
		if t.get("result") not in ["","archive","share"] or (t.result!="")!=(t.step==5): return false
		if t.step<5 and w.worn==k or (w.pin==k and t.step==5): return false
		if (t.result=="share")!=(t.shared!="") or (t.dial>0 and (t.step!=1 or k!="chime")): return false
		if t.step<3 and s.monsters.any(func(m):return m.id=="wild_"+k): return false
		if t.step>=3:
			var rows=s.monsters.filter(func(m):return m.id=="wild_"+k)
			if rows.size()!=1 or (rows[0].hp>0)!=(t.step==3): return false
			var m=rows[0]
			if m.get("phase57",0) not in [0,1,2] or m.get("shell57",0) not in [0,1,2] or not m.get("ally57",false) is bool: return false
			if not m.get("max_hp") is int or m.max_hp<=0 or m.hp<0 or m.hp>m.max_hp: return false
			if m.get("wild")!=k or not m.get("mark") is Vector2 or not m.mark.is_finite(): return false
			if not m.get("pulse") is float or not is_finite(m.pulse) or m.pulse<0 or m.pulse>1.35 or not m.get("next_wave") is float or not is_finite(m.next_wave): return false
			if not m.get("surge") is bool or not m.get("hits56",[]) is Array or not m.get("hits56",[]).all(func(who):return who in R.IDS): return false
	return true

func aim(g,k):
	var t=g.s.wild.trails[k]
	if t.step==3: return [NAME[k],g.by_id("wild_"+k).pos]
	return [SITE[k][mini(t.step,2)],pos[k][mini(t.step,2)]]

func hint(g,k):
	var t=g.s.wild.trails[k]
	if t.step==5: return PERK[k]
	if t.step==3:
		var foe=g.by_id("wild_"+k)
		if foe.get("shell57",0)>0: return counter_hint(foe)
	if k=="rill" and g.s.p.pos.x<55 and g.s.p.pos.y>106 and not g.s.ice.has(0): return "西桥可绕行，北门浅槽引水霜结更近"
	if t.step==1 and k=="rill" and t.wet: return "泉眼已满，霜结拓印"
	return HINT[k][t.step]

func nearby(g,rows):
	if FIRST.focus(g): return
	for k in KEYS:
		var t=g.s.wild.trails[k]
		if t.step in [3,5]: continue
		var target=aim(g,k)
		if g.in_reach(target[1],2.5): rows.append(["relic_"+k,target[0],target[1]])

# The spring and the second herb survey share a tile. Only the relic's own
# mechanism takes water / ice input. Combat keeps its usual target priority.
func at_spring(g):
	return g.s.wild.trails.rill.step==1 and not FIRST.focus(g) and g.in_reach(pos.rill[1],2.5) and g.enemy(g.s.p.pos,7)==null

func spring_spell(g,ice):
	var s=g.s
	var t=s.wild.trails.rill
	var point=pos.rill[1]
	if s.p.hp<=0 or t.step!=1 or FIRST.focus(g) or not g.in_reach(point,2.5): return false
	if ice!=t.wet:
		g.notice.emit("先向石鳃引水，再用霜结" if ice else "石鳃已满 · 用霜结拓印","")
		return false
	if s.roll>0 or s.p.cast>0 or s.spell_cd>0:
		g.notice.emit("等动作结束、法术冷却后再试","")
		return false
	if s.energy<14:
		g.notice.emit("引水和霜结各需 14 精力","")
		return false
	var before=s.duplicate(true)
	s.energy-=14
	s.recover_delay=1.0
	s.p.cast=.32
	t.wet=true
	if ice: t.step=2
	var msg=hint(g,"rill") if ice else "石鳃已满 · 稍候点霜结拓印"
	var row=g.Social.start(g,"trail/rill","遗迹",["player"],TITLE.rill+" · "+TALE.rill[0],1800.0)
	g.Social.add(g,row,"逆泉眼 · "+msg,"","player")
	s.wild.pin="rill"
	s.navigation="wild"
	if not g.save():
		g.s=before
		g.guild.refresh(g)
		g.notice.emit("未能保存，机关已复原","")
		return false
	g.combat._effect(s,"snow" if ice else "gust",point,.42)
	g.notice.emit(msg,"seal")
	return true

func peer(g):
	if g.party.together(g,5): return g.party.id(g)
	return ""

func speak(g,msg):
	line=msg
	until=g.s.clock+4.8
	quiet=g.s.clock+16.0

func testimony(g,id):
	var w=g.s.wild
	var notes=[]
	for k in w.notes.get(id,{}):
		notes.append("亲见"+SITE[k][w.notes[id][k]-1])
	for k in KEYS:
		if w.trails[k].shared==id: notes.append("与旅人共研"+TITLE[k])
	return notes

func conversation(g,id):
	var s=g.s
	var p=g.guild.actor(s,id)
	var joint=[]
	for note in s.folk[id].mem:
		if note.peer=="player" and note.key in ["field56","inquiry"] and note.source=="亲历": joint.append(note.result)
	var danger=g.enemy(p.pos,7)
	var enemy=NAME.get(danger.get("wild",""),"有魔物") if danger!=null else "视野内安全"
	var track=s.wild.pin
	var following=g.party.id(g)==id
	return {"人在":g.map.area(p.pos),"周围":enemy,"同行":following,
		"同行调查":aim(g,track)[0] if following and track!="" else "",
		"同路亲历":joint.slice(-3),"个人线索":testimony(g,id),
		"对旅人信任":s.folk[id].trust.get("player",0),
		"会用":g.study.skills(g,id).map(func(key):return g.study.NAMES.get(key,key)),
		"刚说过":g.radio.context(id).slice(-3).map(func(t):return t["答复"].left(48))}

func question(g,id,thread):
	# Use a witnessed clue once per conversation. Don't spoil a later site.
	if not thread: return ["问问打算","你准备去哪儿？"]
	var w=g.s.wild
	var asked=thread.map(func(e):return e.get("旅人",""))
	for k in KEYS:
		var t=w.trails[k]
		var rank=w.notes.get(id,{}).get(k,0)
		if t.shared==id:
			var line="一起研究了「"+TITLE[k]+"」，你最在意什么？"
			if line not in asked: return ["聊聊"+GIFT[k],line]
		elif rank>0 and t.step<5:
			var site=SITE[k][rank-1]
			var line="你见过"+site+"，有什么发现？"
			if line not in asked: return ["聊聊"+site,line]
	if asked.back()=="为什么？": return ["问问近况","最近怎么样？"]
	return ["追问 · 为什么","为什么？"]

func recollect(g,id,line):
	var w=g.s.wild
	for k in KEYS:
		if w.trails[k].shared==id and TITLE[k] in line:
			return TALE[k][4]+"我想再试试"+g.study.NAMES[SKILL[k]]+"。"
		var rank=w.notes.get(id,{}).get(k,0)
		for i in rank:
			if SITE[k][i] in line and "发现" in line: return TALE[k][i]+(("顺着鱼骨找石鳃吧。" if k=="rill" else "我还想再找一处印记。") if rank==1 else HINT[k][i+1]+"。")
	return ""

func research(g,id,k,rank):
	var w=g.s.wild
	var book=w.notes.get(id,{})
	if book.get(k,0)>=rank: return
	book[k]=rank
	w.notes[id]=book
	g.currents.road.record(g,id,"scout","find_"+k)
	var t=w.trails[k]
	var msg=g.guild.tag(id)+("发现了"+SITE[k][0] if rank==1 else "核实了"+SITE[k][1]+"的线索")
	g.guild.remember(g,id,"field56",msg)
	if t.first=="": t.first=id
	var row=g.Social.start(g,"wild/"+k+"/"+id,"遗迹",[id],msg,600.0)
	if rank==2:
		g.Social.add(g,row,msg+" · "+HINT[k][2],"resolved",id)
		g.Social.credit(g,id,"research")
		if SKILL[k] in g.study.skills(g,id) and g.study.study_hint(g,id,SKILL[k]):
			g.guild.remember(g,id,"field56","对照两处痕迹，写下"+g.study.NAMES[SKILL[k]]+"进阶笔记")
	g.save_next=true

static func pathfinder(s,g,id):
	return g.currents.road.style(s,id)=="scout" and g.currents.road.trained(s,id,"scout")

func tick(g):
	var s=g.s
	if s.clock<next: return
	next=s.clock+.48
	var w=s.wild
	var who=peer(g)
	for id in s.folk:
		var a=g.guild.actor(s,id)
		if a.hp<=0 or s.folk[id].lost: continue
		for k in KEYS:
			if s.folk[id].mission=="seek_"+k and s.folk[id].jobs: continue
			var rank=w.notes.get(id,{}).get(k,0)
			if rank>=2: continue
			var spot=pos[k][rank]
			var dist=a.pos.distance_squared_to(spot)
			if dist>10.24 and (dist>25 or not pathfinder(s,g,id)): continue
			if g.clear(a.pos,spot): research(g,id,k,rank+1)
	if offer and (w.pin!="" or s.clock>offer.until or who!=offer.id or w.trails[offer.k].step!=0):
		offer={}
	if FIRST.focus(g) or s.clock<quiet or g.guild.watch!="" or g.radio.active(g): return
	for k in KEYS:
		var t=w.trails[k]
		if t.step==5: continue
		var point=aim(g,k)[1]
		var tag=k+str(t.step)+who
		if tag in flagged or not g.near(point,10): continue
		if not g.near(point,6.5) and not pathfinder(s,g,"player"): continue
		if who!="" and g.guild.actor(s,who).pos.distance_to(point)<8 and g.clear(g.guild.actor(s,who).pos,point):
			var knows=w.notes.get(who,{}).get(k,0)>0
			var intro="小心，" if t.step==3 else "我见过这道纹，" if knows else "想查查这里。"
			var words=HINT[k][t.step] if (knows and t.step<=w.notes[who][k]) or t.step==3 else SITE[k][mini(t.step,2)]+"在发光。"
			if t.step==3 and s.p.hp<55 and s.food>0: words="先吃干粮，别硬撑。"
			elif t.step==2 and SKILL[k] in g.study.skills(g,who) and k!="foam": words="让我用"+g.study.NAMES[SKILL[k]]+"来试试？"
			speak(g,g.guild.tag(who)+" · "+intro+words)
		elif t.step==0 and g.clear(s.p.pos,point):
			speak(g,TALE[k][0])
		else: continue
		flagged[tag]=true
		return
	if not inquiry.online and who!="" and not g.council.blocked(g,who) and s.folk[who].rounds.get("ask575",-1)<=s.clock and w.pin=="" and not flagged.has("invite"+who) and g.enemy(s.p.pos,8)==null:
		for k in w.notes.get(who,{}):
			if w.trails[k].step!=0 or s.folk[who].trust.get("player",0)<0: continue
			if s.folk[who].rounds.get("passed575_"+k,-1)==inquiry.rank(g,who,k): continue
			offer={"id":who,"k":k,"until":s.clock+75.0}
			flagged["invite"+who]=true
			speak(g,g.guild.tag(who)+" · 我见过"+SITE[k][0]+"，一起查查？点「寻迹」")
			return

func low(s):
	return fposmod(s.clock,12.0)>=6.0

func copy(g,id):
	var w=g.s.wild
	if id=="trails56":
		var lines=["循着异象找遗迹。换上不同信物，战斗方式也会改变。"]
		if offer: lines[0]=g.guild.tag(offer.id)+"想去"+SITE[offer.k][0]+"。"+offer.get("say",INVITE[g.s.annals.people[offer.id].role])
		var opts=[]
		for k in KEYS:
			var t=w.trails[k]
			var lead=g.guild.tag(t.first)+"见过" if t.first!="" else ["溪谷","鸣铃林","白帆渡"][KEYS.find(k)]
			lines.append(("◆ " if w.worn==k else "◇ ")+TITLE[k]+"  ·  "+(PERK[k] if t.step==5 else lead+" · "+hint(g,k)))
			opts.append([("佩戴"+GIFT[k]) if t.step==5 else TITLE[k],"track56_"+k,1] if k==w.pin else [("佩戴"+GIFT[k]) if t.step==5 else TITLE[k],"track56_"+k])
		if offer:
			opts.append(["答应同行","offer56_yes",1])
			opts.append(["改日再约","offer56_no"])
		elif w.pin!="": opts.append(["放下线索","unpin56"])
		opts.append(["看地图","map"])
		return ["山海寻迹   /   "+(GIFT.get(w.worn,"未佩信物")),lines,opts]
	var k=id.trim_prefix("relic_")
	var t=w.trails[k]
	var who=peer(g)
	var lines=[TALE[k][mini(t.step,4)],hint(g,k)]
	var opts=[]
	match t.step:
		0: opts=[["拓下线索","wild56_trace",1]]
		1:
			match k:
				"rill":
					lines.append("引水、霜结各耗14精力 · 使用泉水，不耗水囊")
					opts=[["霜结拓印","wild56_ice",1]] if t.wet else [["引水入鳃","wild56_water",1]]
				"chime":
					lines.append("旧刻 · 西一环，东两环，中间三环。　已鸣 %d / 3"%t.dial)
					opts=[["西钟","wild56_west"],["中钟","wild56_mid"],["东钟","wild56_east"]]
				"foam":
					lines.append("潮位低，正好揭帆。" if low(g.s) else "潮涨。回到岸上看蓝环，%d 秒后退去。"%ceili(6-fposmod(g.s.clock,12.0)))
					if low(g.s): opts.append(["揭开船帆","wild56_lift",1])
					if "tide" in g.s.skills or g.s.sea.stage>=3: opts.append(["退潮","wild56_tide"])
					opts.append(["回岸观察","close"])
		2:
			if k=="foam": opts=[["用浮灯引路","wild56_light",1]]
			else:
				opts=[["火球融封","wild56_fire",1]]
				if k=="chime" and "gale" in g.s.skills: opts.append(["风刃剥蜡","wild56_gale"])
		4:
			lines.append("珍藏拓本供自己研习，或和在场伙伴共享术理。")
			opts=[["珍藏 · "+GIFT[k],"wild56_archive",1]]
			if who!="": opts.append(["与"+g.guild.tag(who)+"共研","wild56_share"])
	if who!="" and SKILL[k] in g.study.skills(g,who) and ((t.step==2 and k!="foam") or (t.step==1 and k=="foam")):
		opts.append(["请"+g.guild.tag(who)+"施术","wild56_help"])
	return [TITLE[k]+"   /   "+aim(g,k)[0],lines,opts]

func action(app,id):
	var g=app.g
	var s=g.s
	var w=s.wild
	if id=="trails56":
		app.show_page(id)
		return true
	if id in ["offer56_yes","offer56_no"]:
		if app.page!="trails56" or not offer or peer(g)!=offer.id or s.clock>offer.until or w.pin!="" or w.trails[offer.k].step!=0: return true
		var yes=id=="offer56_yes"
		var id56=offer.id
		var site=offer.k
		var row=g.Social.start(g,"guide56/"+site,"遗迹",[id56,"player"],g.guild.tag(id56)+"提议同查"+SITE[site][0],600.0)
		if yes:
			w.pin=site
			s.navigation="wild"
			g.Social.add(g,row,"旅人愿意一同前往","pledged","player")
		else:
			s.folk[id56].rounds["passed575_"+site]=inquiry.rank(g,id56,site)
			g.Social.add(g,row,"旅人暂时没空，未成约","refused","player")
		g.guild.remember(g,id56,"field56","邀旅人查"+TITLE[site]+("，准备同行" if yes else "，对方另有打算"),"player")
		offer={}
		g.save_next=true
		app.show_page("")
		return true
	if id=="unpin56" or id.begins_with("track56_"):
		if app.page!="trails56": return true
		var k=id.trim_prefix("track56_")
		if id=="unpin56":
			w.pin=""
			if s.navigation=="wild": s.navigation="auto"
		elif k in KEYS:
			if w.trails[k].step==5: w.worn=k
			else:
				w.pin=k
				offer={}
				s.navigation="wild"
		g.save_next=true
		app.show_page("")
		return true
	if not id.begins_with("wild56_"): return false
	var k=app.page.trim_prefix("relic_")
	if k not in KEYS or not g.in_reach(aim(g,k)[1],2.5) or s.p.hp<=0: return true
	if not copy(g,app.page)[2].any(func(row):return row[1]==id): return true
	if k=="rill" and id in ["wild56_water","wild56_ice"]:
		app.show_page("")
		spring_spell(g,id=="wild56_ice")
		return true
	var before=s.duplicate(true)
	var op=id.trim_prefix("wild56_")
	var t=w.trails[k]
	var who=peer(g)
	var target=aim(g,k)[1]
	var cost=g.combat.cost(g,op) if op in g.combat.COST else (18 if op=="tide" else 0)
	if cost>0:
		if s.energy<cost or s.p.cast>0 or s.roll>0 or s.spell_cd>0 or (op=="tide" and s.sea.tide>s.clock):
			app.show_page("")
			app.toast("先歇一会儿，施术需要 %d 精力"%cost,"")
			return true
		s.energy-=cost
		s.recover_delay=1.0
		s.p.cast=.32
		if op=="tide": s.sea.tide=s.clock+(3 if s.done.has("sea_codex") else 4)
		if op in g.combat.COOL:
			s.spell_cd=g.combat.COOL[op]
			s.spell_total=s.spell_cd
		if op in g.s.skills: g.study.practice(g,"player",op)
	if op=="help":
		var actor=g.guild.actor(s,who)
		var focus_cost=18 if SKILL[k]=="tide" else g.combat.cost(g,SKILL[k],who)
		if actor.get("evade_end",0)>s.clock or actor.cast>0 or actor.get("focus31",100.0)<focus_cost or actor.get("spell_ready31",0)>s.clock or not g.clear(actor.pos,target) or actor.pos.distance_to(target)>6:
			app.show_page("")
			app.toast("等伙伴靠近并恢复专注","")
			return true
		actor.focus31=actor.get("focus31",100.0)-focus_cost
		actor.cast=.32
		actor.spell_ready31=s.clock+g.combat.COOL.get(SKILL[k],4.0)
		actor.recover32=s.clock+1.35
		g.study.practice(g,who,SKILL[k])
		t.aid=who
		g.guild.remember(g,who,"field56","替旅人解开"+SITE[k][t.step]+"的机关","player",1)
	var msg=""
	if op=="trace":
		g.currents.road.record(g,"player","scout","find_"+k)
		offer={}
		var pact=g.Social.page(g,"guide56/"+k)
		if pact and pact.state=="pledged" and s.clock<pact.until and who!="" and who==pact.ids[0] and g.guild.actor(s,who).pos.distance_to(target)<5:
			g.Social.outcome(g,pact,"kept","两人到场，拓下"+SITE[k][0])
			g.guild.remember(g,who,"field56","带旅人找到"+SITE[k][0],"player",1)
	if op in ["west","east","mid"] and (op!=["west","east","mid"][t.dial] or t.dial<2):
		if op==["west","east","mid"][t.dial]:
			t.dial+=1
			msg="第 %d 声，蜂蜡裂开了。"%t.dial
		else:
			t.dial=0
			msg="枝头没了回声。按环数从少到多重来。"
	else:
		t.step+=1
		t.dial=0
		msg=hint(g,k) if t.step!=3 else TALE[k][3]
		if t.step==3:
			var m=g.make_enemy("wild_"+k,g.map.safe(target+Vector2(3,-2)),k=="chime",405 if k=="rill" else 465)
			m.merge({"wild":k,"mark":target,"next_wave":s.clock+1.5,"pulse":0.0,"surge":false})
			m.cd=1.0
			s.monsters.append(m)
		if t.step==5:
			t.result=op
			w.worn=k
			if op=="share":
				t.shared=who
				g.currents.road.record(g,"player","aid","share")
				g.currents.road.record(g,who,"aid","share")
				var learned=g.study.study_hint(g,who,SKILL[k])
				g.guild.remember(g,who,"field56","和旅人共研"+TITLE[k]+("，抄下术理" if learned else "，校对已有术理"),"player",1)
				g.Social.credit(g,who,"research")
			else: g.study.study_hint(g,"player",SKILL[k])
			msg="佩上"+GIFT[k]+" · "+(g.guild.tag(who)+"与你共研，记下"+g.study.NAMES[SKILL[k]]+"术理" if op=="share" else PERK[k])
			g.record("gift56_"+k,TALE[k][4],who=="xia",target)
	var row=g.Social.start(g,"trail/"+k,"遗迹",["player"],TITLE[k]+" · "+TALE[k][0],1800.0)
	if op=="help": g.Social.add(g,row,g.guild.tag(who)+"施展"+g.study.NAMES[SKILL[k]],"",who)
	if op=="share": g.Social.add(g,row,g.guild.tag(who)+"收下旅人的拓本","",who)
	if t.step==5: g.Social.add(g,row,TALE[k][4],"resolved","player")
	elif op!="trace": g.Social.add(g,row,aim(g,k)[0]+" · "+msg,"","player")
	w.pin=k if t.step<5 else ""
	s.navigation="wild" if w.pin!="" else "auto"
	app.show_page("")
	if not g.save():
		g.s=before
		g.guild.refresh(g)
		app.toast("未能保存，机关已复原","")
		return true
	g.combat._effect(s,"snow" if k=="rill" else "gust" if k=="chime" else "bolt",target,.42)
	app.toast(msg,"success" if t.step==5 else "seal")
	return true

func fell(g,m):
	var k=m.wild
	var t=g.s.wild.trails[k]
	t.step=4
	var who=peer(g)
	var row=g.Social.page(g,"trail/"+k)
	var msg="击退"+NAME[k]+"，回到"+SITE[k][2]+"取信物"
	if who!="" and who in m.get("hits56",[]):
		g.guild.remember(g,who,"field56","同旅人击退"+NAME[k],"player",1)
		g.s.folk[who].xp+=1
		g.Social.add(g,row,g.guild.tag(who)+"参战，"+msg,"",who)
	else: g.Social.add(g,row,msg,"","player")
	g.notice.emit(msg,"success")
	g.save_next=true

# Three health segments. A new shell raises a two-beat tell. A matching
# counter breaks it early. Surviving both beats always works with basic gear.
const BREAK={"chime":"gale","rill":"finish","foam":"bolt"}
const WEAK={"chime":"风刃","rill":"第三剑","foam":"连雷"}

func counter_hint(m):
	var dodge={"chime":"靠内圈","rill":"退圈外","foam":"离开落点"}
	return dodge[m.wild]+" · "+WEAK[m.wild]+"破壳或等%d击"%m.shell57

func expose(g,m):
	m.shell57=0
	m.pulse=0.0
	m.next_wave=g.s.clock+4.2
	m.frozen=0.0
	g.combat._interrupt(m,1.55)
	g.combat._effect(g.s,"shatter",m.pos,.56)
	g.combat._label(g,m,"破壳 · 追击")
	g.sound.emit("ice")

func phase_hit(g,m,n,kind,caster):
	if m.get("shell57",0)>0:
		if m.pulse>0 and (kind==BREAK[m.wild] or (kind=="fire" and m.frozen>0)):
			expose(g,m)
		else: return 0
	elif m.pulse>0:
		if kind==BREAK[m.wild]:
			m.pulse=0.0
			g.combat._interrupt(m,.75)
			g.combat._label(g,m,"破势")
		else: n=maxi(1,roundi(n*.56))
	if caster in g.s.folk:
		if not m.has("hits56"): m.hits56=[]
		if caster not in m.hits56: m.hits56.append(caster)
	var phase=m.get("phase57",0)
	if phase>=2: return n
	var limit=ceili(m.max_hp*(.68 if phase==0 else .34))
	if m.hp-n>limit: return n
	m.phase57=phase+1
	m.shell57=2
	m.ally57=false
	m.next_wave=g.s.clock+.45
	m.pulse=0.0
	m.surge=m.phase57==2
	m.rush=0.0
	m.warn=0.0
	m.cd=1.0
	m.stagger=0.0
	g.combat._label(g,m,"换势 · "+WEAK[m.wild])
	g.save_next=true
	return maxi(0,m.hp-limit)

func brace(g,m,dt):
	if m.get("shell57",0)==0: return false
	if m.pulse<=0:
		if g.s.clock>=m.next_wave and g.near(m.pos,9) and g.clear(m.pos,g.s.p.pos):
			m.mark=g.s.p.pos if m.wild=="foam" else m.pos
			m.pulse=1.35
			g.sound.emit("alert")
			var who=peer(g)
			if who!="" and not m.ally57:
				var ally=g.guild.actor(g.s,who)
				if ally.hp>0 and ally.get("focus31",100)>=12 and g.clear(ally.pos,m.pos) and ally.pos.distance_to(m.pos)<8:
					ally.focus31=ally.get("focus31",100.0)-12
					ally.recover32=g.s.clock+1.35
					m.ally57=true
					g.combat._effect(g.s,"shell",ally.pos,.7)
					g.combat._label(g,ally,"掩护")
					g.s.p.protected_until=maxf(g.s.p.get("protected_until",0),g.s.clock+1.82)
		return true
	m.pulse=maxf(0,m.pulse-dt*.78)
	if m.pulse>0: return true
	g.combat._effect(g.s,"bolt" if m.wild=="foam" else "fault",m.mark,.45)
	for a in g.combat.boss.targets(g):
		var d=a.pos.distance_to(m.mark)
		if d<=radius(m.wild) and (m.wild!="chime" or d>=2.1) and g.clear(m.mark,a.pos):
			g.combat.harm(g,a,14 if m.phase57==1 else 18)
	m.shell57-=1
	if m.shell57==0: expose(g,m)
	else: m.next_wave=g.s.clock+.55
	return true

func wave(g,m,dt):
	if brace(g,m,dt): return
	var s=g.s
	var k=m.wild
	if m.hp*2<m.max_hp and not m.get("surge",false) and not m.has("phase57"):
		m.surge=true
		m.next_wave=s.clock
		g.combat._label(g,m,"急潮" if k=="foam" else "振翅" if k=="chime" else "裂霜")
	if m.pulse>0:
		if m.frozen>0:
			m.pulse=0.0
			g.combat._label(g,m,"封住")
			return
		m.pulse=maxf(0,m.pulse-dt)
		if m.pulse==0:
			g.combat._effect(s,"bolt" if k=="foam" else "fault",m.mark,.45)
			for a in g.combat.boss.targets(g):
				var d=a.pos.distance_to(m.mark)
				if d<=radius(k) and (k!="chime" or d>=2.1) and g.clear(m.mark,a.pos): g.combat.harm(g,a,20 if m.hp*2<m.max_hp else 15)
	elif s.clock>=m.next_wave and g.near(m.pos,8) and m.rush<=0 and m.frozen<=0 and g.clear(m.pos,s.p.pos):
		m.mark=s.p.pos if k=="foam" else m.pos
		m.pulse=1.35
		m.next_wave=s.clock+(3.8 if m.hp*2<m.max_hp else 5.6)
		m.warn=0.0
		m.cd=1.55
		g.sound.emit("alert")
		var who=peer(g)
		if who!="" and s.clock>=quiet: speak(g,g.guild.tag(who)+" · "+HINT[k][3])

func radius(k):
	return {"rill":3.2,"chime":6.1,"foam":2.5}[k]

func draw(land):
	var g=land.g
	var s=g.s
	var time=land.t
	if FIRST.focus(g): return
	for k in KEYS:
		var t=s.wild.trails[k]
		var point=pos[k][mini(2,t.step)]
		if not land.bounds.has_point(point): continue
		var at=point*16
		var c=Color(TONE[k])
		var ink=Color("112f43")
		land.draw_circle(at,18,Color(ink,.45))
		var r=16+sin(time*2)*2
		for i in 3:
			var angle=i*TAU/3+time*.4
			land.draw_arc(at,r,angle,angle+1.6,14,c,1.8)
		for j in (8 if t.step==5 else 4):
			var dir=Vector2.RIGHT.rotated(time*.7+j*2.4)
			var z=at+dir*(22+9*sin(time*1.4+j))
			var tail=dir.orthogonal()
			if k=="rill":
				land.draw_line(z,z+tail*5,c,2.8)
				land.draw_line(z-dir*2,z+dir*2,c,1.5)
			elif k=="chime":
				for side in [-1,1]: land.draw_circle(z+dir*side*(2+sin(time*12)),2,c)
			else:
				land.draw_circle(z,5,Color(c,.22))
				land.draw_circle(z,2,c)
		if t.step==5: continue
		if k=="chime" and t.step==1:
			for j in 3:
				var bell=at+Vector2([-25,25,0][j],-24)
				land.draw_line(bell-Vector2(0,12),bell,ink,2)
				land.draw_circle(bell,6,ink)
				land.draw_arc(bell,4,PI,TAU,10,c,3)
				land.draw_line(bell-Vector2(6,0),bell+Vector2(6,0),Color.WHITE if j<t.dial else c,2)
				for dot in j+1: land.draw_circle(bell+Vector2(0,9+dot*4),1.6,c)
		elif k=="rill":
			for side in [-1,1]:
				var edge=at+Vector2(10*side,0)
				land.draw_line(edge,edge+Vector2(5*side,-20),ink,4)
				for j in 4:
					var start=edge+Vector2(j*side,-5*j)
					land.draw_line(start,start+Vector2(5*side,-4),Color.WHITE if t.wet else c,2)
		if k=="foam" and t.step==1: land.draw_arc(at,25,0,TAU,32,c if low(s) else Color("468fc6"),3)
		var lift=at-Vector2(0,8+sin(time*2)*2)
		var shape=PackedVector2Array([lift+Vector2(0,-16),lift+Vector2(8,-4),lift+Vector2(0,7),lift+Vector2(-8,-4)])
		land.draw_colored_polygon(shape,ink)
		shape.append(shape[0])
		land.draw_polyline(shape,c,2)
		land.draw_circle(lift-Vector2(0,4),3,c)
	for m in s.monsters:
		if m.hp<=0 or not m.has("wild") or not land.bounds.has_point(m.pos): continue
		var k=m.wild
		var tint=Color(TONE[k])
		var at=m.pos*16
		for side in [-1,1]:
			var tip=at+Vector2(side*(12+4*sin(time*7)),-18+sin(time*5)*5)
			land.draw_colored_polygon(PackedVector2Array([at,tip,at+Vector2(side*9,-2)]),tint)
		if m.get("shell57",0)>0:
			land.draw_arc(at,19,0,TAU,32,Color("ffdc88"),2.5)
			for j in m.shell57: land.draw_circle(at+Vector2(-4+j*8,-22),2.4,Color("ffe49a"))
		if m.pulse<=0: continue
		var z=m.mark*16
		var r=16*radius(k)
		var inner=33.6 if k=="chime" else 0.0
		var danger=Color("ff6551")
		land.draw_arc(z,(inner+r)/2,0,TAU,64,Color(danger,.27),r-inner)
		land.draw_arc(z,r,0,TAU,64,danger,2)
		if inner>0: land.draw_arc(z,inner,0,TAU,40,Color("9bf8d1"),2)
		land.draw_arc(z,r,-PI/2,TAU*(1-m.pulse/1.35)-PI/2,48,Color.WHITE,2)
