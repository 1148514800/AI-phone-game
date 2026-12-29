extends "res://travel.gd"
const Valley=preload("res://valley.gd")
var map=Valley.new()
const Actions=preload("res://world_actions.gd")
const Social=preload("res://social55.gd")
const Agent=preload("res://agent53.gd")
const People=preload("res://people.gd")
var sea=preload("res://sea.gd").new()
var echo=preload("res://echo.gd").new()
var study=preload("res://study.gd").new()
var reach=preload("res://reach.gd").new()
var combat=preload("res://combat.gd").new()
var scout=preload("res://scouting.gd").new()
var stride=0.0
var brain_busy=false
var fighter=""
var danger=false
var check_danger=0.0
var chapter=preload("res://chapter.gd").new()
var radio=preload("res://road_call.gd").new()
var council=preload("res://council.gd").new()
var guild=preload("res://guild.gd").new()
var supply=preload("res://supply.gd").new()
var society=preload("res://society.gd").new()
var tales=preload("res://tales.gd").new()
var band=preload("res://band.gd").new()
var party=preload("res://party.gd").new()
var wild=preload("res://relics56.gd").new()
var currents=preload("res://currents58.gd").new()
var plan_request:Callable

func meet(share: bool,limit: int):
	if not guild.can_pact(self): return false
	return super.meet(share,limit)

func cancel_solo():
	guild.reset_xia(self)

func remember_turn(id,line,say,origin):
	radio.remember(id,line,say,origin)

func plan_context(id,kind="plan",message=""):
	return council.detail(self,id,kind,message)

func accept_plan(id,action,say,source,kind="plan"):
	return council.apply(self,id,action,say,source,kind)

const NESTS=[Vector2(28,90),Vector2(57,56),Vector2(51,26)]
const NAMES=["溪谷","松风台","雪线"]
var fx=[]
signal panel(id)
signal sound(id)
signal decision(prompt)

var voyages=preload("res://voyages512.gd").new()

func _init(path="user://journey"):
	super(path)
	map.refresh(s)
	if s.monsters.is_empty():
		for spec in Valley.ENEMIES:
			s.monsters.append(make_enemy("ore%d"%s.monsters.size(),Vector2(spec[0],spec[1]),bool(spec[2])))
	if not s.story11:
		s.story11=true
		if not s.sample and not s.paid and s.p.pos.y>=106:
			var gate=make_enemy("gate",Vector2(39,111),false,48)
			gate.starter=true
			s.monsters.append(gate)
		s.monsters.append(make_enemy("watcher",Vector2(61,18),false,145,true))
		for ally in [s.p,s.x]:
			if not map.open(ally.pos): ally.pos=map.safe(ally.pos)
	for m in s.monsters:
		if not m.has("max_hp"): m.max_hp=52 if m.thorn else 70
	s.merge({"task_start":s.clock,"navigation":"auto","meal_cd":0.0,"recover_delay":0.0,"camp_stock":2})
	reach.setup(self)
	chapter.setup(self)
	guild.setup(self)
	study.setup(self)
	council.setup(self)
	tales.setup(self)
	supply.setup(self)
	echo.setup(self)
	society.setup(self)
	council.vocation.setup(self)
	sea.setup(self)
	People.setup(self)
	Agent.init(self)
	Social.setup(self)
	wild.setup(self)
	currents.setup(self)
	voyages.setup(self)
	guild.refresh(self)

func make_enemy(id,pos,thorn,hp=0,elite=false):
	var at=map.safe(pos) if not map.open(pos) else pos
	var mob=body(at,hp if hp>0 else (52 if thorn else 70))
	mob.merge({"thorn":thorn,"home":at,"wet":0.0,"frozen":0.0,"guard":0.0,"elite":elite,
		"warn":0.0,"rush":0.0,"aim":Vector2.DOWN,"id":id,"max_hp":mob.hp})
	if elite: combat.boss.prepare(mob)
	return mob

func by_id(id):
	for m in s.monsters:
		if m.id==id: return m
	return null

func target():
	return preload("res://atlas.gd").target(self)

