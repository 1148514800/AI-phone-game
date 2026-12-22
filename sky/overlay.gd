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

func _draw():
	var g=game
	var c=size*.5
	buttons={"sword":size-Vector2(116,110),"magic":size-Vector2(110,259),"dash":size-Vector2(260,94),"use":size-Vector2(291,237),"align":Vector2(size.x-101,73)}
	var texts={"sword":"斩","dash":"闪避","magic":"蓝焰","use":"交谈" if g.phase==0 else "点灯" if g.phase==2 else "交付" if g.phase==3 else "买汤" if g.phase==4 and g.coin else "重来" if g.phase==4 else "提示","align":"回正"}
	var cam=g.cam
	var goal=g.goal()
	var p=g.hero.position
	if g.warning>0:
		for i in 48:
			var a=TAU*i/48
			var b=a+TAU/48
			var origin=g.beast.position*Vector3(1,0,1)
			var u=origin+3.85*Vector3(cos(a),0,sin(a))
			var v=origin+3.85*Vector3(cos(b),0,sin(b))
			if not cam.is_position_behind(u) and not cam.is_position_behind(v):
				draw_line(cam.unproject_position(u),cam.unproject_position(v),Color("ff513f"),7)
	if not cam.is_position_behind(goal):
		var pt=cam.unproject_position(goal+Vector3.UP*(1.66 if g.phase in [1,2] else 2.37))
		pt.y+=sin(g.t*3)*4
		if g.phase==1:
			label(pt-Vector2(0,20),"闪避！" if g.warning>0 else "守潮兽",23)
			bar(pt-Vector2(80,0),160,g.enemy/154.0,Color("ff8059"))
		else:
			draw_colored_polygon(PackedVector2Array([pt+Vector2(0,-17),pt+Vector2(11,0),pt+Vector2(0,17),pt+Vector2(-11,0)]),GOLD)
			label(pt-Vector2(0,36),"涟青" if g.phase!=2 else "潮灯",23)
	draw_rect(Rect2(34,32,270,98),PANEL)
	label(Vector2(169,56),"白帆试境   /   灯铢 %d"%g.coin,23,GOLD)
	bar(Vector2(56,82),225,g.hp*.01,Color("ff8c66"))
	bar(Vector2(56,104),225,g.energy*.01,ICE)
	var text=["过桥前，找涟青问路","穿过鸟居，击退守潮兽","走到蓝色的潮灯旁点灯","过桥找涟青交付潮芯","潮灯归航  ·  委托完成"][g.phase]
	draw_rect(Rect2(c.x-234,30,468,62),PANEL)
	label(Vector2(c.x,60),text+("    %d 步"%ceili(p.distance_to(goal)) if g.phase<4 else ""),25,GOLD)
	if g.show_until>g.t or g.phase==0 or g.phase==1:
		var hint=g.banner if g.show_until>g.t else ("左侧拖动行走，右侧滑动看四周。靠近后点交谈" if g.phase==0 else "蓝焰可远攻，近身按住斩。红圈亮起后点闪避")
		draw_rect(Rect2(c.x-308,105,616,47),PANEL)
		label(Vector2(c.x,128),hint,22)
	var base=g.start if g.finger>=0 else Vector2(163,size.y-139)
	draw_circle(base,87,Color("13253676"))
	draw_arc(base,85,0,TAU,56,PAPER,2)
	draw_circle(base+g.stick*56,31,Color("fff6ced0"))
	for key in buttons:
		var at=buttons[key]
		var active=key=="use" and g.phase!=1 and p.distance_to(goal)<3.1
		var radius=63 if key=="sword" else 39 if key=="align" else 51
		draw_circle(at,radius+3,PANEL)
		draw_circle(at,radius,GOLD if active else Color("ae5039") if key=="sword" else Color("17768c") if key=="magic" else PANEL)
		draw_arc(at,radius-3,0,TAU,44,ICE if key=="magic" else GOLD,2)
		label(at,texts[key],34 if key=="sword" else 22,PAPER if not active else Color("fffaf4"))
		var cd=g.spell/1.1 if key=="magic" else g.roll/.88 if key=="dash" else 0.0
		if cd>0: draw_arc(at,radius,0,TAU*cd,40,Color.WHITE,5)
	if g.recording or g.measured<=0: label(Vector2(size.x-243,54),"白帆岛",19)
	else: label(Vector2(size.x-239,54),"3D  ·  %d FPS"%roundi(g.measured),19)
