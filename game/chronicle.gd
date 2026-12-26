extends RefCounted

const STAGES={"prep":"备粮集结","out":"出发讨伐","return":"返驿分赏"}
var page=-1
var hint=""

func inviting(g):
	var story=g.s.get("saga",{})
	var t=story.get("team",{})
	if not t or t.player or t.lead=="player" or t.phase=="return" or not story.event or story.refused==story.event.serial: return false
	if g.society.busy(g,"player") or g.party.id(g)!="" or g.tales.all_fallen(g): return false
	return t.ids.all(func(id):return g.s.folk[id].trust.get("player",0)>=0 and not g.council.blocked(g,id))

func action(app,id):
	var g=app.g
	if id in ["saga","saga_story_open"]:
		if not g.s.has("saga"): return true
		page=0 if id=="saga_story_open" else -1
		hint=""
		app.show_page("saga")
		return true
	if app.page!="saga": return true
	var op=id.trim_prefix("saga_")
	hint=""
	match op:
		"story": page=0
		"names": page=-1
		"follow":
			var lead=g.s.saga.team.get("lead","")
			if lead in g.guild.IDS:
				g.s.market.track=lead
				g.s.navigation="person"
				g.save()
				app.show_page("")
				return true
		"prev": page=maxi(0,page-1)
		"next": page=mini(page+1,maxi(0,ceili(g.s.saga.log.size()/3.0)-1))
		_:
			if not g.tales.command(g,op):
				hint="先备好一份干粮，回驿集合。" if op=="depart" else "请检查对方意愿、已有运单、同行约定与距离。"
			elif op.begins_with("lead_"):
				hint=g.guild.tag(op.trim_prefix("lead_"))+"已加入。"+("队伍已满，可以出发。" if g.s.saga.team.ids.size()==3 else "可再邀同伴或直接出发。")
			elif op=="decline": hint="已婉拒。仍可自行前往支援。"
			else:
				app.show_page("")
				return true
	app.show_page("saga")
	return true

func watch_line(g,t):
	var members=[]
	for who in t.ids: members.append(g.guild.tag(who))
	if t.player: members.append("旅人")
	return g.s.saga.event.get("title","小队")+"  /  "+STAGES[t.phase]+"    "+"、".join(members)

func guide(g):
	var t=g.s.saga.team
	if not t or not t.player: return "去标记处清敌，或打开公会加入队伍"
	if t.phase=="prep" and t.lead=="player": return "点左上队伍，邀人或出发"
	if t.phase=="return": return "全队返驿 · 跟上队友"
	return "命中委托魔物或救人可分赏 · 点左上看队伍"

func squad(ui):
	var t=ui.s.saga.team
	var o=Vector2(ui.safe,102+ui.top_pad)
	var r=Rect2(o,Vector2(302,86))
	ui.box(r,ui.PANEL,16,Color("77dbbc77"))
	ui.hits.append([r,"saga"])
	for i in t.ids.size():
		var who=t.ids[i]
		var at=o+Vector2(37+i*64,35)
		var hp=ui.g.guild.actor(ui.s,who).hp
		ui.game.board.portrait(ui,who,at,25)
		ui.box(Rect2(at+Vector2(-26,30),Vector2(52,7)),ui.INK,3)
		if hp>0: ui.box(Rect2(at+Vector2(-26,30),Vector2(52*hp/float(ui.g.party.max_hp(who)),7)),ui.JADE,3)
		else: ui.text(at,"倒地",18,ui.PAPER,true,true)
	ui.text(o+Vector2(242,27),"小队  ›",21,ui.GOLD,true)
	ui.text(o+Vector2(242,58),STAGES[t.phase],19,ui.PALE,true)