func story_target():
	if s.p.pos.x>=80 or s.p.pos.x>=56 and s.p.pos.y>=108: return ["回折枝驿寻山泉",DESK]
	var trail=chapter.target(self)
	if trail!=null: return trail
	var p=s.p.pos
	if s.paid:
		if s.upgrade=="": return ["回柜台研习魔法",DESK]
		return ["回驿站整理补给" if s.hunt_state!="" else "柜台有新悬赏",DESK]
	if s.sample: return ["带霜晶回驿站",DESK]
	if p.y>115 and not (s.folk.xia.mission=="decline" and s.clock<s.folk.xia.at) and near(s.x.pos,9) and party.id(self)=="" and not tales.held(self,"xia") and not tales.member(self,"player") and not s.get("solo") and s.expedition==0: return ["靠近橙衣的夏芒",s.x.pos]
	if p.y>=106:
		var gate=by_id("gate")
		if gate!=null and gate.hp>0 and p.y>=109 and near(gate.pos,10): return ["火球击退北门兽",gate.pos]
		if s.ice.has(0): return ["沿冰桥向北",Vector2(39,101)]
		if p.x>30: return ["向北过溪",Vector2(39,106)]
		return ["走西边木桥",Vector2(22,101)]
	if not s.done.has("storm") and p.y>=93 and p.x>28:
		return ["打开雷纹宝箱",Valley.POINTS.storm[0]]
	if not (s.done.has("pipe") or s.done.has("note")):
		if p.y<75 or p.x<26: return ["查找维护簿",Valley.POINTS.note[0]]
		return ["查明断水原因",Valley.POINTS.pipe[0]]
	if p.y>=75:
		if p.x>46 and not s.done.has("valve"): return ["转绞盘升桥",Valley.POINTS.valve[0]]
		if p.x>25 and p.x<=46 and not s.ice.has(1): return ["在浅槽造冰桥",Vector2(36,75)]
		return ["过河去北岸",Vector2(54 if p.x>46 else (13 if p.x<26 else 36),69)]
	if not pressure_safe() and p.y<=30 and s.get("locked",false):
		return ["冻住泄压槽",Valley.POINTS.vent[0]]
	return ["取回水尺上的霜晶",Valley.POINTS.frost[0]]

func in_reach(pos,distance):
	return near(pos,distance) and clear(s.p.pos,pos)

func ore():
	return s.pack.size()-int("frost" in s.pack)

func forge():
	if not at_desk() or s.power>=3 or ore()<2: return false
	var before=s.duplicate(true)
	var count=0
	for id in s.pack.duplicate():
		if id=="frost": continue
		s.pack.erase(id)
		count+=1
		if count==2: break
	s.power+=1
	return commit(before,"forge%d"%s.power,"刻印 +%d · 剑与魔法变强了"%s.power,together())

func bounty():
	if not s.paid or not at_desk() or s.hunt_state=="active": return false
	var before=s.duplicate(true)
	close_trip()
	if s.hunt_state=="won":
		s.hunt_state=""
		s.pack.append("bounty%d"%s.hunt)
		s.food+=1
		s.plan+=1
		return commit(before,"reward%d"%s.hunt,"悬赏兑现 · 矿石和干粮各一份",together())
	s.navigation="auto"
	s.hunt+=1
	var slot=(s.hunt-1)%3
	s.hunt_target="chief%d"%s.hunt
	s.hunt_state="active"
	s.plan+=1
	s.monsters=s.monsters.filter(func(m): return not m.id.begins_with("chief") or m.hp>0)
	var mob=make_enemy(s.hunt_target,NESTS[slot],slot==1,145+mini(5,s.hunt)*10,true)
	s.monsters.append(mob)
	return commit(before,"hunt%d"%s.hunt,"接下悬赏 · 追击"+NAMES[slot]+"兽王",together())

var chest_review=false
func unseal(key):
	if not key in Valley.CHESTS or s.done.has(key) or not in_reach(Valley.POINTS[key][0],2.4): return
	if key=="plume" and by_id("watcher").hp>0:
		notice.emit("先击倒戴金冠的守卫","alert")
		return
	var prev=s.duplicate(true)
	chest_review=(key=="storm" and "bolt" in s.skills) or (key=="wind" and "gale" in s.skills)
	match key:
		"storm":
			study.learn(self,"player","bolt")
		"wind":
			study.learn(self,"player","gale")
		"plume": s.field_kit=true
	var msg={"storm":"学会连雷 · 近敌之间跳跃","wind":"学会风刃 · 贯穿敌群，吹散飞刺","plume":"佩戴霜羽 · 闪避耗能减半，冷却缩短"}
	if chest_review: msg[key]="已学过 · 宝箱里还有施法提示"
	if commit(prev,key,msg[key],together()):
		panel.emit(key)

