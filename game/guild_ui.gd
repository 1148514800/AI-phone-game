extends RefCounted
var expressions={}
var ACCENT={}
var FACES={}
var stories=preload("res://story_ui55.gd").new()
var roster_page=0
const Registry=preload("res://registry.gd")

func _init():
	for id in Registry.IDS:
		ACCENT[id]=Color(Registry.COLOR[id])
		expressions[id]=preload("res://cast511.gd").portraits(id)
		FACES[id]=expressions[id][0]

func page_ids():
	return Registry.IDS.slice(roster_page*5,roster_page*5+5)

func pager(ui,pos):
	var count=ceili(Registry.IDS.size()/5.0)
	if count>1: ui.button(pos,154,"换页 %d/%d"%[roster_page+1,count],"roster_next",false,48)

var current="shi"
var offer=0.0
var chronicle=preload("res://chronicle.gd").new()
var ledger=preload("res://ledger_ui.gd").new()

func action(app,id):
	if id.begins_with("story_"): return stories.action(app,id)
	if id=="roster_next":
		roster_page=(roster_page+1)%ceili(Registry.IDS.size()/5.0)
		return true
	if id=="ledger" or id.begins_with("ledger_"): return ledger.action(app,id)
	if id=="saga" or id.begins_with("saga_"): return chronicle.action(app,id)
	var g=app.g
	var s=g.s
	var b=g.guild
	if id.begins_with("folk_"):
		app.show_page(id)
		return true
	var m=s.market
	match id:
		"guild":
			b.watch=""
			app.show_page(id)
		"observe":
			if g.enemy(s.p.pos,8)!=null or s.p.hp<=0:
				app.show_page("")
				app.toast("先脱离危险再旁观","")
				return true
			b.watch=current
			app.show_page("")
			app.remaining=0
		"watch_end":
			b.watch=""
			app.show_page("")
		"track":
			s.navigation="auto"
			m.track="" if m.track==current else current
			app.show_page("")
			g.save()
		"escort","accept_meet","pass_meet","aid_meet","suggest_feed","suggest_pool","suggest_chart":
			if app.page!="folk_"+current: return true
			var bound=offer
			app.show_page("")
			if id=="aid_meet" or id.begins_with("suggest_"):
				if not b.pass_offer(g,current,bound,"food" if id=="aid_meet" else id.trim_prefix("suggest_")): app.toast("条件变了，请重新核对邀请","")
			elif id=="pass_meet":
				if not b.pass_offer(g,current,bound): app.toast("邀请已经结束","")
			elif id=="accept_meet" and bound<=0: app.toast("邀请已经结束","")
			elif id=="escort" and (bound>0 or b.offered(g,current)): app.toast("请查看当前邀请","")
			elif not b.join(g,current,bound): app.toast("暂时无法结伴，检查距离和行程","")
		"separate":
			b.disband(g)
			app.show_page("")
		"swap":
			app.show_page("")
			if not b.trade(g,current): app.toast("请靠近并备好物品","")
		"quest_herb","quest_map":
			app.show_page("")
			b.contract(g,id.trim_prefix("quest_"))
		"deliver":
			app.show_page("")
			if not b.submit(g): app.toast("带上委托物品，到柜台交付","")
		"drop_quest":
			m.commission=""
			g.save()
			app.show_page("guild")
		"untrack":
			m.track=""
			g.save()
			app.show_page("")
		_: return false
	return true

# Resolve labels in screen pixels, using the same offset as Landscape
# when an ally and the traveller share a tile. A dropped caption is less
# misleading than a name plate placed on another person's face.
const NAME_OFFSETS=[
	Vector2(0,-94),Vector2(0,-126),Vector2(-36,-112),Vector2(36,-112),
	Vector2(-74,-94),Vector2(74,-94),Vector2(0,-158),
	Vector2(-74,-128),Vector2(74,-128),Vector2(0,44),
	Vector2(-44,48),Vector2(44,48)]
var name_boxes={}

func free_label(rect,blocks):
	for b in blocks:
		if rect.intersects(b): return false
	return true

