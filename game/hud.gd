extends Node2D
const Valley=preload("res://valley.gd")
const HERO=preload("res://actors/hero_face.png")
const XIA=preload("res://actors/xia_face.png")
const FONT=preload("res://NotoSansSC.ttf")
const INK=Color("132e38")
const PANEL=Color("102c37f4")
const PAPER=Color("fff4d7")
const GOLD=Color("ffd385")
const JADE=Color("83e7c7")
const PALE=Color("c0dad6")
const RUST=Color("c26343")
const TEAL=Color("246464")
const MODES={"follow":"同行","hold":"守位","retreat":"返驿","rescue":"救援","assist":"协助","idle":"待命","down":"倒地","home":"回营"}
var game
var g
var font=FontVariation.new()
var hits=[]
var size
var s
var p
var center
var safe=32.0
var low=0.0
var time=0.0

func setup(root):
	game=root
	g=root.g
	font.base_font=FONT
	font.variation_opentype={TextServerManager.get_primary_interface().name_to_tag("weight"):600}
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	z_index=5

func text(at,word,n=22,c=PAPER,centered=false,shadow=false,limit=0):
	word=str(word)
	var width=font.get_string_size(word,0,-1,n).x
	if limit>0 and width>limit:
		n=maxi(15,int(n*limit/width))
		width=font.get_string_size(word,0,-1,n).x
	var pos=(at+Vector2(-width*0.5 if centered else 0,n*0.36)).round()
	if shadow: draw_string_outline(font,pos,word,0,-1,n,6,Color("122932cf"))
	draw_string(font,pos,word,0,-1,n,c)

func box(r,color,rad=15,stroke=Color.TRANSPARENT,w=2):
	var style=StyleBoxFlat.new()
	style.bg_color=color
	style.set_corner_radius_all(rad)
	if stroke.a>0:
		style.border_color=stroke
		style.set_border_width_all(w)
	style.anti_aliasing=true
	draw_style_box(style,r)

func line(points,c,w=4):
	draw_polyline(PackedVector2Array(points),c,w,true)

func icon(at,id,k=1.0,c=PAPER):
	draw_set_transform(at,0,Vector2.ONE*k)
	match id:
		"attack":
			draw_colored_polygon(PackedVector2Array([Vector2(-10,4),Vector2(11,-18),Vector2(23,-22),Vector2(20,-10),Vector2(-4,11)]),c)
			line([Vector2(-19,0),Vector2(1,20)],GOLD,5)
			line([Vector2(-9,10),Vector2(-20,21)],c,6)
			line([Vector2(1,5),Vector2(16,-13)],Color("a06140"),2)
		"water":
			draw_colored_polygon(PackedVector2Array([Vector2(0,-21),Vector2(-12,1),Vector2(12,1)]),c)
			draw_circle(Vector2(0,6),13,c,true,-1,true)
			draw_arc(Vector2(0,5),8,1.7,3.3,12,Color("3582aa"),3,true)
		"ice":
			for j in 6:
				var v=Vector2.RIGHT.rotated(j*PI/3)
				draw_line(Vector2.ZERO,v*20,c,3,true)
				line([v*16+v.orthogonal()*6,v*10,v*16-v.orthogonal()*6],c,3)
		"dash":
			for i in [-7,7]: line([Vector2(i-9,-13),Vector2(i+6,0),Vector2(i-9,13)],c,6)
		"map":
			line([Vector2(-18,-12),Vector2(-6,-17),Vector2(6,-12),Vector2(18,-17),Vector2(18,12),Vector2(6,17),Vector2(-6,12),Vector2(-18,17),Vector2(-18,-12)],c,3)
			draw_line(Vector2(-6,-16),Vector2(-6,12),c,3)
			draw_line(Vector2(6,-12),Vector2(6,17),c,3)
		"journal":
			box(Rect2(-14,-17,28,34),Color.TRANSPARENT,4,c,3)
			draw_line(Vector2(-6,-16),Vector2(-6,16),c,3)
			draw_line(Vector2(0,-6),Vector2(8,-6),c,3)
		"pause":
			for i in [-6,6]: draw_line(Vector2(i,-13),Vector2(i,13),c,7)
		"eat":
			draw_colored_polygon(PackedVector2Array([Vector2(-17,11),Vector2(-16,1),Vector2(-6,-14),Vector2(4,-15),Vector2(17,4),Vector2(15,13),Vector2(-12,15)]),c)
			draw_rect(Rect2(-5,4,11,11),INK)
		"close":
			line([Vector2(-10,-10),Vector2(10,10)],c)
			line([Vector2(-10,10),Vector2(10,-10)],c)
	draw_set_transform(Vector2.ZERO)