func on_kill(m,is_player,caster=""):
	if m.id==voyages.FOE:
		save_next=true
		return
	if m.has("wild"): return wild.fell(self,m)
	if m.id=="nightglass":
		m.glass_warn=0.0
		record("nightglass","击退镜魇，逆水镜露出了鳞片",together(),m.pos)
		notice.emit("镜魇散去 · 回到逆水镜取鳞片","moon")
		save_next=true
		return
	if tales.fell(self,m,"player" if is_player else (fighter if fighter!="" else caster)): return
	if fighter!="":
		var f=s.folk[fighter]
		f.xp+=1
		f.bag.append(m.id)
		guild.remember(self,fighter,"battle","击退"+guild.enemy_name(m)+"，获得矿石","",0,"亲历",m.pos)
		save_next=true
		return
	if not s.loot.has(m.id) and not m.id in s.pack: s.loot[m.id]=map.safe(m.pos)
	var who=caster if caster in guild.IDS else party.id(self)
	if not is_player and who!="":
		var foe=combat.boss.title(m) if m.get("elite",false) else guild.enemy_name(m)
		record("guard",guild.tag(who)+"击退了"+foe,who=="xia",m.pos)
		guild.remember(self,who,"battle","与旅人击退"+foe,"player",0,"亲历",m.pos)
	if m.id==s.hunt_target and s.hunt_state=="active":
		s.hunt_state="won"
		record("won%d"%s.hunt,"击退兽王，回驿领赏",together(),m.pos)
		notice.emit("悬赏完成 · 回柜台领赏","success")
	elif m.id=="gate":
		record("first","北门的兽倒下了",together(),m.pos)
		notice.emit("走近捡矿石，两块可在柜台强化","collect")
		if s.joined: scout.speak(self,"河对岸有光，我想去看看。")
	elif m.id=="deep_bell":
		notice.emit("守钟兽已倒下 · 去敲响沉钟","success")
	elif m.id=="spectrum":
		notice.emit("折光兽已碎裂 · 可去晴岩封龛取甲","success")
	elif m.id=="watcher":
		notice.emit("霜羽宝箱的封印解开了！","success")
	else: sound.emit("collect")
	save_next=true

func near(pos,d):
	return s.p.pos.distance_to(pos)<=d

func local_answer(message):
	# Only unambiguous, affirmative commands can order the companion offline.
	var line=message.strip_edges().trim_suffix("。").trim_suffix("！").trim_prefix("请")
	var phrases={"跟我走":"follow","跟上":"follow","回来":"follow","守住这里":"hold","守在这里":"hold","原地守位":"hold",
		"帮我开绞盘":"assist","开绞盘":"assist","你先回驿站":"retreat","你先撤":"retreat","去调查":"scout","去采集":"gather","掩护我":"cover"}
	if phrases.has(line):
		if order(phrases[line]): return "好，我现在就去。"
		return "现在够不到目标，再走近些吧。"
	if s.conflict!="": return "署名的事，我还记着。下回把我的名字也写上吧。"
	if s.retreat_dispute: return "上次伤得太重，这次早些回去吧。"
	if s.x.hp<30: return "我快撑不住了，回驿再整备吧。"
	if s.paid or s.sample: return partner_goal()
	if s.events.any(func(e):return e.id=="pipe" and e.xia): return "铜管是干的，得去水尺旁验证。"
	return "我想亲眼看看水管里的水去了哪儿。"

func can_assist():
	var valve=Valley.POINTS.valve[0]
	return not s.done.has("valve") and s.lever!="p" and together(8) and in_reach(valve,8.5) and s.x.pos.distance_to(valve)<=9 and clear(s.x.pos,valve)

func perception():
	return scout.sense(self)

func partner_goal():
	if s.hunt_state=="active": return "去"+NAMES[(s.hunt-1)%3]+"找到兽王，别让它冲到你身边。"
	if s.hunt_state=="won": return "一起回驿站领赏吧。"
	if s.paid: return "我想再接一份悬赏，试试我们的新招。"
	if s.sample: return "把霜晶带回驿站，记得咱们的约定。"
	return "查清山泉减水的原因，亲自查证，遵守署名约定。"

func allowed():
	var actions=["decline"]
	if s.joined and s.x.hp>0:
		if s.p.hp<=0:
			if s.food>0 and together(6): actions.append("rescue")
			return actions
		if council.blocked(self,"xia"): return actions
		actions.append_array(["hold","follow","retreat"])
		if can_assist(): actions.append("assist")
		if together(8):
			var data=perception()
			for key in ["scout","gather","cover"]:
				if data[key+"_target"]!="": actions.append(key)
	return actions

func order(action):
	if action=="decline" or not action in allowed(): return false
	s.folk.xia.agenda+=1
	s.plan+=1
	if s.lever!="p":
		s.channel=0.0
		s.lever=""
	scout.begin(self,action)
	if action in ["follow","hold","retreat","rescue"]:
		notice.emit({"hold":"夏芒就地守卫","follow":"夏芒前来会合","retreat":"夏芒先行返驿","rescue":"夏芒赶来救援"}[action],"click")
	return true

