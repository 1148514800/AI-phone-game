extends Node2D
const Dawn=preload("res://dawn.gd")
var lesson=[]
const Valley=preload("res://valley.gd")
const MAGIC={"spike":["冰锥",Color("2c7599")],"quake":["地脉",Color("97582d")],"fire":["火球",Color("af392a")],"bolt":["连雷",Color("5145a4")],"gale":["风刃",Color("14796d")]}
var route_cache=[]
var route_time=-1.0
var route_goal=Vector2.ZERO
var route_flags=[]
var route_distance=0
var HERO=preload("res://traveler512.gd").portrait()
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
const MODES={"cover":"掩护","scout":"勘察","gather":"采集","follow":"同行","hold":"守位","retreat":"返驿","rescue":"救援","assist":"协助","idle":"待命","down":"倒地","home":"回营"}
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
var boxes={}
var top_pad=0.0
const GLYPHS=preload("res://tiles/Controls574.png")
const SKIN={"attack":0,"dash":1,"eat":2,"fire":4,"bolt":5,"gale":6,"spike":7,"quake":8,"water":9,"ice":10}
const STRIP={"study_magic":[27,"术典"],"rumors":[28,"传闻"],"sea_book":[29,"海图"],"trails56":[30,"寻迹"],"ledger":[31,"运单"]}
const GUIDE=["map","journal","pause"]

func symbol(index,at,diameter):
	var rect=Rect2((at-Vector2.ONE*diameter*.5).round(),Vector2.ONE*diameter)
	draw_texture_rect_region(GLYPHS,rect,Rect2((index%8)*144,(index>>3)*144,144,144))

func trail_keys(compact):
	var y=231+top_pad
	if game.ai.party_busy():
		button(Vector2(safe+82,y),164,"取消协商","cancel",false,59)
		return
	var freight=s.navigation=="freight" or (s.has("econ") and g.society.busy(g,"player"))
	var keys=["trails56"] if compact else ["study_magic","rumors","sea_book","ledger" if freight else "trails56"]
	var origin=Vector2(safe,y-33)
	box(Rect2(origin,Vector2(68*keys.size(),66)),Color("102f3adb"),16,Color("b9e3d561"),1)
	for i in keys.size():
		var key=keys[i]
		var at=origin+Vector2(i*68+34,33)
		hits.append([Rect2(at-Vector2(34,36),Vector2(68,72)),key])
		var active=(key=="sea_book" and s.navigation=="sea") or (key=="trails56" and s.navigation in ["wild","current"]) or key=="ledger"
		if active: box(Rect2(at-Vector2(31,30),Vector2(62,60)),Color("296360"),12,Color("ffcc7ccc"),2)
	for i in keys.size(): symbol(STRIP[keys[i]][0],origin+Vector2(i*68+34,18),36)
	for i in keys.size():
		var key=keys[i]
		var field=s.get("currents",{}).get("open",{}) if key=="trails56" else {}
		var label=STRIP[key][1]
		if field:
			var badge=origin+Vector2(i*68+56,10)
			draw_circle(badge,7,Color("142634"))
			draw_circle(badge,5,Color(g.currents.UI.HUE[field.k]))
			if field.phase=="offer": label="邀约"
		text(origin+Vector2(i*68+34,49),label,20,Color("ffda8a") if field else PAPER,true)

func navigation():
	var origin=Vector2(size.x-safe-218,17+top_pad)
	box(Rect2(origin,Vector2(218,65)),PANEL,19,Color("cbe7cf63"),1)
	for i in 3:
		var at=origin+Vector2(37+i*72,32)
		hits.append([Rect2(at-Vector2(36,37),Vector2(72,74)),GUIDE[i]])
		symbol(24+i,at,48)

var widths={}
func measure(word,n):
	# Static button labels, map captions and repeated overlays share shaped widths.
	# Bound both the number and the length of cached strings.
	if word.length()>34: return font.get_string_size(word,0,-1,n).x
	if widths.size()>384: widths.clear()
	var entry=widths.get(word)
	if entry!=null and entry.y==n: return entry.x
	var w=font.get_string_size(word,0,-1,n).x
	widths[word]=Vector2(w,n)
	return w

func setup(root):
	game=root
	g=root.g
	font.base_font=FONT
	font.variation_opentype={TextServerManager.get_primary_interface().name_to_tag("weight"):600}
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	z_index=5

func text(at,word,n=22,c=PAPER,centered=false,shadow=false,limit=0):
	word=str(word)
	var width=measure(word,n) if centered or limit>0 else 0
	if limit>0 and width>limit:
		n=maxi(17,int(n*limit/width))
		width=measure(word,n)
		if width>limit:
			var a=0
			var b=word.length()
			while a+1<b:
				var mid=(a+b)>>1
				if measure(word.left(mid)+"…",n)<=limit: a=mid
				else: b=mid
			word=word.left(a)+"…"
			width=measure(word,n)
	var pos=(at+Vector2(-width*0.5 if centered else 0,n*0.36)).round()
	if shadow: draw_string_outline(font,pos,word,0,-1,n,6,Color("122932cf"))
	draw_string(font,pos,word,0,-1,n,c)

