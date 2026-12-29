extends RefCounted
const Journey=preload("res://first_path.gd")

static func motes(ui,t,snow):
	var low=Engine.get_meta("mt_low",false)
	for i in ((25 if low else 60) if snow else (9 if low else 21)):
		var at=Vector2(fposmod(i*137.0+t*14+sin(t+i)*13,ui.size.x),fposmod(i*197+t*(23+i%7*4),ui.size.y))
		var c=Color("e4fbff") if snow else Color("ffe492")
		ui.draw_rect(Rect2(at.round(),Vector2(2+i%3,3+i%2)),Color(c,0.46+0.36*sin(i+1.4*t)))

static func scene(ui):
	var story=ui.game.opening
	var f=story.frame
	var row=Journey.INTRO[f]
	var t=story.age
	var size=ui.size
	var x=ui.center.x
	ui.draw_rect(Rect2(Vector2.ZERO,size),[Color("ffbd6418"),Color("24524832"),Color("355cab32"),Color("ffd78c13")][f])
	motes(ui,t,f==2)
	ui.draw_rect(Rect2(0,0,size.x,38),Color("081e28"))
	ui.draw_rect(Rect2(0,size.y-36,size.x,36),Color("081e28"))
	var o=Vector2(x-510,size.y-220+14*exp(-t*6))
	ui.box(Rect2(o,Vector2(1020,178)),Color("0b2531f6"),16,Color("dbb26f99"))
	ui.draw_line(o+Vector2(22,20),o+Vector2(22,155),ui.GOLD,3)
	ui.text(o+Vector2(48,38),row[0],23,ui.GOLD)
	for j in 2: ui.text(o+Vector2(48,88+j*42),row[j+1],26,ui.PAPER,false,false,665)
	var face=[ui.HERO,ui.game.board.likeness(ui.g,"tao"),null,ui.game.board.likeness(ui.g,"xia")][f]
	if face!=null:
		var z=o+Vector2(807,8+sin(t*2)*3)
		ui.draw_circle(z,56,ui.INK)
		ui.draw_arc(z,55,0,TAU,48,ui.GOLD,3)
		ui.draw_texture_rect(face,Rect2(z-Vector2(44,44),Vector2(88,88)),false)
	ui.button(o+Vector2(865,115),253,row[3],"turn",true,72)
	ui.button(Vector2(size.x-ui.safe-99,86),194,"退出练习" if ui.game.practice else "跳过引导","free_walk",false,60)
	for i in 4: ui.draw_circle(Vector2(x-39+i*26,19),6 if i==f else 4,ui.GOLD if i==f else ui.TEAL)
	if t<0.45: ui.draw_rect(Rect2(Vector2.ZERO,size),Color(0.02,0.09,0.13,0.66*(1-t/0.45)))

static func atmosphere(ui):
	var p=ui.p
	var s=ui.s
	var t=ui.time
	var at=ui.center
	if p.y>108 and p.x<61:
		motes(ui,t,false)
		for site in [ui.g.DESK,Vector2(46,120)]:
			var light=at+(site-p)*48
			for j in 4: ui.draw_circle(light,36+j*14+4*sin(t*2),Color("ffcd5b0b"))
	if s.roll>0:
		for i in 4:
			var z=at-s.dash*(i*18+12)
			ui.draw_arc(z,23-i*3,s.dash.angle()+2,s.dash.angle()+4.3,13,Color(0.7,1,1,s.roll*3),3)
	if s.p.cast>0:
		for i in 6:
			var angle=i*TAU/6+t*4
			ui.draw_arc(at,38+12*s.p.cast,angle,angle+0.65,12,Color("fff0b7"),3)
			ui.draw_circle(at+Vector2.from_angle(angle)*48,3,ui.JADE)
	if not Journey.active(ui.g): return
	var q=s.first
	if q.has("well") and not q.has("cut"):
		var b=at+(Journey.POST-p)*48
		ui.line([b+Vector2(-26,12),b-Vector2(26,52),b+Vector2(25,-52),b+Vector2(25,12)],Color("523734"),9)
		ui.draw_line(b+Vector2(0,-52),b-Vector2(0,24),ui.GOLD,4)
		ui.draw_circle(b-Vector2(0,21),13,ui.GOLD)
		ui.draw_line(b-Vector2(17,14),b+Vector2(17,-14),Color("a5572d"),6)
		ui.draw_circle(b-Vector2(0,7),4,ui.GOLD)
	var desk=at+(ui.g.DESK-p)*48
	# The night attendant remains at the counter even when the owner is away.
	var h=desk+Vector2(-7,-36+round(sin(t*3)*1.6))
	ui.box(Rect2(h-Vector2(18,4),Vector2(36,32)),Color("395968"),6,ui.INK)
	ui.draw_circle(h-Vector2(0,12),18,Color("332b37"))
	ui.draw_circle(h-Vector2(0,8),14,Color("efb489"))
	for k in [-1,1]: ui.draw_circle(h+Vector2(k*6,-7),2,ui.INK)
	ui.box(Rect2(h-Vector2(23,27),Vector2(46,14)),Color("ce5741"),5,ui.INK)
	ui.box(Rect2(desk-Vector2(39,13),Vector2(78,25)),Color("995436"),5,ui.INK)
	ui.draw_line(desk-Vector2(38,12),desk+Vector2(38,-12),ui.GOLD,4)