func leave():
	if s.sample and not s.paid: return
	if not at_desk() or not together(4): return
	var prev=s.duplicate(true)
	close_trip()
	s.readings.clear()
	s.task_id=""
	if s.lever=="x": s.lever=""
	s.joined=false
	s.mode="home"
	s.plan+=1
	s.expedition+=1
	commit(prev,"leave%d"%s.expedition,"与夏芒分开行动",true)
	guild.reset_xia(self)

func nearby():
	var list=[]
	for k in Valley.POINTS:
		if k in Valley.CHESTS and s.done.has(k): continue
		if in_reach(Valley.POINTS[k][0],2.4): list.append([k,Valley.POINTS[k][1],Valley.POINTS[k][0]])
	if ((not s.joined and s.x.hp>0) or (s.x.hp<=0 and party.allied(self,"xia"))) and in_reach(s.x.pos,2.4):
		list.append(["xia","救援夏芒" if s.x.hp<=0 else "夏芒",s.x.pos])
	for k in s.loot:
		if in_reach(s.loot[k],1.8): list.append([k,"拾取矿石",s.loot[k]])
	guild.nearby(self,list)
	reach.nearby(self,list)
	study.nearby(self,list)
	society.nearby(self,list)
	echo.nearby(self,list)
	sea.nearby(self,list)
	wild.nearby(self,list)
	currents.nearby(self,list)
	voyages.nearby(self,list)
	var who=party.id(self)
	var aid_key=""
	if who!="" and party.member(self).hp<=0:
		aid_key="xia" if who=="xia" else "folk_"+who
	if tales.member(self,"player"):
		for id in s.saga.team.ids:
			if guild.actor(s,id).hp<=0 and in_reach(guild.actor(s,id).pos,2.4): aid_key="xia" if id=="xia" else "folk_"+id
	list.sort_custom(func(a,b):
		if a[0]==aid_key or b[0]==aid_key: return a[0]!=b[0] and a[0]==aid_key
		var excess=site_weight(a[0])
		var other=site_weight(b[0])
		return a[2].distance_to(s.p.pos)+excess<b[2].distance_to(s.p.pos)+other)
	return list

func site_weight(key):
	if key.begins_with("voyage_"): return -2.5
	if key.begins_with("audit_"): return -2.0
	if key=="current58": return -5.0 if s.navigation=="current" else 0.2
	if key.begins_with("relic_"): return -3.5
	if key.begins_with("sea_talk"):
		var index=int(key.trim_prefix("sea_talk"))
		if index>=0 and index<s.sea.crew.size() and Agent.invitation(self,s.sea.crew[index]): return -6.0
		return 2.3
	if key.begins_with("sea_") and s.navigation=="sea": return -1.5
	if key.begins_with("echo_") and s.navigation=="echo" and key=="echo_"+s.echo.pin: return -3.0
	if key=="freight": return -3.5
	if key.begins_with("folk_"): return 2.5
	if key.begins_with("rune_"):
		return -3.0 if s.navigation=="study" and s.study.pin==key.trim_prefix("rune_") else 0.45
	return 0.0

