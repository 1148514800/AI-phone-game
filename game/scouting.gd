extends RefCounted
# A field plan carries a site/enemy ID. Facts are recorded only at contact.
var next_look=0.0
var last_offer=""
var offer_until=0.0
var last_phrase=""
var speech_until=0.0
var last_covered=""

func speak(g,phrase,seconds=3.6):
	last_phrase=phrase
	speech_until=g.s.clock+seconds

func seen(g,keys):
	var s=g.s
	var best=""
	var radius=8.6
	for key in keys:
		if s.done.has(key): continue
		var pos=g.Valley.POINTS[key][0]
		var d=s.x.pos.distance_to(pos)
		if d<radius and g.clear(s.x.pos,pos):
			radius=d
			best=key
	return best

func sense(g):
	var s=g.s
	var foe=g.enemy(s.x.pos,6.8)
	var scout=seen(g,["pipe","note","view"])
	var supplies=seen(g,["berry","cache"])
	return {"goal":g.partner_goal(),"scout_target":scout,"gather_target":supplies,"cover_target":foe.id if foe!=null else "",
		"scene":g.map.area(s.x.pos),"ally_hp":s.x.hp,"player_hp":s.p.hp if g.together(8) else -1,
		"food":s.food,"distance_to_player":snappedf(s.x.pos.distance_to(s.p.pos),0.1),
		"opponent":g.guild.enemy_name(foe) if foe!=null else "无",
		"valve_near":g.can_assist(),"priority":"低补给时先搜集，守约优先；希望亲眼找到泉水变少的证据。",
		"unresolved_retreat":s.retreat_dispute,"last_observation":s.task_id}

func begin(g,action):
	var s=g.s
	var data=sense(g)
	s.readings.clear()
	s.task_id=data.get(action+"_target","")
	s.task_time=0.0
	s.task_start=s.clock
	s.ai_cool=s.clock+9.0
	s.mode=action
	if action=="scout": speak(g,"等一下，我去看"+g.Valley.POINTS[s.task_id][1]+"。")
	if action=="gather": speak(g,"那边有吃的，我替你拿。")
	if action=="cover":
		var m=g.by_id(s.task_id)
		var phrase="我打断它，你从侧面上！"
		if s.p.hp<=s.limit: phrase="我来拦它，快吃点东西！"
		elif m.thorn: phrase="小心飞刺，我先封住它。"
		elif m.get("elite",false): phrase="别站在它脚下，冲完还会震地！"
		if s.clock>speech_until: speak(g,phrase,2.2)
	if action=="assist": speak(g,"我来摇绞盘，你拦住它！")

func finish(g):
	var s=g.s
	s.readings.clear()
	s.mode="follow"
	s.task_id=""
	s.task_time=0.0
	s.plan+=1
	s.ai_cool=maxf(s.get("decline_until",0.0),s.clock+1.5)

func think(g):
	var s=g.s
	if s.mode!="follow" or not g.together(7.8) or s.p.hp<=0 or next_look>s.clock: return
	next_look=s.clock+0.33
	if g.council.blocked(g,"xia") or s.ai_cool>s.clock or g.brain_busy or s.lever!="": return
	var data=sense(g)
	var intent=""
	var reason=""
	if data.valve_near:
		intent="assist"
		reason="发现能升起浮桥的绞盘，决定谁去操作。"
	elif data.cover_target!="" and data.cover_target!=last_covered and s.p.pos.y<109 and s.x.hp>22 and (s.p.hp<64 or s.x.pos.distance_to(s.p.pos)<3.0):
		intent="cover"
		reason="有敌人靠近，选择如何保护旅人。"
	elif data.gather_target!="" and s.food<=2:
		intent="gather"
		reason="附近有补给，考虑是否采集。"
	elif data.scout_target!="":
		intent="scout"
		reason="附近有未调查的水路证据，请按你的目标决定是否亲自去查。"
	if intent=="":
		if s.clock>speech_until:
			var site=seen(g,["storm","wind","plume"])
			if site!="" and not s.tips.has("point"+site):
				s.tips["point"+site]=true
				speak(g,{"storm":"河岸上有雷光，去开箱看看！","wind":"嘘，风声是从林子里传来的。","plume":"那头兽背上有霜，别硬接。"}[site])
		return
	var offer=intent+data.get(intent+"_target","valve")
	if offer!=last_offer or s.clock>=offer_until:
		last_offer=offer
		offer_until=s.clock+30.0
		g.decision.emit(reason)
		if g.brain_busy: return
	if intent=="cover": last_covered=data.cover_target
	g.order(intent)