func box(r,color,rad=15,stroke=Color.TRANSPARENT,w=2):
	# Shared immutable styles. The destination rectangle is per draw, not per style.
	var key=Vector4i(color.to_rgba32(),stroke.to_rgba32(),rad,int(w))
	var style=boxes.get(key)
	if style==null:
		style=StyleBoxFlat.new()
		style.bg_color=color
		style.set_corner_radius_all(rad)
		if stroke.a>0:
			style.border_color=stroke
			style.set_border_width_all(w)
		if boxes.size()>=128: boxes.clear()
		boxes[key]=style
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
		"fire":
			draw_colored_polygon(PackedVector2Array([Vector2(-19,6),Vector2(-14,-10),Vector2(-10,-4),Vector2(-4,-25),Vector2(6,-16),Vector2(10,-6),Vector2(16,-13),Vector2(19,5),Vector2(13,15),Vector2(0,21),Vector2(-14,16)]),Color("ffb33c"))
			draw_colored_polygon(PackedVector2Array([Vector2(-10,9),Vector2(0,-10),Vector2(9,9),Vector2(5,16),Vector2(0,18),Vector2(-6,16)]),Color("fffde4"))
		"bolt":
			draw_colored_polygon(PackedVector2Array([Vector2(2,-23),Vector2(16,-23),Vector2(4,-3),Vector2(17,-3),Vector2(-10,24),Vector2(-3,5),Vector2(-17,5)]),Color("fff5a2"))
		"gale":
			for i in 3:
				var y=(i-1)*11
				line([Vector2(-18+4*i,y+5),Vector2(3,y),Vector2(18-i*3,y-8)],Color("b0ffe0"),5)
		"spike":
			for i in range(-1,2):
				var tip=Vector2(i*19,abs(i)*7-24)
				var base=Vector2(i*8,17)
				draw_colored_polygon(PackedVector2Array([tip,base-Vector2(7,5),base+Vector2(0,4),base+Vector2(7,-5)]),Color("abf4ff"))
				draw_line(tip,base,Color.WHITE,2)
		"quake":
			for i in range(-1,2):
				var x=i*14
				var h=-22+abs(i)*12
				draw_colored_polygon(PackedVector2Array([Vector2(x-6,12),Vector2(x-5,h+5),Vector2(x+2,h),Vector2(x+6,h+6),Vector2(x+5,12)]),Color("ffd67f"))
			line([Vector2(-20,15),Vector2(-4,15),Vector2(0,20),Vector2(6,15),Vector2(20,15)],Color("fff5d4"),3)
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
	if id in SKIN:
		var variant=3 if id=="eat" and col!=PANEL else SKIN[id]
		symbol(variant+(11 if down else 0),at,roundi(r*2.11))
		return
	draw_circle(at+Vector2(0,4),r+2,Color("102531aa"),true,-1,true)
	draw_circle(at,r,INK if down else col,true,-1,true)
	if down: draw_arc(at,r+1,0,TAU,48,JADE,3,true)
	draw_arc(at,r-3,0,TAU,64,Color("fae4adbb"),2,true)
	icon(at,id,k)

func button(at,w,title,id,primary=false,h=65):
	var r=Rect2(at-Vector2(w,h)/2,Vector2(w,h))
	hits.append([r,id])
	box(Rect2(r.position+Vector2(0,3),r.size),Color("0c2029aa"),13)
	box(r,GOLD if primary else Color("1b434e"),13,Color("f9e3b080") if primary else Color("8ddbcc68"),2)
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
	top_pad=0
	low=size.y-32
	if OS.get_name()=="Android":
		var region=DisplayServer.get_display_safe_area()
		var ratio=size.x/DisplayServer.screen_get_size().x
		if region.has_area():
			top_pad=maxf(0,region.position.y*ratio-9)
			safe=maxf(42,maxi(region.position.x,DisplayServer.screen_get_size().x-region.end.x)*ratio+8)
			low-=clampf((DisplayServer.screen_get_size().y-region.end.y)*ratio-20,0,64)
	lesson=game.opening.step(g) if game.opening.focus(g) else []
	if game.page=="overture":
		Dawn.scene(self)
		return
	if game.page=="title":
		title_screen()
		return
	if game.page=="":
		Dawn.atmosphere(self)
		overlay()
		if lesson: Dawn.trail(self,lesson)
		else:
			g.radio.draw(self)
			if time>=g.wild.until and game.opening.overheard(g) and g.scout.speech_until<=time and g.guild.watch=="":
				text(center+Vector2(0,100),game.opening.greeting,20,JADE,true,true,530)
	else: dialog()
	if g.vault.failed and lesson: text(Vector2(center.x,242),"未能保存，请检查存储空间",20,GOLD,true,true)
	if game.remaining>0 and (game.page=="" or g.vault.failed or game.page in ["pause","desk","invite","exchange","research59"] or game.page.begins_with("way_") or game.page.begins_with("study_") or game.page.begins_with("folk_")):
		var width=minf(size.x-60,minf(820,maxf(300,font.get_string_size(game.message,0,-1,22).x+64)))
		var z=Vector2(center.x,134) if game.page=="" else Vector2(center.x,39)
		if game.page=="" and lesson:
			z.y=193
			if lesson[5]==3 and g.enemy(p,9)!=null: z.y=center.y+129
		if game.page=="" and g.radio.active(g): z.y=253
		if game.page=="": z.y+=top_pad
		if game.page=="" and g.combat.boss.nearby(g)!=null: z.y=210
		if game.page=="" and game.message.begins_with("走近捡矿石"):
			z.y=center.y+135
		box(Rect2(z.x-width/2,z.y-24,width,48),Color("112b37ef"),16)
		text(z,game.message if game.message.length()<=42 else game.message.left(41)+"…",22,GOLD,true,false,width-32)

func guidance():
	if s.meal_cd<=0 and s.food>0 and (s.energy<24 or s.p.hp<47): return "点干粮同时恢复生命和精力"
	var mode=game.atlas.kind(g)
	if mode=="current":
		var e=s.currents.open
		if e.scan and e.k=="wake": return "护送引火 · 余%d秒"%maxi(0,ceili(e.get("ember",s.clock)-s.clock))
		if e.signed: return "约好与"+g.guild.tag(e.lead)+"合勘 · "+("在终点会合" if e.scan else "先核对痕迹")
		return g.currents.TITLE[e.k]+" · 靠近后点金色按钮"
	if mode=="voyage": return g.voyages.guide(g)
	if mode=="wild":
		var k=s.wild.pin
		if s.wild.trails[k].step==3 and g.near(g.target()[1],9):
			var mob=g.by_id("wild_"+k)
			return g.wild.NAME[k]+"  %d · "%mob.hp+g.wild.hint(g,k)
		return g.wild.hint(g,k)
	if mode=="sea": return g.sea.hint(g)
	if mode=="echo": return "循铃前行 · 靠近后点金色按钮"
	if mode=="freight": return game.board.ledger.guide(g)
	if mode=="saga": return game.board.chronicle.guide(g)
	if mode=="study": return "信物在发光 · 靠近法书补全余篇" if g.study.Margins.open_book(s,s.study.pin) else "到达后点金色按钮 · 多个目标可切换"
	if mode=="east": return g.reach.hint(g)
	if s.market.team!="" and g.guild.actor(s,s.market.team).hp<=0: return "靠近"+g.guild.tag(s.market.team)+"救援，或在手记中撤回"
	if mode=="team": return "跟上队友，协助清敌，回到柜台领口粮" if s.folk[s.market.team].jobs else "同行中 · 可在行旅图选择目的地"
	if mode=="person":
		var who=s.market.track
		if g.in_reach(g.guild.actor(s,who).pos,2.4): return "已到身旁 · 点金色按钮交谈"
		return g.guild.tag(who)+" · "+g.guild.state(g,who)
	if mode=="quest": return "公会委托 · "+g.target()[0]
	if not s.joined and s.market.team=="" and g.council.blocked(g,"xia"): return "夏芒要歇一会儿，你可以先去北门"
	if not s.joined and s.market.team=="" and not g.near(s.x.pos,9) and p.y>115: return "夏芒已动身，点公会可追踪或旁观"
	var gate=g.by_id("gate")
	if not s.get("moved") and not s.joined and s.market.team=="" and not s.paid and p.distance_to(g.HOME)<0.8:
		return "左手拖动，向右上走到夏芒身边"
	if not s.joined and s.market.team=="" and not s.get("solo",false) and not s.sample and g.in_reach(s.x.pos,2.4):
		return "点夏芒可互学魔法，也可以独自北行"
	if gate!=null and gate.hp>0 and p.y>=109 and g.in_reach(gate.pos,7.8):
		return "点火球自动瞄准，亮红线时向侧面闪避"
	if not s.done.has("storm") and p.y<102 and p.y>=96 and g.near(Valley.POINTS.storm[0],6):
		return "靠近金色宝箱，学会连雷"
	if g.ore()>=2 and s.power==0 and g.at_desk(): return "在柜台用两块矿石强化剑与魔法"
	if s.joined and s.x.hp<=0: return "靠近夏芒救援，或在手记中撤回"
	for effect in s.effects:
		if effect.kind=="block": return "正面有盾！绕到侧面或用火球"
	return ""