func interact(key):
	if s.p.hp<=0 or not nearby().any(func(a):return a[0]==key): return
	if key.begins_with("audit_"):
		currents.lab.active=key.trim_prefix("audit_")
		panel.emit("research59")
		return
	if key.begins_with("voyage_") or key.begins_with("post_") or key=="current58" or key.begins_with("relic_") or key.begins_with("sea_"):
		panel.emit(key)
		return
	if key=="freight": return society.command(self,"handoff")
	if key.begins_with("rune_") or key.begins_with("echo_"):
		panel.emit(key)
		return
	if key.begins_with("far_") or key.begins_with("herb_"): return reach.interact(self,key)
	if key.begins_with("garden_"): return chapter.interact(self,key)
	if key.begins_with("folk_"):
		var who=key.trim_prefix("folk_")
		if party.allied(self,who) and guild.actor(s,who).hp<=0: return party.aid(self,who)
		panel.emit(key)
		return
	if key.begins_with("guild_"): return guild.collect(self,key)
	if key in Valley.CHESTS: return unseal(key)
	if key in s.loot:
		var before=s.duplicate(true)
		s.pack.append(key)
		s.loot.erase(key)
		record("recover","拾得矿石",together())
		commit(before,"","矿石 +1 · 够强化了，回柜台试试！" if ore()==2 and s.power<3 else "矿石 +1")
		return
	match key:
		"xia":
			if s.x.hp>0: panel.emit("invite" if guild.can_pact(self) and s.folk.xia.jobs.is_empty() else "folk_xia")
			else: return party.aid(self,"xia")
		"desk": panel.emit("desk")
		"well","camp","spring","leak":
			if key=="camp" and enemy(s.p.pos,7)!=null: return tell("先把敌人引开再休息","")
			var before=s.duplicate(true)
			s.water=3
			var msg="水囊已满 · 泉水不恢复生命"
			if key=="well":
				replenish()
				msg="驿站休整 · 生命、精力和干粮已补充"
			if key=="camp":
				s.energy=100.0
				s.recover_delay=0.0
				s.p.hp=maxi(s.p.hp,62)
				party.rest(self,true)
				msg="火塘休整 · 恢复精力，生命至少 62"
				if s.food<2 and s.camp_stock>0:
					s.food+=1
					s.camp_stock-=1
					msg+=" · 干粮 +1"
			commit(before,"",msg)
		"cache","berry","pipe","note","view":
			if not s.done.has(key):
				var before=s.duplicate(true)
				s.readings.erase(key)
				if key in ["cache","berry"]: s.food+=2
				if key in ["pipe","note"] and together(): s.trust+=1
				if not commit(before,key,{"pipe":"铜管锈痕沿着鱼头朝下" if s.get("first",{}).get("active",false) and not s.first.has("rubbing") else "铜管锈痕朝下，回水却停了","note":"维护簿记着制冷取水与回水闸故障","view":"从高台看见白雪只落在育种庭一带","cache":"拾得两份干粮","berry":"采到两份山莓"}[key],together()): return
			panel.emit(key)
		"valve":
			if s.done.has(key): notice.emit("东边的浮桥已升起","")
			else: panel.emit("valve")
		"frost":
			if s.sample: panel.emit("result")
			elif not (s.done.has("pipe") or s.done.has("note")): panel.emit("missing")
			elif not pressure_safe():
				s.locked=true
				panel.emit("pressure")
			else: panel.emit("frost")
		_: panel.emit(key)

func pressure_safe():
	if s.get("vent_time",0.0)>0: return true
	if s.done.has("pipe") and s.done.has("note"): return true
	for m in s.monsters:
		if m.hp>0 and m.home.distance_to(Valley.POINTS.frost[0])<10: return false
	return true

func sample():
	if s.sample or not pressure_safe() or not in_reach(Valley.POINTS.frost[0],2.4) or not (s.done.has("pipe") or s.done.has("note")): return
	var before=s.duplicate(true)
	s.sample=true
	s.pack.append("frost")
	s.plan+=1
	s.route="霜结泄压" if s.get("vent_time",0.0)>0 else ("对照刻度" if s.done.has("pipe") and s.done.has("note") else "清场取样")
	s.vent_time=0.0
	if s.done.has("pipe") and s.done.has("note"):
		s.food+=1
		if together(): s.trust+=1
	if commit(before,"sample",s.route+"，取下霜晶，证实回水停滞",together()): panel.emit("result")

func retreat(dead):
	echo.until=0.0
	var shipment=society.assignment(self,"player")
	if shipment and shipment.stage=="carry":
		supply.cancel(self,shipment.id)
		society.unpin(self,shipment.id)
		society.refresh(self)
		society.entry(self,"撤回驿站 · 货物退运，未付运费")
	if tales.member(self,"player"): tales.abandon(self)
	guild.watch=""
	party.rescue_start=-1.0
	if s.market.team!="":
		var who=s.market.team
		guild.fail(self,who,"随旅人失利返驿" if dead else "随旅人撤回驿站")
		var a=guild.actor(s,who)
		a.merge(body(map.safe(guild.PEOPLE[who][5]),party.max_hp(who)),true)
	var origin=s.p.pos
	if dead:
		for k in s.pack.duplicate():
			if k!="frost":
				s.loot[k]=map.safe(s.p.pos)
				s.pack.erase(k)
	if s.joined: s.folk.xia.agenda+=1
	var msg="全队失利，普通矿石留在原地" if dead else "撤回驿站，保留随身物品"
	close_trip(dead)
	s.p=body(HOME,100)
	if s.joined:
		s.x=body(CAMP,82)
		s.mode="follow"
	s.plan+=1
	s.roll=0.0
	s.shots.clear()
	s.missiles.clear()
	s.effects.clear()
	fx.clear()
	s.task_id=""
	s.ai_cool=s.clock+2
	s.readings.clear()
	s.task_time=0.0
	replenish()
	s.lever=""
	s.channel=0.0
	s.warned=false
	s.answered=false
	record("return",msg,s.joined,origin)
	# Respawn must stay available even on storage failure.
	if not save():
		notice.emit("已回驿，写入失败。请检查存储空间并重试。","")
	else: notice.emit(msg,"heal")
	if dead: panel.emit("lost")