func round_btn(at,r,id,col,k=1.0,down=false):
	hits.append([Rect2(at-Vector2.ONE*(r+5),Vector2.ONE*(r+5)*2),id])
	draw_circle(at+Vector2(0,4),r+2,Color("102531aa"),true,-1,true)
	draw_circle(at,r,INK if down else col,true,-1,true)
	draw_arc(at,r-3,0,TAU,64,Color("fae4adbb"),2,true)
	icon(at,id,k)

func button(at,w,title,id,primary=false,h=65):
	var r=Rect2(at-Vector2(w,h)/2,Vector2(w,h))
	hits.append([r,id])
	box(r,GOLD if primary else Color("234650"),12,Color("f9e3b040"),2)
	text(at,title,23,INK if primary else PAPER,true,false,w-18)

func avatar(at,tex,health,total,name_,ally=false):
	var r=31 if ally else 38
	var w=139 if ally else 193
	box(Rect2(at.x,at.y-r+3,w+22,2*r-6),Color("0d2737df"),18)
	draw_circle(at,r+1,INK,true,-1,true)
	draw_circle(at,r-2,JADE if ally else GOLD,true,-1,true)
	draw_circle(at,r-5,INK,true,-1,true)
	draw_texture_rect(tex,Rect2(at-Vector2.ONE*(r-9),Vector2.ONE*(r-9)*2),false)
	var x=at.x+r+8
	text(Vector2(x,at.y-11),name_,18 if ally else 20,PAPER)
	var bar=Rect2(x,at.y+5,w-r,8 if ally else 9)
	box(bar,Color("081d26"),4)
	bar.size.x*=health/float(total)
	if health>0: box(bar,JADE if ally else Color("f58662"),4)
	if not ally:
		text(Vector2(x+91,at.y-11),str(health)+" / 100",16,PALE,true)
		box(Rect2(x,at.y+18,w-r,5),Color("081d26"),3)
		box(Rect2(x,at.y+18,(w-r)*s.energy/100.0,5),GOLD,3)
	hits.append([Rect2(at.x-r,at.y-r,w+r+22,r*2),"team" if ally else "journal"])

func _draw():
	size=get_viewport_rect().size
	center=size/2
	s=g.s
	p=s.p.pos
	time=s.clock
	hits.clear()
	safe=32
	low=size.y-32
	if OS.get_name()=="Android":
		var region=DisplayServer.get_display_safe_area()
		var ratio=size.x/DisplayServer.screen_get_size().x
		safe=maxf(42,maxi(region.position.x,DisplayServer.screen_get_size().x-region.end.x)*ratio+8)
	if game.page=="title":
		title_screen()
		return
	if game.page=="": overlay()
	else: dialog()
	if game.remaining>0:
		var width=minf(size.x-60,808)
		var z=Vector2(center.x,141) if game.page=="" else Vector2(center.x,39)
		box(Rect2(z.x-width/2,z.y-24,width,48),Color("112b37ef"),16)
		text(z,game.message if game.message.length()<=42 else game.message.left(41)+"…",22,GOLD,true,false,width-32)

