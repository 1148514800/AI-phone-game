extends Control
var FONT=FontVariation.new()
func _ready():
	FONT.base_font=preload("res://NotoSansSC.ttf")
	FONT.variation_opentype={TextServerManager.get_primary_interface().name_to_tag("weight"):640}
const PANEL=Color("122339dc")
const GOLD=Color("ffdc88")
const PAPER=Color("fff8e7")
const ICE=Color("89f8f4")
var buttons={}
var game
func label(p,txt,sz,col=PAPER):
	var at=p+Vector2(-FONT.get_string_size(txt,0,-1,sz).x*.5,sz*.35)
	draw_string_outline(FONT,at,txt,0,-1,sz,4,Color("172439bc"))
	draw_string(FONT,at,txt,0,-1,sz,col)

func bar(p,w,value,col):
	draw_rect(Rect2(p,Vector2(w,10)),Color("122039"))
	draw_rect(Rect2(p+Vector2(1,1),Vector2((w-2)*clampf(value,0,1),8)),col)

const C=preload("res://coast.gd")
const Art=preload("res://island.gd")
func plate(at,dim,highlight=false):
	var rect=Rect2(at-dim*.5,dim)
	var style=StyleBoxFlat.new()
	style.bg_color=Color("22605fee") if highlight else PANEL
	style.set_corner_radius_all(16)
	style.set_border_width_all(2)
	style.border_color=Color("f9cd80") if highlight else Color("9cced675")
	draw_style_box(style,rect)
	return rect

func button(at,key,title,w=148,h=62,high=false):
	buttons[key]=plate(at,Vector2(w,h),high)
	label(at,title,23,GOLD if high else PAPER)

func circle(at,key,title,r,active=true):
	buttons[key]=Rect2(at-Vector2.ONE*r,Vector2.ONE*r*2)
	draw_circle(at,r,Color("15515be6") if active else PANEL)
	draw_arc(at,r-2,0,TAU,40,GOLD if active else Color("bfd2d9"),3,true)
	label(at,title,23)

func project(at,dy):
	var v=Art.project(at)+Vector3.UP*dy
	if game.cam.is_position_behind(v): return Vector2(-800,-800)
	return game.cam.unproject_position(v)