static func ford_hint(state,pos,goal,kind):
	return kind in ["wild","story","voyage"] and state.done.has("storm") and not state.ice.has(0) and pos.y>=106 and pos.y<123 and absf(pos.x-39)<8 and goal.y<=101 and goal.x<=65 and goal.x>=22

func route(goal):
	if route_time>time or route_time+0.35<time or route_goal!=goal.round() or route_flags!=g.map.flags or (route_cache and p.distance_squared_to(route_cache[0])>4):
		route_time=time
		route_goal=goal.round()
		route_flags=g.map.flags.duplicate()
		game.atlas.update_path(g,p,goal)
		route_cache=game.atlas.path
		route_distance=game.atlas.last_walk
	if route_cache.size()>=4 and p.distance_to(goal)>4:
		# Do not aim through a hedge around a blind bend.
		for i in range(mini(5,route_cache.size()-1),0,-1):
			var next=Vector2(route_cache[i])
			if g.clear(p,next) and p.distance_to(next)>.5: return next
		return Vector2(route_cache[1])
	return goal

func spell_key(at,id):
	var data=MAGIC[id]
	var ready=s.spell_cd<=0.01 and s.energy>=g.combat.cost(g,id)
	var r=51 if id=="fire" else 48
	if ready and id=="fire" and p.y>=109 and g.enemy(p,8)!=null:
		draw_arc(at,r+6+sin(time*5)*3,0,TAU,42,GOLD,4,true)
	round_btn(at,r,id,data[1],1.08,not ready)
	if s.spell_cd>0:
		draw_arc(at,r-1,-PI/2,-PI/2+TAU*(1-s.spell_cd/s.spell_total),40,GOLD,5)
	if g.study.advanced(g,"player",id): draw_arc(at,r+2,0,TAU,40,GOLD,3,true)
	text(at+Vector2(0,r-15),data[0]+" "+str(g.combat.cost(g,id)),20,PAPER,true,true)

func vitals():
	var o=Vector2(safe,15+top_pad)
	box(Rect2(o,Vector2(302,85)),PANEL,21,Color("acd8d543"))
	draw_circle(o+Vector2(41,42),34,GOLD)
	draw_circle(o+Vector2(41,42),31,INK)
	draw_texture_rect(HERO,Rect2(o+Vector2(13,14),Vector2(56,56)),false)
	for i in 2:
		var value=s.p.hp if i==0 else floori(s.energy)
		var color=Color("ff9673") if i==0 else Color("77e1da")
		var at=o+Vector2(86,26+i*33)
		text(at,"生命" if i==0 else "精力",19,PAPER)
		box(Rect2(at+Vector2(45,-5),Vector2(110,10)),Color("081d26"),4)
		if value>0: box(Rect2(at+Vector2(45,-5),Vector2(1.1*value,10)),color,4)
		text(at+Vector2(182,0),value,19,color,true)
	hits.append([Rect2(o,Vector2(302,85)),"journal"])

func afterglow():
	# At a failed audit the faded ring is a trailhead, not the repair.
	# Keep the task pin unchanged and fade the clue away from the site.
	var w=g.currents
	for k in s.currents.after:
		var f=s.currents.after[k]
		if f.won or not w.relief.active(g,k): continue
		var site=w.SITES[k][2+f.v][1]
		if p.distance_to(site)>4.8: continue
		var dir=p.direction_to(w.relief.POINT[k])
		var tip=center+dir*97
		var arm=dir.orthogonal()*9
		var path=[tip-dir*11-arm,tip,tip-dir*11+arm]
		line(path,Color("102b37"),8)
		line(path,GOLD,4)
		var label="补救 · "+w.relief.hint(g,k)
		var origin=center-Vector2(0,149)
		box(Rect2(origin-Vector2(204,22),Vector2(408,44)),PANEL,12,GOLD)
		text(origin,label,20,GOLD,true,false,387)
		return

func moon_key():
	if s.echo.solved:
		var r=g.echo
		var active=r.until>time
		var cd=ceili(maxf(0,(r.until if active else r.ready)-time))
		var target=Vector2(safe+64,306+top_pad)
		button(target,128,("折返 " if active else "月返 ")+(str(cd) if cd else ""), "echo_cast",active,62)