# Draw the banner from the same block silhouettes as the mountain walk.
func banner(ui,o):
	ui.box(Rect2(o,Vector2(364,125)),Color("28515d"),13)
	for p in [Vector2(17,32),Vector2(48,17),Vector2(98,39),Vector2(122,21),Vector2(156,14),Vector2(327,25),Vector2(215,26),Vector2(194,46),Vector2(306,61)]:
		ui.draw_rect(Rect2(o+p,Vector2(3,3)),Color("b7eff1"))
	var sun=o+Vector2(273,52)
	ui.draw_circle(sun,41,Color("f9f7ab1a"))
	ui.draw_circle(sun,34,Color("ffd78840"))
	ui.draw_circle(sun,27,Color("ffda89"))
	ui.draw_rect(Rect2(o+Vector2(275,44),Vector2(48,4)),Color("ffebbf"))
	ui.draw_rect(Rect2(o+Vector2(234,60),Vector2(36,3)),Color("ffebbf"))
	for i in 2:
		var pts=PackedVector2Array()
		var peaks=[68,47,71,36,50,66,42,54,76,53,77] if i==0 else [81,76,50,70,79,64,88,77,83,78,57]
		pts.append(o+Vector2(0,114))
		for j in peaks.size(): pts.append(o+Vector2(j*36.4,peaks[j]))
		pts.append(o+Vector2(364,114))
		ui.draw_colored_polygon(pts,Color("5e9188") if i==0 else Color("367373"))
	for p in [Vector2(12,103),Vector2(30,86),Vector2(51,99),Vector2(81,94),Vector2(308,99),Vector2(334,81),Vector2(353,94)]:
		for j in 5: ui.draw_rect(Rect2(o+p-Vector2(2+j*2,27-j*7),Vector2(4+j*4,8)),Color("1c484c"))
	ui.draw_rect(Rect2(o+Vector2(0,102),Vector2(364,14)),Color("1c484c"))
	var post=o+Vector2(163,107)
	ui.draw_rect(Rect2(post-Vector2(10,3),Vector2(27,5)),ui.INK)
	ui.draw_rect(Rect2(post-Vector2(2,73),Vector2(5,73)),ui.INK)
	ui.draw_rect(Rect2(post-Vector2(1,73),Vector2(2,73)),ui.GOLD)
	ui.draw_colored_polygon(PackedVector2Array([post+Vector2(2,-70),post+Vector2(43,-70),post+Vector2(30,-57),post+Vector2(43,-43),post+Vector2(2,-43)]),Color("de7048"))
	ui.draw_colored_polygon(PackedVector2Array([post+Vector2(10,-57),post+Vector2(17,-65),post+Vector2(24,-57),post+Vector2(17,-49)]),ui.PAPER)

func lines(ui,at,words,amount,total,width,sz=21):
	var text=words.replace("\n"," ")
	for i in total:
		var line=text.left(amount)
		text=text.substr(amount)
		if i==total-1 and text!="": line=line.left(amount-1)+"…"
		ui.text(at+Vector2(0,i*(sz+7)),line,sz,ui.PAPER,false,false,width)
		if text.is_empty(): break

func event_card(ui,o):
	var g=ui.g
	var e=g.s.saga.event
	ui.box(Rect2(o,Vector2(396,496)),Color("183e49"),18,Color("77d8c840"))
	banner(ui,o+Vector2(16,14))
	if not e:
		if g.s.saga.chronicle:
			var last=g.s.saga.chronicle.front()
			ui.text(o+Vector2(26,169),last.title+"  ·  已完成",27,ui.GOLD,false,false,341)
			ui.text(o+Vector2(26,212),last.get("result",""),21,ui.JADE,false,false,341)
			ui.text(o+Vector2(26,264),"分得灯铢",20,ui.PALE)
			var people=[]
			for id in last.awards: people.append(g.guild.tag(id)+" "+str(last.awards[id]))
			ui.text(o+Vector2(26,302),"  ·  ".join(people.slice(0,3)),22,ui.PAPER,false,false,342)
			ui.text(o+Vector2(26,336),"  ·  ".join(people.slice(3)),22,ui.PAPER,false,false,342)
			ui.text(o+Vector2(26,380),"回到旅途，等待新委托。",19,ui.PALE)
		else:
			ui.text(o+Vector2(198,180),"委托板  ·  等候新消息",25,ui.GOLD,true)
			lines(ui,o+Vector2(28,237),"回到旅途，等公会传来消息。药草、营地库存与魔物威胁会影响新的委托。",15,4,342)
		ui.button(o+Vector2(198,440),329,"回到旅途","close",true)
		return
	ui.text(o+Vector2(26,167),e.title,30,ui.GOLD,false,false,344)
	ui.text(o+Vector2(27,207),g.map.area(e.at)+"   ·   离你 %d 步"%ceili(ui.p.distance_to(e.at)),21,ui.JADE,false,false,342)
	lines(ui,o+Vector2(27,252),e.why,16,3,343)
	var aim={"medicine":"为驿站补药","stores":"为火塘补粮","tide":"平息夜潮","ore":"清路取矿"}
	ui.text(o+Vector2(27,306),"清除金色标记的魔物，"+aim[e.kind],19,ui.PALE,false,false,342)
	ui.draw_line(o+Vector2(24,334),o+Vector2(372,334),Color("9acdc451"),2)
	var hostile=0
	for key in e.foes:
		var m=g.by_id(key)
		if m and m.hp>0: hostile+=1
	ui.text(o+Vector2(26,362),"剩余魔物  %d"%hostile,21,ui.PALE)
	ui.text(o+Vector2(193,362),"总赏金  %d 灯铢"%e.purse,21,ui.GOLD)
	var team=g.s.saga.team
	var rule="组队后按约定分赏，也可独自前往"
	if team: rule=("领队双份" if team.split=="lead" else "队员平分")+"  ·  余数按命中优先"
	ui.text(o+Vector2(27,397),rule,19,ui.PALE,false,false,343)
	ui.button(o+Vector2(198,448),342,"追踪委托  ›","saga_track",not team,62)