func move(a,dir,dist):
	var old=a.pos
	var offset=dir.limit_length()*dist
	for d in [Vector2(offset.x,0),Vector2(0,offset.y)]:
		if d==Vector2.ZERO: continue
		var edge=a.pos+d+d.normalized()*0.14
		# A long catch-up step plus the actor radius can skip a one-cell
		# wall. Keep axis sliding, checking the whole segment in that case.
		if dist>=0.86:
			if not map.visible(a.pos,edge): continue
		elif not map.open(edge): continue
		a.pos+=d
	a.walk=old.distance_to(a.pos)>0.0001
	if a.walk and a.swing<=0: a.look=dir
	return a.walk

func enemy(at,d,wet=false):
	var closest=null
	for m in s.monsters:
		if m.hp<=0 or (wet and (m.wet<=0 or m.guard>0)): continue
		var dist=m.pos.distance_to(at)
		if dist<d and clear(at,m.pos):
			closest=m
			d=dist
	return closest

func clear(a,b):
	return map.visible(a,b)

func slash(a,is_player):
	combat.slash(self,a,is_player)

func harm(a,n):
	combat.harm(self,a,n)

func spell(id):
	return combat.cast(self,id)

func ford_index():
	for i in 3:
		var d=(s.p.pos-Valley.FORDS[i]).abs()
		if d.x>3.5 or d.y>5.2: continue
		var offset=[2.5,3,2][i]
		var bank=Valley.FORDS[i]+Vector2.DOWN*signf(s.p.pos.y-Valley.FORDS[i].y)*offset
		if map.spans.get(Vector2i(s.p.pos.round()))==i or clear(s.p.pos,bank): return i
	return -1

func tell(text,sfx):
	notice.emit(text,sfx)
	return false

func cast(ice):
	if s.p.hp<=0 or s.p.cast>0: return
	if wild.at_spring(self):
		wild.spring_spell(self,ice)
		return
	if s.energy<14: return tell("引水和霜结各需 14 精力","")
	var i=ford_index()
	var vent=in_reach(Valley.POINTS.vent[0],3.5) and not s.sample and s.get("vent_time",0.0)<=0
	var source=i>=0 or vent
	for id in Valley.SPRINGS:
		if in_reach(Valley.POINTS[id][0],4): source=true
	if not ice and s.water<1 and not source: return tell("水囊空了，靠近浅槽或泉眼引水","")
	var m=enemy(s.p.pos,7 if s.upgrade=="water" else 5,ice)
	var pos
	if vent and (not ice or s.get("primed",false) or m==null):
		pos=Valley.POINTS.vent[0]
		if ice:
			if not s.get("primed",false): return tell("先将泉水引入泄压槽","")
			s.vent_time=16.0
			s.primed=false
			notice.emit("泄压槽已冻住，快去东北的水尺！","")
		else:
			s.primed=true
			notice.emit("泄压槽蓄满了，点雪花霜结","")
	elif i>=0 and not s.ice.has(i):
		if ice and not s.trough.has(i): return tell("浅槽还干着，先引水","")
		pos=Valley.FORDS[i]
		if ice:
			s.ice[i]=18.0 if s.upgrade=="ice" or (i==0 and preload("res://first_path.gd").active(self)) else 12.0
			map.refresh(s)
			notice.emit("冰桥成形 · 沿亮蓝冰面通过","")
		else:
			s.trough[i]=true
			notice.emit("浅槽蓄满，霜结可造冰桥","")
	elif m!=null:
		pos=m.pos
		if ice:
			m.frozen=(2.4 if s.upgrade=="ice" else 1.6)+(0.85 if "bud" in s.market.pocket else 0.0)
			m.guard=m.frozen+3.0
			m.warn=0.0
			m.rush=0.0
			m.wet=0.0
		else: m.wet=6.0
	elif source and not ice:
		s.water=3
		return tell("已从水源装满水囊","collect")
	else: return tell("先湿润敌人或浅槽，解冻后有短暂保护" if ice else "靠近浅槽或敌人引水","")
	if not ice and not source: s.water-=1
	s.energy-=14.0
	s.recover_delay=1.0
	s.p.cast=0.32
	s.p.look=s.p.pos.direction_to(pos)
	fx.append([pos,0.45,"ice" if ice else "water",s.p.pos])
	sound.emit("ice" if ice else "water")

func dodge(dir):
	var cost=8 if s.field_kit else 16
	if voyages.done(s,voyages.district(s.p.pos)) in ["snare","chart"]: cost-=3
	if s.dodge>0 or s.energy<cost or s.p.hp<=0: return
	s.dodge=0.82 if s.field_kit else 1.2
	s.roll=0.26
	if s.wild.worn=="foam":
		s.p.foam56=true
	s.dash=dir.normalized() if dir.length()>0.15 else s.p.look
	s.energy-=cost
	s.recover_delay=maxf(s.recover_delay,0.9)
	sound.emit("dodge")