static func trail(ui,task):
	var delta=task[1]-ui.p
	var t=ui.time
	var pos=ui.center+delta*48
	if delta.length()>2.1 and task[3] not in ["dash","map"] and ui.g.enemy(ui.p,5)==null:
		var way=ui.route(task[1])
		var dir=ui.p.direction_to(way)
		var pin=ui.center+dir*(89+4*sin(t*4))
		var wing=dir.orthogonal()*10
		var points=[pin-dir*12-wing,pin,pin-dir*12+wing]
		ui.line(points,ui.INK,11)
		ui.line(points,ui.GOLD,6)
		var route=ui.route_cache
		for i in range(1,mini(7,route.size())):
			var off=(Vector2(route[i])-ui.p)*48
			if off.length()<40 or off.length()>245: continue
			var n=ui.center+off+Vector2.from_angle(off.angle()+PI/2)*(-6 if i%2 else 6)
			ui.draw_circle(n,8,ui.INK)
			ui.draw_circle(n,5.8,ui.GOLD if i!=int(t*5)%7 else Color.WHITE)
	if delta.length()<6 and task[3] not in ["fire","dash","map"]:
		ui.draw_arc(pos,34+sin(t*4)*3,0,TAU,44,ui.GOLD,3)
		if pos.y>273 and task[4]=="desk": ui.text(pos-Vector2(0,97),"值夜人 · 阿禾",20,ui.PAPER,true,true)
	for hit in ui.hits:
		if hit[1]!=task[3] or (hit[1]=="use" and task[4]!=ui.game.shown_site): continue
		var r=hit[0]
		if hit[1]=="map" and r.size.x>300: continue
		ui.box(r.grow(3+sin(t*4)*2),Color.TRANSPARENT,18 if r.size.x>r.size.y else 60,ui.GOLD,3)
	var title=Vector2(ui.center.x,55+ui.top_pad)
	ui.box(Rect2(title-Vector2(248,40),Vector2(496,84)),ui.PANEL,19,ui.GOLD if ui.game.opening.flash>t else ui.TEAL)
	ui.text(title-Vector2(0,17),("练习  ·  " if ui.game.practice else "")+"回水无声    %d / 6    ·    点此看地图"%task[5],19,ui.JADE,true)
	ui.text(title+Vector2(0,16),task[0]+("    %d 步"%ceili(delta.length()) if delta.length()>2.4 else ""),25,ui.GOLD,true,false,462)
	var hint=task[2]
	if task[4]!="" and ui.game.shown_site==task[4]: hint="已经到了，点右下金色按钮  ·  "+task[0]
	if task[3]=="attack" and delta.length()<=2.1: hint="站在铃架旁，按住右下的剑斩断草绳"
	if task[3]=="fire" and delta.length()<8: hint="点火球！等红线出现再侧闪，靠近按住剑补刀"
	if task[3]=="dash" and task[5]==3: hint="红线！左手往侧面拉，右手点闪避"
	if ui.s.p.hp<44 and ui.s.food>0: hint="受伤了！点左下干粮恢复生命和精力"
	if ui.s.energy<14 and task[3] in ["ice","water","fire","dash"]: hint="先歇一会儿恢复精力，或点左下干粮"
	ui.box(Rect2(title+Vector2(-352,53),Vector2(704,50)),ui.PANEL,15)
	ui.text(title+Vector2(0,78),hint,22,ui.PAPER,true,false,674)
	ui.button(Vector2(ui.size.x-ui.safe-110,144+ui.top_pad),216,"更多 · 跳过引导","first_menu",false,58)
	if ui.game.remaining<=0 and not (task[4]=="desk" and delta.length()<6) and ui.game.opening.overheard(ui.g):
		ui.text(ui.center+Vector2(0,109),ui.game.opening.greeting,20,ui.JADE,true,true,550)