func journal(ui,o):
	var g=ui.g
	var log_=g.s.saga.log
	var pages=maxi(1,ceili(log_.size()/3.0))
	page=clampi(page,0,pages-1)
	if not log_:
		ui.text(o+Vector2(329,172),"还没有小队故事",27,ui.PAPER,true)
		ui.text(o+Vector2(329,222),"回到旅途，让人物开始商量吧。",22,ui.PALE,true)
	for i in 3:
		var k=i+page*3
		if k>=log_.size(): break
		var entry=log_[k]
		var at=o+Vector2(0,i*142)
		ui.box(Rect2(at,Vector2(654,133)),Color("183d47"),14,Color("91d1c128"))
		var who=entry.who
		var tint=ui.game.board.ACCENT.get(who,ui.GOLD)
		var named=who in g.guild.IDS
		if named: ui.game.board.portrait(ui,who,at+Vector2(38,38),25)
		elif who=="player": ui.draw_texture_rect(ui.HERO,Rect2(at+Vector2(14,14),Vector2(48,48)),false)
		else:
			ui.draw_circle(at+Vector2(38,38),23,ui.GOLD)
			ui.text(at+Vector2(38,38),"驿",27,ui.INK,true)
		ui.text(at+Vector2(78,23),g.guild.tag(who) if named or who=="player" else "公会",21,tint)
		ui.text(at+Vector2(170,23),entry.source,19,ui.JADE,false,false,256)
		ui.text(at+Vector2(572,23),"第 %d 秒"%int(entry.at),18,ui.PALE,true,false,138)
		lines(ui,at+Vector2(78,54),entry.text,26,3,560,20)
	if page>0: ui.button(o+Vector2(100,460),194,"较新一页","saga_prev")
	ui.text(o+Vector2(328,460),"%d  /  %d"%[page+1,pages],23,ui.JADE,true)
	if page+1<pages: ui.button(o+Vector2(554,460),194,"更早一页","saga_next")