func eat():
	if s.p.hp<=0: return false
	if s.food<1: return tell("干粮用完了 · 回驿补给或去火塘","")
	if s.meal_cd>0: return tell("再过 %d 秒能吃下一份"%ceili(s.meal_cd),"")
	if s.p.hp>=100 and s.energy>65: return tell("受伤或精力不足时吃干粮","")
	var before=s.duplicate(true)
	s.food-=1
	s.meal_cd=5.0
	var health=mini(100-s.p.hp,36+(18 if s.market.elixir else 0))
	var energy=minf(100-s.energy,42.0)
	s.p.hp+=health
	s.energy+=energy
	return commit(before,"","干粮 −1    生命 +%d    精力 +%d"%[health,roundi(energy)])

func replenish():
	s.energy=100.0
	s.p.hp=100
	s.meal_cd=0.0
	s.recover_delay=0.0
	s.water=3
	s.food=maxi(s.food,chapter.rations(self))
	party.rest(self)

func resources(dt,dir):
	s.meal_cd=maxf(0.0,s.meal_cd-dt)
	s.recover_delay=maxf(0.0,s.recover_delay-dt)
	if s.energy>=100 or s.recover_delay>0: return
	if s.clock>=check_danger:
		check_danger=s.clock+0.22
		danger=enemy(s.p.pos,8.5)!=null
	var rate=2.4 if danger else (5.0 if dir.length()>0.1 else 7.0)
	if not danger and dir.length()>0.1 and voyages.boost(s): rate+=2.0
	s.energy=minf(100,s.energy+rate*dt)

func turn_handle(who):
	var a=s.x if who=="x" else s.p
	if a.hp>0 and not s.done.has("valve") and a.pos.distance_to(Valley.POINTS.valve[0])<=2.4 and clear(a.pos,Valley.POINTS.valve[0]):
		s.plan+=1
		s.lever=who
		s.channel=0.0

func handle(dt):
	if s.lever=="": return
	var partner=s.lever=="x"
	var a=s.x if partner else s.p
	if a.hp<=0 or a.pos.distance_to(Valley.POINTS.valve[0])>2.5 or not clear(a.pos,Valley.POINTS.valve[0]):
		s.lever=""
		return
	if a.hurt>0: return
	s.channel+=dt
	a.cast=0.12
	if s.channel<3.0: return
	var before=s.duplicate(true)
	s.lever=""
	s.plan+=1
	if partner:
		s.mode="follow"
		s.trust+=1
	if commit(before,"valve",("夏芒" if partner else "我")+"转动绞盘，东侧浮桥升起",partner or together(),a.pos):
		map.refresh(s)
	else:
		s.lever=""
		s.mode="follow" if s.joined else s.mode

func companion(dt):
	var a=s.x
	a.walk=false
	if party.guard(self,"xia",dt): return
	if scout.work(self,dt): return
	var dest=s.p.pos
	var radius=1.4
	match s.mode:
		"idle": return
		"home","retreat":
			dest=CAMP
			if dest.distance_to(a.pos)<0.7:
				if s.mode=="home": s.mode="idle"
				return
			radius=0.5
		"assist":
			dest=Valley.POINTS.valve[0]+Vector2(-0.89,0.0)
			radius=0.13
			if a.pos.distance_to(dest)<0.2:
				a.look=Vector2.RIGHT
				if s.lever!="x": turn_handle("x")
				if s.lever=="": scout.finish(self)
				return
		"rescue": radius=0.9
		_:
			var foe=enemy(a.pos,4.6)
			if foe!=null and a.pos.distance_to(foe.pos)<1.9 and (s.mode=="hold" or together(3.3)):
				slash(a,false)
				return
			if s.mode=="hold": return
			if foe!=null and together(2.6) and (not s.p.walk or near(foe.pos,3.5)):
				dest=foe.pos
				radius=1.35
	if a.pos.distance_to(dest)>radius:
		var dir=map.step_to(a.pos,dest)
		move(a,dir,dt*(5.75 if s.mode=="follow" and not together(3) else 4.5))

func hostile(m,dt):
	if m.id=="nightglass": echo.mirror_beast(self,m,dt)
	if m.has("breed"): return reach.fight(self,m,dt)
	if m.get("starter",false) and not m.get("awake",false):
		if (s.p.pos.y>115 or s.p.pos.x>=55) and m.hp==m.max_hp and m.wet<=0 and m.frozen<=0: return
		m.awake=true
	combat.hostile(self,m,dt)