func overlay():
	avatar(Vector2(safe+40,59),HERO,s.p.hp,100,"旅人")
	avatar(Vector2(safe+35,144),XIA,s.x.hp,82,"夏芒 · "+(MODES[s.mode] if s.joined else "邀约"),true)
	if not game.ai.pending.is_empty(): button(Vector2(safe+102,220),201,"取消协商","cancel",false,57)
	var top=Vector2(center.x,54)
	box(Rect2(top-Vector2(179,38),Vector2(358,78)),Color("102a35da"),20,Color("fcdb904d"))
	text(top-Vector2(0,16),"—  "+g.map.area(p.y)+"  —",22,GOLD,true)
	var goal=g.target()
	var dir=p.direction_to(goal[1])
	var distance=int(p.distance_to(goal[1]))
	text(top+Vector2(-11,14),goal[0]+("   "+str(distance)+" 步" if not s.paid else ""),21,PAPER,true)
	if distance>2 and not s.paid:
		var z=top+Vector2(145,14)
		draw_colored_polygon(PackedVector2Array([z+dir*14,z-dir*9+dir.orthogonal()*9,z-dir*4,z-dir*9-dir.orthogonal()*9]),GOLD)
	hits.append([Rect2(top-Vector2(179,38),Vector2(358,78)),"map"])
	for i in 3: round_btn(Vector2(size.x-safe-35-i*80,55),33,["pause","journal","map"][i],PANEL,0.85)
	if g.vault.failed: text(Vector2(center.x,190),"未能保存，请检查存储空间",20,GOLD,true,true)
	for id in Valley.POINTS:
		var pt=Valley.POINTS[id][0]
		if pt.distance_to(p)<6:
			var pos=center+(pt-p)*48-Vector2(0,86)
			if pos.y>110: text(pos,Valley.POINTS[id][1],19,PAPER,true,true)
	if p.distance_to(s.x.pos)<7 and not s.joined:
		text(center+(s.x.pos-p)*48-Vector2(0,100),"夏芒",21,JADE,true,true)
	var j=game.base if game.joystick>=0 else Vector2(safe+122,low-108)
	draw_circle(j,88,Color("0c26375e"),true,-1,true)
	draw_arc(j,82,0,TAU,64,Color("fff3c58c"),2,true)
	for i in 4:
		var d=Vector2.RIGHT.rotated(PI*i/2)
		line([j+d*62+d.orthogonal()*8,j+d*70,j+d*62-d.orthogonal()*8],Color("fff8ddc0"),3)
	draw_circle(j+game.stick*56,34,Color("ffefceab"),true,-1,true)
	var a=Vector2(size.x-safe-76,low-83)
	round_btn(a,66,"attack",RUST,1.32,game.held>=0)
	round_btn(a+Vector2(-141,21),47,"dash",PANEL,1,s.dodge>0)
	if s.dodge>0: draw_arc(a+Vector2(-141,21),47,-PI/2,-PI/2+TAU*s.dodge/1.2,36,GOLD,5)
	round_btn(a+Vector2(-26,-137),46,"ice",Color("4677a0"),1.1)
	round_btn(a+Vector2(-138,-94),46,"water",Color("1f808b"))
	for i in 3: draw_circle(a+Vector2(-149+i*11,-66),3.6,Color.WHITE if i<s.water else INK)
	var meal=Vector2(safe+275,low-54)
	round_btn(meal,39,"eat",PANEL)
	text(meal+Vector2(27,25),str(s.food),19,GOLD,true,true)
	var objs=g.nearby()
	if objs.size():
		button(a+Vector2(-300,7),193,objs[game.nav_index%objs.size()][1],"use",true,71)
		if objs.size()>1: button(a+Vector2(-300,-73),191,"切换目标","cycle")
	var ford=g.ford_index()
	if s.get("vent_time",0)>0:
		text(center+Vector2(0,118),"泄压剩余 %d 秒   ·   去水尺取样"%ceili(s.vent_time),23,PAPER,true,true)
	elif g.near(Valley.POINTS.vent[0],3.5) and not s.sample:
		text(center+Vector2(0,118),"泄压槽   ·   引水后霜结",22,PAPER,true,true)
	if ford>=0:
		var hint="引水填槽，再用霜结" if not s.trough.has(ford) else "点击雪花，冻结水面"
		if s.ice.has(ford): hint="融化还剩 %d 秒"%ceili(s.ice[ford])
		text(center+Vector2(0,105),hint,22,PAPER,true,true)
	if s.p.hurt>0.52: draw_rect(Rect2(Vector2.ZERO,size),Color(1,0.14,0.03,0.15),false,26)

func title_screen():
	var tex=preload("res://summit.png")
	var dims=tex.get_size()
	dims*=maxf(size.x/dims.x,size.y/dims.y)
	draw_texture_rect(tex,Rect2(Vector2((size.x-dims.x)*0.84,(size.y-dims.y)*0.31),dims),false)
	var shade=Color(0.008,0.084,0.125,0.7)
	draw_polygon(PackedVector2Array([Vector2.ZERO,Vector2(size.x*0.56,0),Vector2(size.x*0.56,size.y),Vector2(0,size.y)]),PackedColorArray([shade,Color.TRANSPARENT,Color.TRANSPARENT,shade]))
	var at=Vector2(maxf(264,size.x*0.2),center.y)
	text(at-Vector2(0,151),"S N O W    G A R D E N     /     0 1",18,JADE,true,true)
	text(at-Vector2(0,75),"山 外 旅 人",82,PAPER,true,true)
	text(at+Vector2(0,12),"—   盛 夏 的 雪 园   —",27,GOLD,true,true)
	text(at+Vector2(0,78),"山脚的泉眼快干了。山顶，却下起了雪。",20,PAPER,true,true)
	button(at+Vector2(0,172),286,"走进折枝驿","begin",true,72)