func overlay():
	if lesson:
		vitals()
		moon_key()
		route(lesson[1])
		hits.append([Rect2(center.x-248,15+top_pad,496,84),"map"])
		for i in 2: button(Vector2(size.x-safe-53-i*114,54+top_pad),104,["暂停","地图"][i],["pause","map"][i],false,70)
		input_pad()
		return
	game.board.names(self)
	game.board.overlay(self)
	if g.guild.watch!="": return
	vitals()
	if s.has("saga") and s.saga.team.get("player",false):
		game.board.chronicle.squad(self)
	elif s.market.team!="":
		var name_=s.market.team
		var leader=g.guild.actor(s,name_)
		avatar(Vector2(safe+35,136+top_pad),game.board.FACES[name_],leader.hp,108 if name_=="shi" else 82 if name_=="xia" else 90,g.guild.tag(name_)+(" · 领路" if s.folk[name_].jobs else " · 同行"),true)
	else: avatar(Vector2(safe+35,136+top_pad),game.board.likeness(g,"xia"),s.x.hp,82,"夏芒 · "+(MODES.get(s.mode,"同行") if s.joined else "在外" if s.folk.xia.jobs.size() else "邀约"),true)
	var compact=g.enemy(p,7)!=null or s.navigation=="wild" and p.distance_to(g.target()[1])<=9
	trail_keys(compact)
	if not compact and s.currents.after: afterglow()
	moon_key()
	var top=Vector2(center.x,54+top_pad)
	box(Rect2(top-Vector2(202,38),Vector2(404,78)),Color("102a35e8"),20,Color("fcdb904d"))
	var label=game.atlas.kind(g)
	text(top-Vector2(0,16),game.atlas.KIND[label]+"   /   "+g.map.area(p),20,game.atlas.TINT[label],true)
	var goal=g.target()
	for foe in s.monsters:
		if foe.has("wild") and foe.hp>0 and g.near(foe.pos,9):
			var hp=Rect2(top+Vector2(-162,39),Vector2(324,8))
			draw_rect(hp,INK)
			draw_rect(Rect2(hp.position,Vector2(hp.size.x*float(foe.hp)/foe.max_hp,8)),GOLD if foe.get("shell57",0)>0 else Color("ff8666"))
			for percent in [.34,.68]: draw_rect(Rect2(hp.position+Vector2(percent*hp.size.x-2,0),Vector2(4,8)),INK)
			break
	# Once the player has learned the crossing, point at the real south
	# bank until an ice bridge exists. The atlas keeps the dry route.
	var shortcut=ford_hint(s,p,goal[1],label)
	if shortcut: goal=["浅槽捷径 · "+("霜结" if s.trough.has(0) else "引水"),Vector2(39,107)]
	var guide=route(goal[1])
	var dir=p.direction_to(guide)
	var distance=route_distance if route_cache else roundi(p.distance_to(goal[1]))
	text(top+Vector2(-11,14),goal[0]+(("   " if route_cache else "   直线 ")+str(distance)+" 步" if distance>2 else ""),22,PAPER,true,false,308)
	if distance>2 and not dir.is_zero_approx():
		var z=top+Vector2(168,14)
		draw_colored_polygon(PackedVector2Array([z+dir*14,z-dir*9+dir.orthogonal()*9,z-dir*4,z-dir*9-dir.orthogonal()*9]),GOLD)
		if g.enemy(p,6)==null:
			var pin=center+dir*minf(145.0,p.distance_to(guide)*48.0)
			pin+=dir*4*sin(time*4)
			for i in 2:
				var v=pin-dir*i*13
				line([v-dir*10+dir.orthogonal()*12,v,v-dir*10-dir.orthogonal()*12],INK,7)
				line([v-dir*10+dir.orthogonal()*12,v,v-dir*10-dir.orthogonal()*12],GOLD,4)
	hits.append([Rect2(top-Vector2(202,38),Vector2(404,78)),"map"])
	if game.remaining<=0 and g.combat.boss.nearby(g)==null and not g.radio.active(g):
		var hint="浅槽引水、霜结可近渡 · 地图保留西桥路" if shortcut else guidance()
		if not game.opening.focus(g):
			var enemy=g.enemy(p,7)
			if enemy!=null and enemy.warn>0:
				if enemy.get("breed","")=="moth": hint="展翅蓄势 · 侧移出扇面，或用风刃折翼" if "gale" in s.skills else "展翅蓄势 · 横移到扇面外"
				elif not enemy.thorn: hint="侧闪引它撞壁，趁眩晕追击"
			elif enemy==null:
				for key in g.currents.road.POST:
					var d=p.distance_to(g.currents.road.POST[key])
					if d<6 and d>2.2 and key not in s.currents.stones: hint="路旁有三簇微光，近看像是刻痕"
		if time<g.wild.until and not g.radio.active(g): hint=g.wild.line
		for boss in s.monsters:
			if boss.hp>0 and boss.get("shell57",0)>0 and g.near(boss.pos,10):
				hint=g.wild.counter_hint(boss)
				break
		if hint!="":
			var w=minf(size.x-2*safe-324,font.get_string_size(hint,0,-1,22).x+52)
			box(Rect2(center.x-w/2,106+top_pad,w,45),PANEL,17,Color("ffcf7760"))
			text(Vector2(center.x,128+top_pad),hint,22,PAPER,true,false,w-32)
	if s.joined or s.market.team!="":
		if not (s.has("saga") and s.saga.team.get("player",false)):
			text(Vector2(safe+244,138+top_pad),("云端" if game.ai.mode=="cloud" and not game.ai.blocked() and (game.ai.direct==null or game.ai.pool.autonomous(game.ai)) else "模拟" if game.ai.mode=="mock" else "本地"),18,JADE,true,true,63)
		if s.joined and not g.radio.active(g) and g.combat.boss.nearby(g)==null and time<g.scout.speech_until and g.scout.last_phrase!="" and s.x.hp>0 and game.remaining<=0:
			var bubble=Vector2(center.x,202+top_pad)
			var w=minf(size.x-2*safe-560,measure(g.scout.last_phrase,20)+144)
			box(Rect2(bubble-Vector2(w/2,23),Vector2(w,46)),Color("102e37ed"),19,JADE)
			text(bubble,"夏芒   "+g.scout.last_phrase,20,JADE,true,false,w-24)
	navigation()
	if g.vault.failed: text(Vector2(center.x,190),"未能保存，请检查存储空间",20,GOLD,true,true)
	for k in g.echo.pos:
		var place=g.echo.pos[k]
		if place.distance_squared_to(p)>38: continue
		var z=center+(place-p)*48-Vector2(0,157)
		if z.y>166 and z.x>safe+280 and z.x<size.x-safe-170:
			text(z,g.echo.SITES[k][1],20,JADE if k in s.echo.solved else GOLD,true,true)
	for id in Valley.POINTS:
		var pt=Valley.POINTS[id][0]
		if pt.distance_to(p)<6 and not (id in Valley.CHESTS and s.done.has(id)):
			var pos=center+(pt-p)*48-Vector2(0,86)
			if pos.y>157 and pos.x>safe+290 and pos.x<size.x-safe-205 and pos.distance_to(center)>86: text(pos,Valley.POINTS[id][1],20,PAPER,true,true)
	
	preload("res://sea_art.gd").overlay(self)
	input_pad()