func cooldowns(a:Dictionary,dt:float):
	if a.cd!=0: a.cd=maxf(0,a.cd-dt)
	if a.swing!=0: a.swing=maxf(0,a.swing-dt)
	if a.cast!=0: a.cast=maxf(0,a.cast-dt)
	if a.hurt!=0: a.hurt=maxf(0,a.hurt-dt)

func tick(dt,dir,attack):
	s.clock+=dt
	voyages.tick(self)
	radio.tick(self)
	if s.joined and s.p.hp>s.limit and s.x.hp>s.limit and not s.warned:
		s.retreat_armed=true
	if s.get("vent_time",0.0)>0:
		s.vent_time=maxf(0,s.vent_time-dt)
		if s.vent_time==0: notice.emit("泄压冰封融化了，西南的槽可以再次蓄水","")
	resources(dt,dir)
	for key in ["roll","dodge"]: s[key]=maxf(0,s[key]-dt)
	if s.roll<=0 and s.p.get("foam56",false):
		s.p.foam56=false
		combat._effect(s,"snow",s.p.pos,.36)
		for target in s.monsters:
			if target.hp>0 and in_reach(target.pos,2.8):
				target.wet=4.0
				if not target.elite: combat._interrupt(target,.22)
	cooldowns(s.p,dt)
	cooldowns(s.x,dt)
	for a in s.monsters: cooldowns(a,dt)
	for i in s.ice.keys():
		s.ice[i]-=dt
		if s.ice[i]<=0:
			s.ice.erase(i)
			s.trough.erase(i)
			map.refresh(s)
			for a in [s.p,s.x]+s.monsters:
				if not map.open(a.pos): a.pos=map.safe(a.pos)
			for id in guild.IDS:
				var npc=guild.actor(s,id)
				if not map.open(npc.pos): npc.pos=map.safe(npc.pos)
	for e in fx.duplicate():
		e[1]-=dt
		if e[1]<0: fx.erase(e)
	if s.p.hp>0:
		var pace=4.18 if study.equipped(self,"player","trail") and enemy(s.p.pos,8)==null else 3.65
		# Smooth acceleration only after sustained travel out of danger.
		if s.roll<=0 and dir.length()>.43 and s.p.walk and not s.get("first",{}).get("active",false) and enemy(s.p.pos,9)==null:
			stride=minf(3.0,stride+dt)
			pace*=1.0+.22*clampf(stride-2,0,1)
		else: stride=0.0
		move(s.p,s.dash if s.roll>0 else dir,dt*(11 if s.roll>0 else pace))
		if s.p.walk: s.moved=true
		if s.p.pos.y<111 or s.p.pos.x>=54: s.in_field=true
		elif s.in_field and s.p.pos.x<54 and s.p.pos.y>116 and (not s.joined or together(5)):
			close_trip()
			save_next=true
		for key in Valley.CHESTS:
			if not s.seen_sites.has(key) and in_reach(Valley.POINTS[key][0],6): s.seen_sites[key]=true
		if attack and s.roll<=0: slash(s.p,true)
	sea.tick(self)
	echo.tick(self)
	study.tick(self)
	reach.pulse(self)
	chapter.tick(self,dt)
	supply.tick(self,dt)
	tales.tick(self,dt)
	council.vocation.tick(self)
	guild.tick(self,dt)
	Social.tick(self)
	wild.tick(self)
	currents.tick(self,dt)
	if s.joined and s.p.hp>0: companion(dt)
	combat.tick(self,dt)
	for m in s.monsters: hostile(m,dt)
	for shot in s.shots.duplicate():
		shot.pos+=shot.v*dt
		shot.life-=dt
		if not map.open(shot.pos): shot.life=0.0
		if shot.life>0:
			for who in combat.boss.targets(self) if shot.get("elite",false) else guild.bodies:
				if who.hp>0 and shot.pos.distance_to(who.pos)<0.59:
					combat.harm(self,who,shot.get("damage",13),true,"shot")
					shot.life=0.0
					break
		if shot.life<=0: s.shots.erase(shot)
	if s.p.hp<=0:
		if not band.rescue(self,dt): party.rescue(self,dt)
	elif s.in_field and together(7) and not s.warned and (s.p.hp<=s.limit or s.x.hp<=s.limit):
		s.warned=true
		s.warned_outside=s.retreat_armed
		s.plan+=1
		scout.speak(self,"上次说好的，该撤了。")
		notice.emit("夏芒：到撤退线了，去火塘或回驿吧！","alert")
		decision.emit("队伍有人受伤，请根据约定建议下一步。")
	handle(dt)
	autosave(dt)