func name_rect(foot,region,blocks):
	for offset in NAME_OFFSETS:
		var rect=Rect2((foot+offset).round()-Vector2(36,14),Vector2(72,28))
		if region.encloses(rect) and free_label(rect,blocks): return rect
	return Rect2()

func names(ui):
	var g=ui.g
	var b=g.guild
	var s=g.s
	var land=ui.game.land
	var blocks=[]
	var captions=[]
	var team=s.get("saga",{}).get("team",{})
	var badge=land.freight_badge
	var screen=Rect2(ui.safe+12,111+ui.top_pad,ui.size.x-2*ui.safe-24,ui.size.y-178-ui.top_pad)
	var feet={}
	name_boxes.clear()
	for id in b.IDS:
		var a=b.actor(s,id)
		if not land.bounds.has_point(a.pos): continue
		var foot=land.to_global(land.foot(a,true,id))
		blocks.append(Rect2(foot-Vector2(33,68),Vector2(66,91)))
		if id=="xia" and s.joined: continue
		if b.watch!="" and b.watch!=id and a.pos.distance_to(land.camera)<0.65: continue
		if not screen.grow(28).has_point(foot): continue
		feet[id]=foot
	if not feet.is_empty():
		blocks.append(Rect2(land.to_global(s.p.pos*16)-Vector2(40,64),Vector2(80,91)))
		if badge!=Vector2.ZERO: blocks.append(Rect2(badge-Vector2(40,52),Vector2(80,92)))
		if b.watch=="":
			blocks.append(Rect2(0,0,ui.safe+240,ui.size.y))
			blocks.append(Rect2(ui.size.x-ui.safe-214,211,ui.safe+214,ui.size.y))
			blocks.append(Rect2(0,0,ui.size.x,169+ui.top_pad))
			if ui.game.remaining>0: blocks.append(Rect2(ui.center.x-310,169,620,63))
			blocks.append_array(land.east.title_boxes)
			var points=g.Valley.POINTS
			for place in points:
				var pt=points[place][0]
				if pt.distance_squared_to(s.p.pos)<36:
					blocks.append(Rect2(ui.center+(pt-s.p.pos)*48-Vector2(56,101),Vector2(112,30)))
		for m in s.monsters:
			if m.hp<=0 or not land.bounds.has_point(m.pos): continue
			blocks.append(Rect2(land.to_global(m.pos*16)-Vector2(42,94),Vector2(84,120)))
		var priority=b.watch if b.watch!="" else s.market.team
		var order=feet.keys()
		if priority in feet:
			order.erase(priority)
			order.push_front(priority)
		for id in order:
			var rect=name_rect(feet[id],screen,blocks)
			if not rect.has_area(): continue
			name_boxes[id]=rect
			blocks.append(rect.grow(3))
			var pos=rect.get_center()
			var up=pos.y<feet[id].y
			var anchor=feet[id]+Vector2(0,-66 if up else 23)
			if pos.distance_to(anchor)>35:
				var tip=Vector2(clampf(anchor.x,rect.position.x+6,rect.end.x-6),rect.end.y if up else rect.position.y)
				ui.draw_line(tip,anchor,Color("15293bbc"),4)
				ui.draw_line(tip,anchor,ACCENT[id],1.6)
		for id in name_boxes:
			var rect=name_boxes[id]
			var pos=rect.get_center()
			var text=b.tag(id)
			if team.get("lead")==id: text="领·"+text
			elif s.market.team==id or (team and id in team.ids): text="◆ "+text
			ui.box(rect,Color("112e38ec"),9)
			ui.text(pos,text,18,ACCENT[id],true,false,68)
			if b.actor(s,id).hp>0 and (id==b.watch or (b.watch=="" and fmod(s.clock,8.0)<3.7 and pos.y>207 and pos.y<478 and pos.x>ui.safe+330 and pos.x<ui.size.x-ui.safe-250)):
				var line=g.society.life.talk(g,id)
				if line!="": captions.append([pos-Vector2(0,34),line,id])
	for note in captions:
		var rect=Rect2(note[0]-Vector2(110,16),Vector2(220,32))
		if not screen.encloses(rect) or not free_label(rect,blocks): continue
		ui.box(rect,Color("102f39ee"),11,ACCENT[note[2]],1)
		ui.text(note[0],note[1],18,ui.PAPER,true,false,208)
		break
	if b.watch=="":
		for pair in [[b.PLOT,s.market.patch>0,"药圃"],[b.SEED,s.market.owner=="","霜籽"]]:
			if pair[1] and g.near(pair[0],6): ui.text(ui.center+(pair[0]-s.p.pos)*48-Vector2(0,95),pair[2],19,ui.GOLD,true,true)