func _draw():
	buttons.clear()
	var a=game
	var g=a.g
	var s=g.s
	var c=size*.5
	var p=s.p.pos
	var id=g.party.id(g)
	var plan=a.session.nav
	var at=a.session.site()
	var closest=a.session.person()
	var quest="海图选地点 · 去书房找失踪船员" if not s.sea.archive else ("信已寄出 · 自由探索双灯与天仪" if s.done.has("sea_mail") else "带一包盐到月盐田寄信")
	if s.done.has("sea_mail") and not s.done.has("rune_sail"):
		quest="去南北灯龛拓印 · 校准天仪" if not (s.done.has("rune_first") and s.done.has("rune_second")) else "前往天仪 · 退潮破甲，校准刻度"
	if s.sea.patrol!="": quest="护航 · "+C.SITES[g.sea.PATROLS[s.sea.patrol]][1]+"有"+g.guild.enemy_name(g.by_id(s.sea.patrol))+"阻航"
	if plan!="": quest="前往 "+(C.SITES[plan][1] if plan in C.SITES else g.guild.tag(plan))+"  ·  %d 格"%ceili(p.distance_to(a.session.target()))
	if a.page=="":
		for k in g.sea.FOES:
			var m=g.by_id(k)
			if m.hp<=0 or m.pos.distance_to(p)>13: continue
			var q=project(m.pos,3.52 if k=="reef_mother" else 2.36)
			label(q,g.guild.enemy_name(m)+(" · 蓄力" if m.warn>0 else ""),20,Color("ffbb99"))
			bar(q+Vector2(-47,17),94,float(m.hp)/m.max_hp,Color("fc674c"))
		for k in g.guild.IDS:
			var f=g.guild.actor(s,k)
			if f.pos.distance_to(p)>10: continue
			var q=project(f.pos,2.7)
			label(q,g.guild.tag(k)+(" · 同行" if k==id else ""),21,ICE if k==id else PAPER)
		for k in a.session.SITES:
			var spot=C.at(k)
			if p.distance_to(spot)>9 or (p.distance_to(spot)<1.4 and k=="port"): continue
			label(project(spot,3.7),C.SITES[k][1],21,GOLD)
		plate(Vector2(161,72),Vector2(284,110))
		label(Vector2(161,39),a.session.area+"   ·   "+str(int(s.clock/60))+" 分",23,GOLD)
		bar(Vector2(46,68),223,s.p.hp/100.0,Color("fe7562"))
		bar(Vector2(46,93),223,s.energy/100.0,ICE)
		plate(Vector2(c.x,51),Vector2(505,62))
		label(Vector2(c.x,51),quest,23)
		if id!="":
			plate(Vector2(161,162),Vector2(268,48))
			label(Vector2(161,162),g.guild.tag(id)+"  ·  生命 "+str(g.guild.actor(s,id).hp),21,ICE)
		for i in 3: button(Vector2(size.x-86-112*i,51),["more","map","bag"][i],["旅程","海图","行囊"][i],102,62,i==1)
		button(Vector2(size.x-86,133),"align","回正",103,56)
		if plan!="": button(Vector2(size.x-86,209),"stop","停步",103,56)
		var origin=a.start if a.finger>=0 else Vector2(171,size.y-154)
		draw_circle(origin,94,Color("0b293469"))
		draw_arc(origin,93,0,TAU,48,Color("fffbe2ae"),2,true)
		draw_circle(origin+a.stick*72,34,Color("fffbe2ac"))
		circle(size-Vector2(113,121),"sword","斩",69)
		circle(size-Vector2(102,271),"magic","火球",53,s.energy>=26)
		circle(size-Vector2(257,94),"dash","闪避",51,s.dodge<=0)
		circle(size-Vector2(237,225),"tide","退潮",54,s.sea.tide<=s.clock)
		circle(size-Vector2(375,105),"talk","交谈",50,closest!="")
		circle(size-Vector2(373,244),"use",{"first":"拓印","second":"拓印","sail":"校准","pool":"收盐","cache":"取信","trade":"卖盐","well":"休息"}.get(at,"行囊"),56,at!="")
		if s.clock>18 and a.t>=a.expires and s.clock-s.sea.news_at<6 and s.sea.headline!="":
			plate(Vector2(c.x,133),Vector2(555,52))
			label(Vector2(c.x,133),"潮报 · "+s.sea.headline.left(22),21,ICE)
		if a.t<a.expires:
			plate(Vector2(c.x,136),Vector2(653,60))
			label(Vector2(c.x,136),a.banner.left(29),21,GOLD)
		elif s.clock<19:
			label(Vector2(c.x,size.y-52),"左手移动 · 右手转镜头 · 找涟青交谈",21)
		return
	draw_rect(Rect2(Vector2.ZERO,size),Color("07152788"))
	plate(c,Vector2(936,586))
	button(c+Vector2(380,-242),"back","返回",120)
	var title={"welcome":"潮绫群岛   /   白帆来信","more":"旅程手记","map":"潮绫海图   ·   点选目的地自动寻路","link":"模型网关","bag":"旅人的行囊","talk":g.guild.tag(a.person) if a.person!="" else "交谈"}
	label(c-Vector2(0,240),title[a.page],32,GOLD)
	match a.page:
		"welcome":
			var intro=["你是从折枝驿来的送信人。盛夏落雪，山泉断了七天。","三条空船漂回渡口，帆上留着海底书房的印记。","船员还活着吗？找到他们，把家书带回月盐田。","左侧行走，右侧转动视角。海图可追踪岛民或自动领路。","找涟青交谈、邀请同行，也可以独自探索。","对付盐甲先用退潮，随后火球远攻、近身挥剑。"]
			for i in intro.size(): label(c+Vector2(0,i*52-155),intro[i],25,PAPER if i<3 else ICE)
			button(c+Vector2(0,211),"back","在白帆渡下船",296,72,true)
		"map":
			for road in C.PATHS:
				draw_line(point(Vector2(road[0],road[1])),point(Vector2(road[2],road[3])),Color("73afa6"),5,true)
			for key in a.session.SITES:
				var q=point(C.at(key))
				if key=="well": q+=Vector2(26,39)
				if key=="loom": q+=Vector2(-28,-28)
				if key=="first": q+=Vector2(36,-18)
				if key=="pool": q+=Vector2(43,13)
				if key=="second": q+=Vector2(-24,-18)
				if key=="port": q+=Vector2(-42,8)
				button(q,"go:"+key,C.SITES[key][1],133,58,key in ["cache","pool"] if s.sea.patrol=="" else key==g.sea.PATROLS[s.sea.patrol])
			draw_circle(point(p),9,ICE)
			draw_arc(point(p),13,0,TAU,24,GOLD,2,true)
			for i in 4:
				var k=s.sea.crew[i]
				var f=s.folk[k]
				if f.actor.pos.x>=125: button(c+Vector2(-300+200*i,237),"go:"+k,"寻 "+g.guild.tag(k),171)
				else: label(c+Vector2(-300+200*i,225),g.guild.tag(k)+" · 山外",21)
		"bag":
			label(c+Vector2(0,-151),"灯铢 %d     月盐 %d     干粮 %d     生命 %d"%( [s.reach.credit,s.sea.salt,s.food,s.p.hp] ),27)
			label(c+Vector2(0,-86),quest,24,ICE)
			label(c+Vector2(0,-24),"盐栈收价 %d 灯铢   ·   米汤摊可休息   ·   每次寄信随船卖一包盐"%g.sea.price(g),21)
			button(c+Vector2(-198,76),"eat","吃干粮",176)
			if at=="pool" and not s.done.has("sea_mail"): button(c+Vector2(0,76),"mail","寄信卖盐",176,62,true)
			if id!="": button(c+Vector2(198,76),"leave","离队",176)
			label(c+Vector2(0,180),s.sea.journal.front().left(30) if s.sea.journal else "潮声平静",21,GOLD)
		"more":
			for i in 6:
				button(c+Vector2((i%2-.5)*357,-106+int(i/2)*118),["save","reload","welcome","link","quality","back"][i],["保存旅程","读档","回看引导","连接模型","画质 · "+("省电" if a.low else "精细"),"继续探索"][i],308,80)
			label(c+Vector2(0,219),"第 %d 分钟   ·   岛民到访 %d 次   ·   %s"%[int(s.clock/60),s.sea.visits,network()],21,ICE)
		"talk":
			var f=s.folk[a.person]
			label(c+Vector2(0,-167),g.People.snapshot(g,a.person).role+"   ·   信任 "+str(f.trust.get("player",0))+"   ·   "+network(),22,ICE)
			label(c+Vector2(0,-105),a.talk_log.left(32),24)
			label(c+Vector2(0,-66),a.talk_log.substr(32,33),22)
			field(0,c+Vector2(-383,-21),594)
			button(c+Vector2(301,11),"send","发送",148)
			button(c+Vector2(-257,116),"ask","问打算",216)
			if f.has("shore") and f.shore.ready>s.clock and id=="": button(c+Vector2(0,116),"accept","接受提议",216,64,true)
			else: button(c+Vector2(0,116),"invite","邀去书房",216,64,true)
			button(c+Vector2(257,116),"trade","买行粮 · 1 铢",216)
			label(c+Vector2(0,214),"可以自由输入。对方也会拒绝或另提打算。",21,GOLD)
		"link":
			for i in 2: field(i,c+Vector2(-337,-139+84*i),674)
			label(c+Vector2(0,76),a.link.info.left(28) if a.link.info!="" else network(),22,ICE)
			button(c+Vector2(-146,158),"pair","验证连接",254,70,true)
			button(c+Vector2(146,158),"forget","断开并忘记",254,70)
			label(c+Vector2(0,243),"只填游戏令牌。"+("验证后由系统密钥库保管。" if a.link.available else "本次会话有效。"),19)

func network():
	return ("模型 · "+game.ai.model_name if game.ai.mode=="cloud" else "模拟网关" if game.ai.mode=="mock" else "本地规则")
func field(i,at,w):
	game.fields[i].position=at
	game.fields[i].size=Vector2(w,62)
func point(pos):
	return size*.5+Vector2((pos.x-156)*12.25,(pos.y-106)*9.6-16)