func work(g,dt):
	var s=g.s
	var x=s.x
	var key=s.task_id
	if s.mode=="cover":
		var foe=g.by_id(key)
		if foe==null or foe.hp<=0 or not g.together(8) or s.clock-s.task_start>4:
			finish(g)
			return false
		if x.pos.distance_to(foe.pos)>4.6 or not g.clear(x.pos,foe.pos):
			g.move(x,g.map.step_to(x.pos,foe.pos),4.6*dt)
		elif x.cd<=0:
			x.look=x.pos.direction_to(foe.pos)
			x.cast=0.38
			x.cd=1.6
			var pos=foe.pos
			if not foe.get("elite",false) or g.combat.boss.open(foe):
				foe.stagger=0.55
				foe.rush=0.0
				foe.warn=0.0
			g.fx.append([pos,0.36,"ice",x.pos])
			g.sound.emit("ice")
			g.combat.harm(g,foe,16+mini(6,maxi(0,s.trust)),false)
			g.record("cover","夏芒用冰针掩护了我",true,pos)
			last_covered=key
			finish(g)
		return true
	if s.mode not in ["scout","gather"]: return false
	if not g.Valley.POINTS.has(key) or s.done.has(key):
		finish(g)
		return false
	var site=g.Valley.POINTS[key][0]
	var carrying=s.readings.has(key)
	var dest=s.p.pos if carrying else site
	if x.pos.distance_to(s.p.pos)>12 or s.clock-s.task_start>14 or x.hp<18:
		speak(g,"先回来护着你，稍后再查。")
		finish(g)
		return false
	var danger=g.enemy(x.pos,1.7)
	if danger!=null and not carrying:
		g.slash(x,false)
		if x.hp<=s.limit:
			speak(g,"这边太险，先会合！")
			finish(g)
		return true
	if x.pos.distance_to(dest)>(2.8 if carrying else 1.25) or not g.clear(x.pos,dest):
		g.move(x,g.map.step_to(x.pos,dest),4.8*dt)
		return true
	if not carrying:
		x.look=x.pos.direction_to(dest)
		x.cast=0.18
		s.task_time+=dt
		if s.task_time<0.65: return true
		s.readings[key]=x.pos
		speak(g,"有发现！我带回来。",1.6)
		return true
	var prev=s.duplicate(true)
	var origin=s.readings[key]
	var gathered=s.mode=="gather"
	var report={"pipe":"夏芒查到铜管里没有回水","note":"夏芒找到回水闸卡住的记录","view":"夏芒确认冷雾来自种园","cache":"夏芒带回两份干粮","berry":"夏芒带回两份山莓"}
	var tracing=key=="pipe" and preload("res://first_path.gd").focus(g) and not s.first.has("rubbing")
	if tracing: report.pipe="夏芒指给你看铜管上的鱼纹"
	if gathered: s.food+=2
	else: s.trust+=1
	s.readings.erase(key)
	finish(g)
	if g.commit(prev,key,report[key],true,origin):
		speak(g,"听听管壁。和井边的声音一样吗？" if tracing else {"pipe":"管子是干的。去北边看水尺。","note":"闸卡住了！再看一眼水尺就能确定。","view":"原来不是整座山都下雪。","cache":"留一份给回程吧。","berry":"尝尝？这回不酸。"}[key])
	else:
		finish(g)
		g.s.ai_cool=g.s.clock+30
	return true