func itinerary(b,f):
	var steps=[]
	for item in f.jobs:
		if item=="meet": continue
		if f.mission in b.roam.MISSIONS or f.mission in b.apprentice.ACTIONS:
			if item=="supplies": continue
			if item=="cook": steps.append("备粮"); continue
			if item=="sleep": steps.append("歇脚"); continue
		steps.append(b.LABEL[item])
	return steps

func overlay(ui):
	var g=ui.g
	var b=g.guild
	var s=g.s
	var id=b.watch
	if id!="":
		var f=s.folk[id]
		var a=b.actor(s,id)
		var top=Vector2(ui.safe+197,65)
		ui.box(Rect2(top-Vector2(198,47),Vector2(396,94)),ui.PANEL,22,Color(ACCENT[id],0.6))
		portrait(ui,id,top-Vector2(146,0),34)
		ui.text(top+Vector2(-91,-16),b.tag(id)+"  /  "+b.state(g,id),23,ACCENT[id])
		ui.text(top+Vector2(-91,18),"生命 %d  精力 %d  粮 %d · %s"%[a.hp,int(a.get("focus31",100)),f.rations,f.origin],18,ui.PAPER)
		ui.button(Vector2(ui.size.x-ui.safe-95,62),190,"回到旅人","watch_end",true)
		var o=Vector2(ui.center.x,ui.low-34)
		ui.box(Rect2(o-Vector2(410,42),Vector2(820,84)),ui.PANEL,18)
		var steps=itinerary(b,f)
		if f.jobs and f.jobs[0]=="meet": steps.push_front(b.LABEL.meet)
		if f.mind.mode=="shore" and g.People.on_duty(g,id,true):
			steps=f.mind.todo.map(func(k):return g.Agent.LABEL[k])
		var route="  ›  ".join(steps) if steps and a.hp>0 else b.state(g,id)
		var team=s.get("saga",{}).get("team",{})
		if team and id in team.ids: route=chronicle.watch_line(g,team)
		if s.has("econ"):
			var job=g.society.assignment(g,id)
			if job: route=ledger.route_line(g,job)
		ui.text(o-Vector2(0,15),route,21,ACCENT[id],true,false,770)
		var last=f.mem.back().result if f.mem.size() else b.PEOPLE[id][2]
		var detail="最近  ·  "+last
		if f.arc.state in ["active","review","waiting","paused"] and g.party.id(g)!=id:
			detail=g.Agent.Goals.summary(g,id)+"  ·  "+f.arc.reason.left(20)
		ui.text(o+Vector2(0,16),detail,19,ui.PAPER,true,false,760)
		ui.button(Vector2(ui.size.x-ui.safe-88,ui.low-34),172,"公会","guild")
	else:
		var inviting=chronicle.inviting(g)
		var width=158 if inviting else 108
		ui.button(Vector2(ui.size.x-ui.safe-width*.5,128+ui.top_pad),width,"公会 · 邀请" if inviting else "公会","guild",inviting,56)
		var talk=s.get("saga",{}).get("dialog",{})
		if talk and not g.radio.active(g) and g.enemy(s.p.pos,8)==null and g.combat.boss.nearby(g)==null:
			var at=Vector2(ui.size.x-ui.safe-110,217)
			ui.box(Rect2(at-Vector2(110,33),Vector2(220,66)),ui.PANEL,14,Color("88c7b49a"))
			ui.text(at-Vector2(0,13),b.tag(talk.a)+"  ·  "+b.tag(talk.b),18,ui.JADE,true)
			ui.text(at+Vector2(0,13),"碰面商议  ›" if talk.step=="open" else "查看协商  ›",20,ui.GOLD,true)
			ui.hits.append([Rect2(at-Vector2(110,33),Vector2(220,66)),"saga_story_open"])
	if not g.radio.active(g) and g.combat.boss.nearby(g)==null and b.until>s.clock and ui.game.remaining<=0 and (id!="" or not s.joined):
		var o=Vector2(ui.center.x,197)
		var w=minf(620,ui.font.get_string_size(b.spoken,0,-1,20).x+52)
		ui.box(Rect2(o-Vector2(w/2,22),Vector2(w,44)),ui.PANEL,17)
		ui.text(o,b.spoken,20,ui.JADE,true,false,w-26)