func input_pad():
	var j=game.base if game.joystick>=0 else Vector2(safe+122,low-108)
	var active=game.joystick>=0 or not lesson.is_empty()
	draw_circle(j,88 if active else 75,Color("0c26375e") if active else Color("0c263747"),true,-1,true)
	draw_arc(j,82 if active else 70,0,TAU,40,Color("fff3c5a0"),2,true)
	for i in 4:
		var d=Vector2.RIGHT.rotated(PI*i/2)
		line([j+d*62+d.orthogonal()*8,j+d*70,j+d*62-d.orthogonal()*8],Color("fff8ddc0"),3)
	draw_circle(j+game.stick*56,34 if active else 27,Color("ffefcebc") if active else Color("ffefce90"),true,-1,true)
	var a=Vector2(size.x-safe-76,low-83)
	if not lesson or s.first.has("well") or g.enemy(p,8)!=null or p.distance_to(g.HOME)>=10: combat_pad(a)
	interactions(a)

func combat_pad(a):
	round_btn(a,66,"attack",RUST,1.32,game.held>=0)
	round_btn(a+Vector2(-141,21),47,"dash",PANEL,1,s.dodge>0)
	if not lesson:
		if s.p.get("combo",0)==1 and s.clock<s.p.get("next_cut",0.0):
			draw_arc(a,69,0,TAU,48,GOLD,4,true)
			text(a+Vector2(0,38),"第三剑",20,GOLD,true,true)
		text(a+Vector2(-141,50),"闪避",20,PAPER,true,true)
	if lesson:
		text(a+Vector2(0,40),"剑 · 按住",18,PAPER,true,true)
		text(a+Vector2(-141,49),"闪避",17,PAPER,true,true)
	if s.dodge>0: draw_arc(a+Vector2(-141,21),47,-PI/2,-PI/2+TAU*s.dodge/(0.82 if s.field_kit else 1.2),36,GOLD,5)
	if lesson and not s.first.has("roll") and g.enemy(p,8)==null and p.distance_to(g.HOME)<10: return
	if s.study.quick.size()!=s.skills.size(): g.study.normalize(g)
	var offsets=[Vector2(-11,-137),Vector2(-131,-103),Vector2(-243,-72)]
	var bar=g.study.bar(g)
	for k in bar.size(): spell_key(a+offsets[k],bar[k])
	if s.study.quick.size()>3: button(a+Vector2(-253,-177),118,"换页 Ⅱ" if g.study.alternate else "换页 Ⅰ","study_next",false,60)
	var index=g.ford_index()
	var vent=g.in_reach(Valley.POINTS.vent[0],3.5) and not s.sample
	var wet=g.enemy(p,7 if s.upgrade=="water" else 5,true)
	var spring=g.wild.at_spring(g)
	if spring or index>=0 or vent or g.enemy(p,7)!=null:
		var ice=(s.trough.has(index) and not s.ice.has(index)) if index>=0 else (s.get("primed",false) if vent else wet!=null)
		if spring: ice=s.wild.trails.rill.wet
		var at=a+Vector2(-132,-216 if s.study.quick.size()>=2 else -102)
		var cooling=ice and s.p.cast>0 and (index>=0 or vent or spring)
		round_btn(at,45,"ice" if ice else "water",Color("4677a0") if ice else Color("1f808b"),1,cooling)
		if cooling: draw_arc(at,45,-PI/2,-PI/2+TAU*minf(s.p.cast/.32,1),28,GOLD,4)
		text(at+Vector2(0,30),"蓄势" if cooling else "霜结" if ice else "引水",19,PAPER,true,true)
		for i in 3: draw_circle(at+Vector2(-11+i*11,-32),3.4,Color.WHITE if i<s.water else INK)
	var meal=Vector2(safe+275,low-54)
	var need=s.p.hp<58 or s.energy<30
	round_btn(meal,39,"eat",Color("236152") if need and s.food>0 else PANEL,1,s.meal_cd>0 or s.food==0)
	if s.meal_cd>0: draw_arc(meal,40,-PI/2,-PI/2+TAU*s.meal_cd/5.0,36,GOLD,4)
	elif need and s.food>0: draw_arc(meal,43,0,TAU,36,JADE,3)
	text(meal+Vector2(0,50),"干粮 ×%d"%s.food,19,GOLD,true,true)

func interactions(a):
	var objs=g.nearby()
	if lesson and lesson[5]<=2 and g.enemy(p,8)==null and p.distance_to(g.HOME)<10:
		objs=objs.filter(func(row):return row[0]==lesson[4])
	game.shown_site=""
	if objs.size():
		var choice=objs[0]
		for row in objs:
			if row[0]==game.selected_site: choice=row
		if lesson and game.selected_site=="":
			for row in objs:
				if row[0]==lesson[4]:
					choice=row.duplicate()
					choice[1]={"desk":"交拓片" if s.first.has("rubbing") else "递信","well":"打水","sign":"读刻字","pipe":"查铜管"}.get(choice[0],choice[1])
		game.shown_site=choice[0]
		if game.shown_site!=game.selected_site: game.selected_site=""
		button(a+Vector2(-315,31),202,choice[1],"use",true,71)
		if objs.size()>1: button(a+Vector2(-389,-54),150,"切换目标","cycle")
	else: game.selected_site=""
	var ford=g.ford_index()
	if s.get("vent_time",0)>0:
		text(center+Vector2(0,118),"泄压剩余 %d 秒   ·   去水尺取样"%ceili(s.vent_time),23,PAPER,true,true)
	elif g.near(Valley.POINTS.vent[0],3.5) and not s.sample:
		text(center+Vector2(0,118),"泄压槽   ·   引水后霜结",22,PAPER,true,true)
	if ford>=0 and (not lesson or s.ice.has(ford)):
		var hint="先引水，再霜结过河" if not s.trough.has(ford) else "再点雪花，冰桥就通了"
		if s.trough.has(ford) and s.p.cast>0: hint="金圈消失再点雪花"
		if s.ice.has(ford): hint="融化还剩 %d 秒"%ceili(s.ice[ford])
		var hint_at=center+Vector2(0,147)
		box(Rect2(hint_at-Vector2(132,22),Vector2(264,44)),PANEL,14)
		text(hint_at,hint,21,GOLD,true)
	g.combat.boss.hud(self)
	if s.p.hurt>0.52: draw_rect(Rect2(Vector2.ZERO,size),Color(1,0.14,0.03,0.15),false,26)