func dialog():
	draw_rect(Rect2(Vector2.ZERO,size),Color("0617259e"))
	var id=game.page
	var wide=id=="map"
	var w=1040 if wide else 870
	var origin=center-Vector2(w/2,289)
	box(Rect2(origin,Vector2(w,578)),PANEL,22,Color("e7cb9166"),2)
	if id!="damaged":
		round_btn(origin+Vector2(w-53,52),32,"close",TEAL,0.93)
	if wide:
		atlas(origin)
		return
	var content=copy(id)
	text(origin+Vector2(45,55),content[0],32,GOLD)
	draw_line(origin+Vector2(46,101),origin+Vector2(w-45,101),Color("8edbc95c"),2)
	var y=143
	for word in content[1]:
		text(origin+Vector2(48,y),word,23,PAPER,false,false,w-96)
		y+=43
	if id in ["chat","network"]:
		for i in game.fields.size():
			game.fields[i].position=origin+Vector2(45,193+i*68)
			game.fields[i].size=Vector2(780,55)
	var actions=content[2]
	var rows=ceili(actions.size()/3.0)
	for i in actions.size():
		var cols=mini(3,actions.size()-int(i/3)*3)
		var width=790.0/cols
		button(origin+Vector2(40+width*(0.5+i%3),509-(rows-1-int(i/3))*79),width-12,actions[i][0],actions[i][1],actions[i].size()>2)
	
func atlas(o):
	text(o+Vector2(44,49),"行旅图   /   垂藤溪谷",29,GOLD)
	var at=o+Vector2(56,75)
	var d=3.68
	box(Rect2(at,Vector2(80,132)*d),Color("193839"),12)
	for q in g.map.roads:
		draw_rect(Rect2(at+Vector2(q)*d,Vector2.ONE*(d+0.5)),Color("b79363"))
	for q in g.map.water:
		var c=Color("4d95aa")
		if g.map.bridges.has(q) or g.map.spans.has(q) and g.map.open(Vector2(q)): c=GOLD
		draw_rect(Rect2(at+Vector2(q)*d,Vector2.ONE*(d+0.5)),c)
	for i in Valley.FORDS: draw_circle(at+i*d,6,Color("a9e9fc"))
	for key in Valley.POINTS:
		var pt=at+Valley.POINTS[key][0]*d
		draw_circle(pt,5,GOLD)
		if key in ["desk","valve","pipe","note","camp","frost","vent"]:
			text(pt+Vector2(9,-7),Valley.POINTS[key][1],16,PAPER,false,true)
	if s.joined: draw_circle(at+s.x.pos*d,6,JADE)
	draw_circle(at+p*d,9,INK)
	draw_circle(at+p*d,6,Color("ff7859"))
	var lines=["北   /   雪线遗址","在铜管和维护簿中任选一处查证，再去水尺。","同时查验两处，能多带一份补给。","","三道水关","浅蓝圆点为浅槽，先引水后霜结可临时通行。","金色桥面可常走，南北两岸均可填槽。","中段东边还有绞盘，转动后浮桥永久升起。","","朱红为你，青色为夏芒。黄点可调查。"]
	for i in lines.size(): text(o+Vector2(431,100+38*i),lines[i],22,GOLD if i in [0,4] else PAPER)
	button(o+Vector2(687,514),490,"回到旅途","close",true)