func likeness(g,id):
	var a=g.guild.actor(g.s,id)
	var concerned=a.hp<=32 or a.hurt>0
	var close=preload("res://memory575.gd").trust(g.s,id)>=3
	return expressions[id][2 if concerned else 1 if close else 0]

func portrait(ui,id,pos,r):
	ui.box(Rect2(pos-Vector2.ONE*(r+2),Vector2.ONE*(2*r+4)),Color("101c23"),8,ACCENT[id],1.5)
	ui.draw_texture_rect(likeness(ui.g,id),Rect2(pos-Vector2.ONE*(r-2),Vector2.ONE*(2*r-4)),false)

func panel(ui):
	var g=ui.g
	var s=g.s
	var b=g.guild
	var m=s.market
	var o=(ui.center-Vector2(530,300)).round()
	ui.draw_rect(Rect2(Vector2.ZERO,ui.size),Color("091d28b0"))
	ui.box(Rect2(o,Vector2(1060,600)),Color("102d37fb"),24,Color("abddc374"),2)
	ui.text(o+Vector2(42,49),"折枝驿   /   冒险者公会",30,ui.GOLD)
	if s.has("econ"):
		ui.button(o+Vector2(482,49),222,"行会商路  ›","ledger",true,64)
	ui.text(o+Vector2(776,49),ui.game.ai.status_text(),18,ui.JADE,true,false,320)
	ui.round_btn(o+Vector2(1003,50),31,"close",ui.TEAL,0.92)
	ui.text(o+Vector2(43,98),"点头像传话或旁观。查看见闻，回应伙伴的求助。",20,ui.PALE)
	var team=s.get("saga",{}).get("team",{})
	var waiting=s.annals.pages.any(func(r):return r.kind=="求援" and r.state in ["open","pledged"])
	ui.button(o+Vector2(680,96),192,"见闻 · 有人求助" if waiting else "人间见闻","story_aid" if waiting else "story_open",true,46)
	pager(ui,o+Vector2(900,96))
	var people=page_ids()
	for j in people.size():
		var id=people[j]
		var f=s.folk[id]
		var c=o+Vector2(127+j*201,258)
		var tint=ACCENT[id]
		var rect=Rect2(c-Vector2(92,134),Vector2(184,268))
		var grouped=team and id in team.ids
		var companion=g.party.id(g)==id or (grouped and team.player)
		ui.box(rect,Color("1c424a"),17,Color(tint,0.5 if companion else 0.18))
		ui.hits.append([rect,"folk_"+id])
		portrait(ui,id,c-Vector2(0,71),42)
		ui.text(c,b.tag(id),26,tint,true)
		ui.text(c+Vector2(0,34),b.state(g,id),20,ui.PAPER,true,false,161)
		ui.text(c+Vector2(0,69),g.map.area(b.actor(s,id).pos),18,ui.PALE,true)
		var detail="与你同行" if companion else "模型 · %d 次"%f.clouds if f.clouds else "传话  ›"
		if grouped: detail="小队领队" if team.lead==id else "小队队员"
		ui.text(c+Vector2(0,104),detail,19,tint,true)
	ui.button(o+Vector2(641,447),252,"小队委托 · 邀请" if chronicle.inviting(g) else "小队委托  ›","saga",true,60)
	ui.button(o+Vector2(899,447),218,"行程动态  "+str(s.dispatch_log.size()),"reports",false,60)
	var label="暂无委托"
	if m.commission=="herb": label="陶茵等你送药草" if "herb" in m.pocket else "去西桥采药"
	elif m.commission=="map": label="为陶茵核实水路"
	elif not s.done.has("quest_herb") and (m.herbs<3 or "herb" in m.pocket): label="陶茵需要药草"
	elif not s.done.has("quest_map") and s.garden.mode=="": label="陶茵想知道断水原因"
	ui.text(o+Vector2(43,438),"驿站药草  %d 份     ·     %s"%[m.herbs,label],23,ui.GOLD,false,false,453)
	var seed="首枚霜籽还在屋顶" if m.owner=="" else "首发现归"+b.tag(m.owner)
	ui.text(o+Vector2(43,478),seed+"    ·    委托板交单 %d 份"%m.orders,19,ui.PALE,false,false,453)
	ui.button(o+Vector2(171,544),267,"委托板","quests",true)
	ui.button(o+Vector2(458,544),264,"伙伴连接","direct")
	if m.team!="": ui.button(o+Vector2(764,544),306,"离开"+b.tag(m.team)+"的队伍","separate")
	elif m.track!="": ui.button(o+Vector2(764,544),306,"取消追踪","untrack")
	else: ui.button(o+Vector2(764,544),306,"回到旅途","close")