func roster(ui,o):
	var g=ui.g
	var b=g.guild
	var s=g.s
	var t=s.saga.team
	var d=s.saga.dialog
	var can_plan=not t or t.lead=="player" and t.phase=="prep"
	var inviting_now=inviting(g)
	var ready=g.tales.can_join(g)
	var title="邀请附近的旅人组队"
	var info="靠近 9 步内的空闲旅人，最多邀请 3 名。"
	if t:
		title=g.guild.tag(t.lead)+"领队   ·   "+STAGES[t.phase]+"   "+str(t.ids.size()+int(t.player))+" / 4"
		info="点头像看人物，或在左侧追踪委托。"
		if inviting_now:
			info="队长邀你同行，接受后一起行动。" if ready else "靠近一名队员，距离 5 步内可加入。"
		if t.player:
			info="你是队员，出发后跟紧领队。"
			if t.lead=="player": info="先备粮回驿，全部到齐后按约出发。" if t.phase=="prep" else "你来带路。掉队时等一等同伴。"
	elif d:
		title=b.tag(d.a)+"和"+b.tag(d.b)+"正在商量"
		info="点上方「风闻录」了解他们的计划。"
	elif not s.saga.event:
		title="旅人近况"
		info="有委托后可自组小队或应邀同行。"
	if g.society.busy(g,"player"): info="承运中，完成或撤销运单后才能加入小队。"
	if g.party.id(g)!="": info="已有同行伙伴，离开原队伍才能加入小队。"
	ui.text(o+Vector2(8,17),title,25,ui.GOLD,false,false,640)
	ui.text(o+Vector2(8,56),hint if hint!="" else info,21,ui.JADE,false,false,639)
	var ids=ui.game.board.page_ids()
	if not t or can_plan: ui.game.board.pager(ui,o+Vector2(561,15))
	if t and not can_plan:
		ids=t.ids.duplicate()
		if t.player: ids.push_front("player")
	for i in ids.size():
		var who=ids[i]
		var player=who=="player"
		var a=s.p if player else b.actor(s,who)
		var at=o+Vector2(0,81+68*i)
		var member=t and (player or who in t.ids)
		var tint=ui.game.board.ACCENT.get(who,ui.GOLD)
		ui.box(Rect2(at,Vector2(654,63)),Color("235452") if member else Color("193e49"),12,Color(tint,0.4 if member else 0.13))
		if player: ui.draw_texture_rect(ui.HERO,Rect2(at+Vector2(12,6),Vector2(50,50)),false)
		else:
			ui.game.board.portrait(ui,who,at+Vector2(37,31),24)
			ui.hits.append([Rect2(at,Vector2(489,63)),"folk_"+who])
		ui.text(at+Vector2(78,31),b.tag(who),23,tint)
		var first=a.get("focus31",100) if not player else s.energy
		var text="生命 %d   精力 %d   粮 %d"%[a.hp,int(first),s.food if player else s.folk[who].rations]
		if not member: text="%d 步   %s   ·   %s"%[ceili(a.pos.distance_to(ui.p)),b.PEOPLE[who][1],b.state(g,who)]
		ui.text(at+Vector2(159,31),text,20,ui.PAPER,false,false,330)
		var btn=at+Vector2(574,31)
		if member:
			var lbl="领队" if t.lead==who else "队员"
			if a.hp<=0: lbl="倒地"
			ui.text(btn,lbl,22,ui.GOLD if who==t.lead else ui.JADE,true)
		elif can_plan and s.saga.event and g.tales.can_recruit(g,who):
			ui.button(btn,144,"邀请","saga_lead_"+who,true,55)
		else:
			ui.text(btn,"距离远" if a.pos.distance_to(ui.p)>9 else "暂不可邀",20,ui.PALE,true)
	if not can_plan and t and ids.size()<=3:
		var summary=STAGES[t.phase]
		var contributions=[]
		for actor in ids:
			if t.hits.has(actor): contributions.append(b.tag(actor)+" "+str(t.hits[actor]))
		if contributions: summary="命中  ·  "+"   ".join(contributions)
		elif t.phase=="return": summary="讨伐完成，领队正赶回折枝驿。"
		elif t.phase=="prep": summary="先在驿站备粮，集结后出发。"
		else: summary="跟随领队前往"+s.saga.event.title+"现场。"
		ui.text(o+Vector2(8,321),summary,22,ui.JADE,false,false,638)
	if not can_plan and t and ids.size()<5:
		var line="返程中" if t.phase=="return" else "接近事件地点，合力讨伐魔物。"
		if s.saga.log:
			var recent=s.saga.log[0]
			line=recent.source+"  ·  "+recent.text
		ui.text(o+Vector2(8,389),line.left(30)+("…" if line.length()>30 else ""),20,ui.PALE,false,false,638)
	if not t:
		if d: ui.button(o+Vector2(326,461),330,"回到旅途","close")
		else: ui.text(o+Vector2(326,460),"点人物头像，可查看能力与经历。",20,ui.PALE,true)
	elif t.player:
		ui.button(o+Vector2(107,460),206,"解散队伍" if t.lead=="player" else "离开队伍","saga_leave")
		if can_plan: ui.button(o+Vector2(439,460),428,("备粮中" if t.get("requested",false) else "备齐出发  ›"),"saga_depart",true)
		else: ui.button(o+Vector2(439,460),428,"继续冒险  ›","close",true)
	else:
		ui.button(o+Vector2(107,460),206,"旁观小队","saga_watch")
		if inviting_now: ui.button(o+Vector2(325,460),206,"婉拒邀请","saga_decline")
		if ready: ui.button(o+Vector2(544,460),212,"加入小队","saga_join",true)
		else: ui.button(o+Vector2(544,460),212,"追踪领队","saga_follow",true)

func draw(ui):
	var o=(ui.center-Vector2(568,312)).round()
	ui.draw_rect(Rect2(Vector2.ZERO,ui.size),Color("091d28b0"))
	ui.box(Rect2(o,Vector2(1136,624)),Color("102d37fc"),24,Color("bde4bd83"),2)
	ui.text(o+Vector2(33,53),"小队委托",33,ui.GOLD)
	ui.button(o+Vector2(458,53),182,"冒险队","saga_names",page<0,62)
	ui.button(o+Vector2(654,53),182,"风闻录","saga_story",page>=0,62)
	ui.button(o+Vector2(942,53),159,"返回公会","guild",false,62)
	ui.round_btn(o+Vector2(1081,53),31,"close",ui.TEAL,0.92)
	ui.draw_line(o+Vector2(29,99),o+Vector2(1107,99),Color("91d1c15a"),2)
	event_card(ui,o+Vector2(29,109))
	if page<0: roster(ui,o+Vector2(452,109))
	else: journal(ui,o+Vector2(452,109))