func copy(id):
	var opts=[]
	var clues=int(s.done.has("pipe"))+int(s.done.has("note"))
	match id:
		"pause":
			return ["旅途暂停",["盛夏的雪园   /   "+g.map.area(p.y),"本地行程  ·  %d 分 %02d 秒      存档序号  %d"%[int(time/60),int(time)%60,g.vault.seq],"当前目标    "+g.target()[0],"伙伴协商    "+("基础对话" if game.ai.url=="" else "已设置网关，按需请求")],[
			["操作说明","help"],["云端设置","network"],["开启声音" if game.muted else "静音","mute"],
			["保存行程","save"],["保存并退出","quit"],["继续旅途","close",1]]]
		"network":
			return ["云端协商",["仅填自建网关和测试令牌。连接后，商量和撤退提醒会发送近期经历。"],[["返回","pause"],["应用设置","connect",1]]]
		"chat":
			return ["和夏芒商量",["规则对话支持跟随、守位、开机关或撤回。云端仅提议行动。"],[["返回","team"],["发送并继续","send",1]]]
		"invite":
			if s.paid: return ["夏芒",["霜晶已经交接。这趟可以一起去看看没走过的路。"],[["继续独行","close"],["结伴探索","join",1]]]
			if s.sample and not s.paid: return ["夏芒",["先去柜台交接手上的霜晶吧，下次我想和你一起调查。"],[["好","close",1]]]
			return ["夏芒   /   勘察学徒",["“我想亲手查清山泉为什么变细。先看看回水管，","  再上雪线取霜晶，带回柜台登记。你愿意跟我去吗？”","","共同署名时我保管样本。选归驿，便留给驿站。","谁的体力降到约定值，我都会提醒。我们随时能撤。"],[
			["分配 · "+("共同署名" if game.share else "样本归驿"),"pledge"],["撤退线 · "+str(game.limit),"limit"],
			["独自出发","solo"],["约好，一起走","join",1]]]
		"team":
			opts=[["会合跟随","follow"],["原地守卫","hold"],["先行返驿","retreat"],["商量","chat"],["全队撤回","check"]]
			if g.can_assist(): opts.append(["协助绞盘","assist",1])
			elif g.at_desk() and g.together(4) and not (s.sample and not s.paid): opts.append(["在驿站分开","leave"])
			var history="我想独立完成一次水路勘察，先看证据。"
			for e in s.events:
				if e.xia: history="记得  ·  "+e.text
			if s.x.hp<=0: opts=[["全队撤回","check"],["我去救她","close",1]]
			return ["夏芒   /   "+MODES[s.mode],["信任  %+d     体力  %d / 82     相隔 %d 步"%[s.trust,s.x.hp,int(s.x.pos.distance_to(p))],"目标  ·  "+("继续勘察" if s.paid else "验证回水故障")+"     "+s.pledge+"     撤退线 "+str(s.limit),history,"分歧  ·  "+(s.conflict if s.conflict else "暂无"),game.ai_line.left(44),game.ai_line.substr(44)],opts]
		"journal":
			var lines=["霜晶  %d    矿石  %d    干粮  %d    水囊  %d / 3    证据  %d / 2"%[int("frost" in s.pack),s.pack.size()-int("frost" in s.pack),s.food,s.water,clues]]
			for i in range(game.scroll,mini(game.scroll+5,s.events.size())):
				var e=s.events[-1-i]
				lines.append("%02d:%02d   %s   %s"%[int(e.time/60),e.time%60,"同行" if e.xia else "独行",e.text])
			opts=[["行旅图","map"],["操作说明","help"],["全队撤回","check"]]
			if game.scroll>0: opts.append(["更近","newer"])
			if s.events.size()>game.scroll+5: opts.append(["更早","older"])
			return ["手记   /   "+g.target()[0],lines,opts]
		"help": return ["行路指南",["左半屏拖动行走，右下长按剑攻击，双箭头闪避。","水滴引水，雪花霜结。先湿润，再冻结敌人或浅槽。","河边可直接引水，远处消耗水囊。饭团恢复 42 体力。","木桥可常走。头顶菱形处靠近调查，点击目标栏可看图。","点夏芒头像分工。伙伴倒地靠近救援，需消耗干粮。","点书本查看手记或撤回。倒地会留下矿石，霜晶随身。","桌面  WASD 行走   J 攻击   空格闪避   Q / R 施法   E 互动"],[["明白了","close",1]]]
		"desk":
			if s.sample and not s.paid:
				opts=[["样本留驿","station"]]
				if s.joined: opts.append(["交夏芒并共同署名","joint",1])
				return ["回程交接   /   霜晶 × 1",["本次约定    "+(s.pledge if s.joined else "独行"),"交接后获得干粮和一次术式研习。署名决定样本归属。","若与约定不符，夏芒会记得这次分歧。交接后不可重领。"],opts]
			if s.paid and s.upgrade=="": return copy("end")
			return ["折枝驿   /   柜台",["应急水窖还满着，随时可以回来补给。","去北面的水尺取霜晶。回水铜管和旧维护簿能帮你查证。" if not s.paid else "调查已归档。"+("样本由夏芒保管。" if s.share else "样本已留在柜台。"),"可继续探索这段山谷。" if s.paid else "出发前可以邀请东边的夏芒。"],[["行旅图","map"],["休整补给","rest",1]]]
		"check": return ["撤回折枝驿",["带回伙伴与全部随身物品，结束当前操作。","已开通的浮桥、线索和约定会保留。"],[["继续探索","close"],["确认撤回","withdraw",1]]]
		"lost": return ["醒来时，身边是熟悉的驿站",["这次没能撑住，掉落的矿石可以回现场找回。","关键样本和调查记录仍在。可以整备后再出发。"],[["查看手记","journal"],["起身","close",1]]]
		"valve":
			opts=[["亲自操作","handle",1]]
			if g.can_assist(): opts.append(["交给夏芒","assist",1])
			return ["支渠绞盘",["留在附近转动三秒，受击会暂时停手。","撑住就能升起东侧浮桥，回来的时候也能走。","还可去西边走木桥，或在中央浅槽结冰。"],opts]
		"frost": return ["霜晶水尺",["刻线附近积着冰渣，尺身下半截却没有一道新水痕。","冷却支管还在取水，回水却滞在高处。","取下这枚结晶，再回折枝驿登记就能证实我们的推测。","两处线索互相印证，额外获得干粮。" if clues==2 else "另一处记录尚未查验。现在取样，或先去找齐证据。"],[["再看看","close"],["采集霜晶","take",1]]]
		"end": return ["远征完成   /   "+s.route,["回水停滞的证据已登记。修复主闸还要等下一次远征。","证据  %d / 2     夏芒信任  %+d      东侧浮桥  %s"%[clues,s.trust,"已通" if s.done.has("valve") else "未开"],"夏芒保管霜晶，你们在报告上签下了两个人的名字。" if s.share else "驿站收下样本，水路记录留在柜台。","选一项研习。远引增加对敌施法距离，延时让冰桥更持久。"],[["引水 · 远引","learn_water",1],["霜结 · 延时","learn_ice",1]]]
		"damaged": return ["没有可读的快照",["已停止写入，原有档案仍保留。请备份后检查存储。"],[]]
	var lore={
	"pipe":["回水铜管","下缘的锈痕顺坡朝南。过去这里有很急的水流。","铜管现在是空的，进水支管却仍在颤动。去北面查水尺。"],
	"note":["旧维护簿","『引泉制冷，余水经回闸归山下。』末页记有卡闸报修。","原来是为保护高处的种园。去雪线水尺看看有没有结霜。"],
	"view":["旧观景台","盛夏的云影从山脊移过。只有育种庭的屋瓦一片雪白。","冻雾从破裂的冷却支管冒出来，像一条倒流的河。"],
	"sign":["踏水而行","站在浅槽边，先点水滴引水，再点雪花霜结。","冰桥维持十二秒，闪烁时快上岸。西边木桥一直通行。"],
	"sign2":["支渠岔口","西边旧桥有棘藤，东边绞盘旁常有岩背兽出没。","中间浅槽可引水结冰。绞盘能让东边浮桥永久升起。"],
	"cache":["山客的行囊","找到两份干粮。棘藤吐刺前会朝你亮出一道红线。","躲过第一轮再接近，或先引水，接霜结打断它。"],
	"berry":["山莓","酸得让人清醒。山莓已收好，可当干粮吃。","附近松林有岩背兽，注意冲锋前的红线。"],
	"missing":["水尺旁的碎冰","还缺对照记录。去西南找维护簿，或往南查回水铜管。","点击行旅图可找到它们的位置。"],
	"pressure":["水压不稳   /   三种取样办法","去西南的泄压槽引水再霜结，趁冰没融化回来取样。","也可以消灭水尺的三只守兽，或查齐铜管与维护簿对照刻度。"],
	"vent":["泄压槽   /   霜结窗口","先点水滴引入槽边泉水，再点雪花封住泄漏。","冰封持续十六秒。向东北走，趁水压稳定取下水尺上的霜晶。"],
	"result":["水尺已查验","调查已归档。这里的霜晶已经取过了。",""] if s.paid else ["霜晶已收好","沿原路回驿，在柜台完成交接。记得等夏芒跟上。","需要紧急返回时，也可从手记选择撤回。"]}
	var item=lore[id]
	return [item[0],[item[1],item[2]],[["行旅图","map"],["继续","close",1]]]