func copy(g,id):
	var s=g.s
	var b=g.guild
	var m=s.market
	var opts=[]
	if id=="quests":
		if m.commission!="":
			var ok="herb" in m.pocket if m.commission=="herb" else s.done.has("pipe") or s.done.has("note")
			var tip="去西桥北岸采一株药草。" if m.commission=="herb" else "核实回水铜管或维护簿。"
			if ok and g.at_desk(): opts.append(["交付","deliver",1])
			opts.append_array([["撤销委托","drop_quest"],["出发","close"]])
			return ["陶茵的委托",["物品齐了，回驿站柜台交付。" if ok else tip,"顶部箭头会指路。追踪人物或组队时优先跟人。"],opts]
		var lines=[]
		if not s.done.has("quest_herb") and (m.herbs<3 or "herb" in m.pocket):
			lines.append("药箱未满。西桥北岸采药，送到柜台换强化药包。")
			opts.append(["去采药","quest_herb",1])
		if not s.done.has("quest_map") and s.garden.mode=="":
			lines.append("断水未解。查铜管或维护簿，回柜台换两份干粮。")
			opts.append(["查水路","quest_map"])
		if lines.is_empty(): lines.append("驿站眼下没有新的需要。去看看其他人的行程吧。")
		opts.append(["返回公会","guild"])
		return ["驿站委托   /   陶茵",lines,opts]
	var who=id.trim_prefix("folk_")
	var f=s.folk[who]
	var a=b.actor(s,who)
	var d=b.PEOPLE[who]
	var near=g.in_reach(a.pos,3.2)
	var steps=itinerary(b,f)
	if f.jobs and f.jobs[0]=="meet": steps.push_front(b.LABEL.meet)
	var pack=[]
	for item in f.bag: pack.append(b.GOODS.get(item,"矿石"))
	var plan=" › ".join(steps) if steps.size() and a.hp>0 else b.state(g,who)
	if f.stance!="" and f.until>s.clock and a.hp>0: plan=g.council.TITLES[f.stance]+"  ·  "+plan
	var partner=b.partner(g,who)
	if partner!="" and f.jobs and a.hp>0: plan=("与你同行" if partner=="player" else "与"+b.tag(partner)+"同行")+"  ·  "+plan
	var buddy=partner if partner!="" and partner!="player" else ("mi" if who=="shi" else "shi" if who in ["mi","tao"] else "tao")
	if partner in ["","player"] and f.trust.has("smith"): buddy="smith"
	var journey=b.roam.destination(f)
	var goal=d[2]+"   ·   "+d[3] if journey=="" else b.ROUTES[journey]+"  ·  "+b.roam.PROFILES[who][journey]
	if b.apprentice.away(f): goal=b.ROUTES[f.mission]
	var life=s.society.life.people[who]
	if life.clue!="" or life.reason!="" or life.apart>0:
		goal=g.council.vocation.NAMES[s.careers[who].focus]+"  ·  近况 "+g.society.life.line(g,who)
	var p=g.study.profile(g,who)
	var learned=[]
	for skill in p.skills:
		learned.append(g.study.NAMES[skill]+("★" if g.study.advanced(g,who,skill) else ""))
	var gear=[]
	for item in p.slots.values():
		if item!="": gear.append(g.study.GEAR[item])
	if f.mind.mode!="":
		var active=f.mind.mode=="guild" or g.People.on_duty(g,who)
		goal=("打算 · " if active else "暂缓 · ")+f.mind.goal.left(30)
		var todo=g.Agent.describe(g,who,f.mind.todo)
		if active and todo!="": plan=(("当前 "+plan+"，随后 ") if f.mind.mode=="guild" else "")+todo
	if f.arc.metric!="" and (f.mind.mode!="" or f.arc.state in ["waiting","review","paused","won"]):
		goal=g.Agent.Goals.summary(g,who)+"  心愿 "+f.arc.title.left(14)
	var leg=preload("res://voice511.gd").itinerary(g,who)
	if leg!="": plan=leg+"   "+plan
	if s.voyages.methods.has(who):
		goal="此行 · "+g.voyages.OUT[s.voyages.methods[who]]+" / "+g.voyages.INTEREST[who][2]
	elif s.voyages.reports.has(who) and not f.jobs:
		goal="亲历 · "+g.voyages.dispatch(g,who).back()
	var lines=[goal,plan.left(38),
		"%s   生命 %d   口粮 %d   铜钱 %d   灯铢 %d   历练 %d"%[f.tool,a.hp,f.rations,f.coin,p.credit,f.xp],
		"、".join(learned)+"   ·   "+("、".join(gear) if gear else "暂无装备"),
		"信任你 %+d    对%s %+d    归来 %d 次   ·   %s"%[b.Memory.trust(s,who),b.tag(buddy),f.trust.get(buddy,0),f.trips,f.origin]]
	if pack: lines[4]+="   "+"、".join(pack.slice(-2))
	var memo=b.recall(g,who,f.mission,"player",2)
	var last=b.roam.account(f)
	if f.arc.state=="active" and f.arc.reason!=f.arc.title:
		lines.append("缘由 · "+f.arc.reason.left(30))
	elif f.arc.state in ["paused","review","waiting"] and f.arc.log:
		lines.append("复盘 · "+f.arc.log.back().right(30))
	elif f.mind.past and f.mind.mode!="": lines.append("上次 · "+f.mind.past.back().left(30))
	elif last!="": lines.append(("“我"+last+"。”") if near else "远行见闻   "+last)
	elif f.phrase!="": lines.append("“"+f.phrase.left(32)+("…" if f.phrase.length()>32 else "")+"”")
	elif f.mem.size(): lines.append("刚才   "+f.mem.back().result)
	if f.mem and f.mem.back().key in b.apprentice.ACTIONS:
		lines.append("最近   "+f.mem.back().result)
	elif last!="" and f.mem.back().result!=last:
		lines.append("最近   "+f.mem.back().result)
	elif memo and f.mem.size()>1:
		var row=memo[1] if memo.size()>1 and f.mem.back().result in memo[0] else memo[0]
		lines.append("记得   "+row)
	if who=="wu" and "seed" in f.bag: lines.append("我愿意拿霜籽换两块矿石。")
	elif who=="mi" and "seed" in m.pocket: lines.append("把霜籽留给我，我教你延长霜结。")
	elif partner=="" and g.party.id(g)=="" and a.hp>0 and s.food<b.food_needed(g,who): lines.append("带好%d份干粮再同行吧。"%b.food_needed(g,who))
	elif not near: lines.append("离你 %d 步。"%a.pos.distance_to(s.p.pos))
	opts=[["传话","exchange",1],["旁观行程","observe"],["返回公会","guild"]]
	if m.team=="" and not (who=="xia" and s.joined): opts.append(["取消追踪" if m.track==who else "追踪位置","track"])
	if m.team==who: opts.append(["离开队伍","separate"])
	elif g.council.blocked(g,who):
		lines.append("暂不接受新安排 · 还需 %d 秒"%ceili(maxf(f.refuse,s.get("decline_until",0) if who=="xia" else 0)-s.clock))
	elif b.offered(g,who):
		opts=[["传话","exchange"],["这次不去","pass_meet"],["接受邀请","accept_meet",1]]
		var route=itinerary(b,f)
		route.erase(b.LABEL.pair)
		var invite=[" › ".join(route),"“一起去"+b.invitation_target(f)+"吗？”"]
		if f.mission in b.apprentice.BOOKS:
			var site=b.apprentice.BOOKS[f.mission]
			invite.append("你已经读过这本书，可以陪同探索。" if site in s.study.reads else "一起抵达，研读"+g.study.NAMES[b.apprentice.ACTIONS[f.mission]]+"的进阶术式。")
		if s.voyages.methods.has(who):
			var other=g.voyages.suggest(g,who)
			invite[1]=f.phrase if f.origin=="云端" else g.voyages.INTEREST[who][2]
			invite.append("原计划 · "+g.voyages.OUT[s.voyages.methods[who]]+"。支援或建议后由对方独行。")
			if s.food>0: opts.append(["赠粮 1 · 不同行","aid_meet"])
			if other!="": opts.append(["建议"+g.voyages.OUT[other],"suggest_"+other])
		invite.append("邀请还剩 %d 秒，查看时暂停计时。"%ceili(f.invite_until-s.clock))
		return [d[0]+"   /   邀你同行",invite,opts]
	elif b.can_join(g,who):
		opts.append(["加入行程" if f.jobs else "邀约同行","escort",1])
	if who=="xia" and b.can_pact(g): opts.append(["邀她同行","invite"])
	if near and ((who=="wu" and "seed" in f.bag) or (who=="mi" and "seed" in m.pocket) or (who=="xia" and "pipe" in f.known and not s.done.has("pipe"))): opts.append(["换霜籽" if who=="wu" else "分享霜籽" if who=="mi" else "共享笔记","swap",1])
	if near and a.hp>0: opts.append(["互学法术","study_peer_"+who])
	var team=s.get("saga",{}).get("team",{})
	if team and who in team.ids:
		lines[1]=chronicle.watch_line(g,team)
		opts.insert(1,["小队委托","saga",1])
	if s.has("saga"):
		var history=g.tales.history(g,who)
		if history!="": lines.insert(5,history.left(37))
	if g.echo.meeting(g,who) and s.food>0:
		lines[0]=g.society.shipment(g,g.society.assignment(g,who))+" · 分粮结缘，附近相遇时月返快两秒"
		opts.insert(1,["分干粮 · 1 份","provisions_"+who,1])
	if opts.size()>6: opts.erase(["返回公会","guild"])
	if opts.size()>6: opts.erase(["旁观行程","observe"])
	if opts.size()>6: opts.erase(["取消追踪" if m.track==who else "追踪位置","track"])
	if s.has("annals"):
		var wish=s.annals.people[who]
		var short_wish=wish.purpose if wish.purpose.length()<=28 else wish.purpose.left(27)+"…"
		if wish.purpose not in lines[0]:
			if lines.size()<7: lines.append("长期志向 · "+short_wish)
			elif f.mind.mode=="" and journey=="" and life.apart<=0 and not b.apprentice.away(f):
				lines[0]="长期志向 · "+short_wish
			elif f.arc.metric!="" and f.mind.mode!="":
				lines[0]=g.Agent.Goals.summary(g,who)+"  ·  "+(wish.purpose if wish.purpose.length()<=17 else wish.purpose.left(16)+"…")
	var evidence=g.currents.road.proof(s,who)
	if evidence!="":
		var recent=g.currents.road.habit(s,who)
		lines.insert(5,"拿手 · "+evidence+("   近来常用"+g.currents.road.TRAIN[recent] if recent!="" and recent!=g.currents.road.specialty(s,who) else ""))
	while lines.size()>7: lines.remove_at(6)
	return [d[0]+"   /   "+d[1]+"   ·   "+g.map.area(a.pos),lines,opts]