func title_screen():
	var tex=preload("res://summit.png")
	var dims=tex.get_size()
	dims*=maxf(size.x/dims.x,size.y/dims.y)
	draw_texture_rect(tex,Rect2(Vector2((size.x-dims.x)*0.84,(size.y-dims.y)*0.31),dims),false)
	var shade=Color(0.008,0.084,0.125,0.7)
	draw_polygon(PackedVector2Array([Vector2.ZERO,Vector2(size.x*0.56,0),Vector2(size.x*0.56,size.y),Vector2(0,size.y)]),PackedColorArray([shade,Color.TRANSPARENT,Color.TRANSPARENT,shade]))
	Dawn.motes(self,game.opening.age,true)
	var at=Vector2(maxf(288,size.x*0.22),center.y-30)
	for sign_ in [-1,1]:
		var tip=at+Vector2(sign_*154,-157)
		draw_line(tip,tip+Vector2(sign_*42,0),GOLD,2)
		for j in range(3):
			draw_rect(Rect2(tip+Vector2(sign_*(46+5*j)-2,-2-3*(j%2)),Vector2(4,4+6*(j%2))),GOLD)
	text(at-Vector2(0,151),"T H E    S N O W    G A R D E N",18,JADE,true,true)
	text(at-Vector2(0,75),"山 外 旅 人",82,PAPER,true,true)
	text(at+Vector2(0,12),"—   盛 夏 的 雪 园   —",27,GOLD,true,true)
	text(at+Vector2(0,78),"山下七日无泉，山上却落起了雪。",20,PAPER,true,true)
	text(Vector2(size.x-safe-61,size.y-32),"6.0 RC",18,PAPER,true,true)
	button(at+Vector2(0,151),362,"初次启程  ·  第一封信","intro",true,72)
	button(at+Vector2(-95,235),174,"跳过引导","begin",false,63)
	button(at+Vector2(95,235),174,"东行灯河镇","begin_east",false,63)

func dialog():
	if game.page=="ledger":
		game.board.ledger.draw(self)
		return
	if game.page=="saga":
		game.board.chronicle.draw(self)
		return
	if game.page in ["study_magic","study_gear"]:
		game.tome.draw(self)
		return
	if game.page=="direct":
		game.direct_panel.draw(self)
		return
	if game.page=="network":
		game.link.draw(self)
		return
	if game.page in ["exchange","reports","shared575"]:
		game.conversation.draw(self)
		return
	if game.page=="guild":
		game.board.panel(self)
		return
	draw_rect(Rect2(Vector2.ZERO,size),Color("0617259e"))
	var id=game.page
	if id=="map":
		game.atlas.draw(self)
		return
	var w=870
	var content=copy(id)
	var height=578
	if not id in ["chat","pause"]:
		height=clampi(157+43*content[1].size()+79*ceili(content[2].size()/3.0),338,578)
	var origin=(center-Vector2(w/2,height/2.0)).round()
	box(Rect2(origin,Vector2(w,height)),PANEL,22,Color("e7cb9166"),2)
	if id!="damaged":
		round_btn(origin+Vector2(w-53,52),32,"close",TEAL,0.93)
	var title_x=45
	if id in ["invite","team","roles","pact","chat"]:
		draw_circle(origin+Vector2(67,52),39,TEAL)
		draw_texture_rect(game.board.likeness(g,"xia"),Rect2(origin+Vector2(34,19),Vector2(66,66)),false)
		title_x=129
	if id.begins_with("folk_"):
		game.board.portrait(self,id.trim_prefix("folk_"),origin+Vector2(67,52),37)
		title_x=129
	if id in Valley.CHESTS:
		var pos=origin+Vector2(68,54)
		draw_circle(pos,37,TEAL)
		icon(pos,{"storm":"bolt","wind":"gale","plume":"dash"}[id],1.25)
		title_x=126
	if id in ["first_pipe","first_listen"]:
		game.opening.carving(self,origin+Vector2(77,54),5.0)
		title_x=130
	text(origin+Vector2(title_x,55),content[0],32,GOLD,false,false,w-title_x-106)
	draw_line(origin+Vector2(46,101),origin+Vector2(w-45,101),Color("8edbc95c"),2)
	var y=143
	var stride=37 if id.begins_with("folk_") or (id=="current58" and content[1].size()>6) else 43
	for word in content[1]:
		text(origin+Vector2(48,y),word,23,PAPER,false,false,w-96)
		y+=stride
	if id=="chat":
		for i in game.fields.size():
			game.fields[i].position=origin+Vector2(45,193+i*68)
			game.fields[i].size=Vector2(780,55)
	var actions=content[2]
	var per_row=4 if id=="current58" and actions.size()>6 else 3
	var rows=ceili(float(actions.size())/per_row)
	for i in actions.size():
		var cols=mini(per_row,actions.size()-int(i/per_row)*per_row)
		var width=790.0/cols
		button(origin+Vector2(40+width*(0.5+i%per_row),height-67-(rows-1-int(i/per_row))*79),width-(8 if cols==4 else 12),actions[i][0],actions[i][1],actions[i].size()>2)
	
func copy(id):
	if id.begins_with("voyage_"): return g.voyages.story(g,id)
	if id.begins_with("post_"): return g.currents.road.page(g,id.trim_prefix("post_"))
	if id=="current58": return g.currents.UI.copy(g)
	if id=="history58": return g.currents.lab.journal(g)
	if id=="research59": return g.currents.lab.panel(g)
	if id=="trails56": return g.currents.UI.trails(g,g.study.Margins.trails(g,g.wild.copy(g,id)))
	if id.begins_with("relic_"): return g.wild.copy(g,id)
	if id.begins_with("sea_"): return g.sea.UI.copy(g,id)
	if id.begins_with("first_"): return game.opening.copy(id,game.practice)
	if id=="rumors" or id.begins_with("echo_"): return g.echo.copy(g,id)
	if id=="study_lessons" or id.begins_with("rune_"): return game.tome.copy(g,id)
	if id.begins_with("way_"): return g.reach.book.copy(g,id)
	if id.begins_with("garden_"): return g.chapter.copy(g,id)
	if id=="story55": return game.board.stories.copy(g)
	if id.begins_with("folk_") or id=="quests": return game.board.copy(g,id)
	var opts=[]
	var clues=int(s.done.has("pipe"))+int(s.done.has("note"))
	match id:
		"pause":
			if game.practice: return ["回忆练习",["原旅程已暂停。退出即返回，不会带走练习中的物品。"],[["回到原旅程","return_save"],["继续练习","close",1]]]
			var slot="旅程二" if game.second else "旅程一"
			var hint="新版本保留了你的旧进度。可切到另一段旅程从头试玩。" if s.save_hint else game.ai.status_text()
			if game.ai.direct!=null:
				var u=game.personal.usage
				hint="%s · %d/%d次 $%.6f/$%.6f · 采纳%d/%d"%[game.ai.status_text(),u.calls,game.personal.config.get("calls",u.calls),u.spent/1000000.0,game.personal.config.get("budget",u.spent)/1000000.0,game.ai.outcomes.filter(func(v):return v.reason=="ok").size(),game.ai.outcomes.size()]
			elif game.personal.loaded and not game.personal.fault and game.personal.usage.calls>0:
				hint+=" · 直连累计 %d次 $%.6f"%[game.personal.usage.calls,game.personal.usage.spent/1000000.0]
			return ["旅途暂停",["%s    %s    %d 分 %02d 秒    存档 %d"%[slot,g.map.area(p),int(time/60),int(time)%60,g.vault.seq],"下一步    "+g.target()[0],hint],[
				["跳过引导","free_walk"] if game.opening.active(g) else ["重温序章与引导","rehearse"],["操作说明","help"],["伙伴连接","direct"],["开启声音" if game.muted else "静音","mute"],
				["切换旅程","book"],["保存并退出","quit"],[game.DISPLAY_LABELS[game.display_mode],"display"],["继续旅途","close",1]]]
		"book":
			return ["切换旅程",["当前记录会保留。两段旅程的收获与约定相互独立。","切换到空记录会从折枝驿重新开始。","下次启动会记住你的选择。"],[["返回","pause"],["前往旅程一" if game.second else "前往旅程二","switch",1]]]
		"chat":
			return ["和夏芒商量   /   "+game.ai.status_text(),["可以说「去调查」「掩护我」「守住这里」或「跟我走」。"],[["返回","team"],["发送","send",1]]]
		"invite":
			if g.council.blocked(g,"xia"): return ["夏芒",["现在先让我歇会儿，稍后再商量吧。"],[["好","close",1]]]
			if s.paid: return ["夏芒",["新悬赏贴出来了。要不要再走一趟？"],[["独行","close"],["结伴探索","join",1]]]
			if s.sample: return ["夏芒",["先去柜台交接霜晶吧，下趟记得叫上我。"],[["好","close",1]]]
			return ["夏芒   /   勘察学徒",["“泉水断了，我想顺着水管去找原因。”","“你会用火吧？帮我赶走北门那头兽！”","",("约好一起署名" if game.share else "约好把样本交给驿站")+"   ·   生命 %d 时提醒撤退"%game.limit],[["调整约定","pact"],["独自出发","solo"],["一起出发","join",1],["和夏芒互学魔法","study_peer_xia"]]]
		"pact":
			return ["出发约定",["共同署名，夏芒保管霜晶。留给驿站，则由柜台保管。","谁的体力先降到约定值，夏芒都会提醒。"],[["共同署名" if game.share else "留给驿站","pledge"],["撤退线 · "+str(game.limit),"limit"],["约好了","invite",1]]]
		"team":
			opts=[["跟上我","follow"],["守在这里","hold"],["先回驿站","retreat"],["分工与离队","roles"],["全队撤回","check"],["商量","chat",1]]
			var history="我想先找出山泉停流的原因。"
			for e in s.events:
				if e.xia and e.id!="cover": history="记得  ·  "+e.text
			if s.x.hp<=0: opts=[["撤回","check"],["我去救她","close",1]]
			var conflict=s.conflict
			if s.retreat_dispute: conflict+="  上次没及时撤回"
			return ["夏芒   /   "+MODES[s.mode]+"    ·    "+game.ai.status_text(),["信任 %+d（同行%+d 往来%+d）  体力 %d/82  相距%d步"%[g.guild.Memory.trust(s,"xia"),s.trust,s.get("folk",{}).get("xia",{}).get("trust",{}).get("player",0),s.x.hp,int(s.x.pos.distance_to(p))],("继续勘察" if s.paid else s.pledge)+"    撤退线 "+str(s.limit),history,"分歧  ·  "+(conflict if conflict else "暂无"),game.ai_line.left(44),game.ai_line.substr(44)],opts]
		"roles":
			for id_ in ["scout","gather","assist","cover"]:
				if id_ in g.allowed(): opts.append([{"scout":"查线索","gather":"采补给","assist":"转绞盘","cover":"掩护我"}[id_],id_,1])
			if g.at_desk() and g.together(4) and not (s.sample and not s.paid): opts.append(["暂时分开","leave"])
			opts.append(["返回","team"])
			return ["就近分工",["夏芒会自己留意线索、食物和危险。","结清霜晶委托再分开。" if s.sample and not s.paid else "要暂时分开，和夏芒一起回到折枝驿柜台。"],opts]
		"journal":
			var lines=["霜晶 %d    矿石 %d    干粮 %d    刻印 +%d    证据 %d/2    %s"%[int("frost" in s.pack),g.ore(),s.food,s.power,clues,"已佩戴霜羽" if s.field_kit else ""]]
			for i in range(game.scroll,mini(game.scroll+5,s.events.size())):
				var e=s.events[-1-i]
				lines.append("%02d:%02d   %s   %s"%[int(e.time/60),e.time%60,"同行" if e.xia else "独行",e.text])
			opts=[["行旅图","map"],["操作说明","help"],["全队撤回","check"],["远行手册","way_index"]]
			if game.scroll==0 and s.get("currents",{}).get("book",[]): opts.append(["异象手记","history58",1])
			if game.scroll>0: opts.append(["更近","newer"])
			if s.events.size()>game.scroll+5: opts.append(["更早","older"])
			return ["手记   /   "+g.target()[0],lines,opts]
		"diagnostic60":
			var vault=g.vault
			var state="数据异常" if vault.damaged else "已回退恢复" if vault.recovered else "正常"
			var net="检查中" if game.personal.recovering or game.personal.testing else "离线" if game.ai.mode!="cloud" else "直连" if game.ai.direct!=null else "游戏网关"
			var fault=game.recent_error if game.recent_error!="" else "未记录"
			return ["本次旅途诊断   /   6.0 RC · 33",[
				"%s · 当前 %d FPS · 行走最长 %.1f ms"%[game.DISPLAY_LABELS[game.display_mode],Engine.get_frames_per_second(),game.worst60/1000.0],
				"游玩间隔超过 50 ms  %d 次 · 超过 100 ms  %d 次"%[game.slow60,game.long60],
				"伙伴连接 · "+net+"    最近异常 · "+fault,
				"存档第 %d 代 · %s"%[vault.seq,state],
				"仅本机查看。反馈时可截图并说明当时的操作。"],[["操作说明","help"],["返回暂停","pause",1]]]
		"help": return ["行路指南",["左手拖动走，右手按住剑连斩，双箭头闪避。","火球会爆燃，连雷打成群敌人，风刃能吹散飞刺。","施法和闪避消耗精力。干粮补 36 生命和 42 精力。","点目标栏切换路线。公会里点头像可传话或旁观。","柜台和井可休整。火塘只补部分生命，干粮有限。","桌面   WASD 走   J 剑   空格闪避   E 互动","F 火球   K 连雷   L 风刃   Q 引水   R 霜结   N 传闻   V 月返"],[["旅途诊断","diagnostic60"],["明白了","close",1]]]
		"desk":
			if s.market.commission!="" and ("herb" in s.market.pocket if s.market.commission=="herb" else clues>0): return ["公会委托",["陶茵正在等这份交付。"],[["交付委托","deliver",1],["普通柜台","desk_only"]]]
			return copy("desk_only")
		"desk_only":
			if s.sample and not s.paid:
				opts=[["样本留驿","station"]]
				if s.joined: opts.append(["共同署名","joint",1])
				return ["带回了霜晶",["约定    "+(s.pledge if s.joined else "独行"),"共同署名，夏芒收下样本。签字后不能再改。"],opts]
			if s.paid and s.upgrade=="": return copy("end")
			opts=[["休整","rest"],["行旅图","map"]]
			if g.ore()>=2 and s.power<3: opts.append(["强化 · 2 矿石","forge",1])
			if s.paid and s.hunt_state!="active": opts.append(["领取赏金" if s.hunt_state=="won" else "接下悬赏","bounty",1])
			if s.food<=5 and s.reach.credit>0 and g.supply.available(g,"home","meal")>=2: opts.append(["添粮 2 份 · 1 铢","ration_sale"])
			var task="已查到断水线索。去山顶水尺取霜晶。" if clues else "查一处断水线索，再去水尺取霜晶。"
			if s.paid:
				task="下张悬赏  ·  "+g.NAMES[s.hunt%3]+"兽王" if s.hunt_state=="" else g.target()[0]
			return ["折枝驿   /   柜台",[task,"矿石 %d   ·   刻印 +%d / 3"%[g.ore(),s.power],"每两块矿石可强化一次近战和魔法。" if s.power<3 else "刻印已满级。"],opts]
		"storm": return ["雷纹宝箱 · 已会连雷" if g.chest_review else "学会了连雷",[("先点「换页」，再点紫色闪电。" if "bolt" not in g.study.bar(g) else "点紫色闪电，雷光会在敌人之间跳跃。"),"敌人湿透时，闪电还能多跳一次。","箱底有张纸条：风声藏在西边旧行囊的后面。"],[["去试试","close",1]]]
		"wind": return ["风蚀宝箱 · 已会风刃" if g.chest_review else "学会了风刃",[("先点「换页」，再点绿色风刃。它能吹散飞刺。" if "gale" not in g.study.bar(g) else "绿色风刃穿过整排敌人，也能吹散飞刺。"),"试试先冻住敌人，再用风刃击碎冰壳。"],[["去试试","close",1]]]
		"plume": return ["佩戴了霜羽",["现在闪避只消耗一半精力，也能更快再次闪避。"],[["好","close",1]]]
		"check": return ["撤回折枝驿",["带回伙伴与全部随身物品，结束当前操作。","已开通的浮桥、线索和约定会保留。"],[["继续探索","close"],["确认撤回","withdraw",1]]]
		"lost": return ["醒来时，身边是熟悉的驿站",["这次没能撑住，掉落的矿石可以回现场找回。","关键样本和调查记录仍在。可以整备后再出发。"],[["查看手记","journal"],["起身","close",1]]]
		"valve":
			opts=[["亲自操作","handle",1]]
			if g.can_assist(): opts.append(["交给夏芒","assist",1])
			return ["支渠绞盘",["转动三秒升起浮桥，受伤会停手。","不想打？往西走，有冰道和木桥。"],opts]
		"frost": return ["霜晶水尺",["制冷还在取水，回水却停了。难怪山下会缺水。","带一枚霜晶回驿站，给大家看看。","两处线索互相印证，额外获得干粮。" if clues==2 else "另一处记录尚未查验。现在取样，或先去找齐证据。"],[["再看看","close"],["采集霜晶","take",1]]]
		"end": return ["远征完成   /   "+s.route,[g.chapter.summary(g),"证据  %d / 2     夏芒同行信任  %+d      东侧浮桥  %s"%[clues,s.trust,"已通" if s.done.has("valve") else "未开"],"夏芒保管霜晶，你们在报告上签下了两个人的名字。" if s.share else "驿站收下样本，水路记录留在柜台。","选一项研习。远引增加对敌施法距离，延时让冰桥更持久。"],[["引水 · 远引","learn_water",1],["霜结 · 延时","learn_ice",1]]]
		"damaged": return ["没有可读的快照",["已停止写入，原有档案仍保留。可切换到另一段旅程。"],[["切换旅程","switch",1]]]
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
	"result":["水尺已查验","调查已归档。这里的霜晶已经取过了。",""] if s.paid else ["霜晶已收好","西边主闸能调水。可先处理，也能回柜台交接后再来。","需要紧急返回时，也可从手记选择撤回。"]}
	var item=lore[id]
	return [item[0],[item[1],item[2]],[["继续","close",1]]]
