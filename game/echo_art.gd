extends RefCounted
# All dimensions are terrain pixels. Keep sub-pixel motion for light,
# snap masonry, leaves and instrument frames to the game's normal grid.
const INK=Color("172c43")
const JADE=Color("89f1df")
const GOLD=Color("ffda81")
const IVORY=Color("fff8cb")
const PALETTE={"lamp":GOLD,"mirror":Color("82ebff"),"tree":Color("dfff9c"),"choir":Color("e4aeff")}

static func stone(l,p,x,y,w,h,c):
	l.draw_rect(Rect2(p+Vector2(x,y),Vector2(w,h)),c)

static func flare(l,at,c):
	var p=at.round()
	stone(l,p,-1,-3,2,6,c)
	stone(l,p,-3,-1,6,2,c)
	stone(l,p,-1,-1,2,2,IVORY)

static func lens(l,p,r,c):
	l.east.glow(p,r*2.8,c,0.63)

static func landmark(l,k,p,c,lit):
	var t=l.t
	var dark=Color("385270")
	var seam=Color("798591")
	l.draw_set_transform(p+Vector2(0,4),0,Vector2(1,0.34))
	l.draw_circle(Vector2.ZERO,18,Color("091e2d6a"))
	l.draw_arc(Vector2.ZERO,18,0,TAU,12,Color(c,0.75),2)
	l.draw_set_transform(Vector2.ZERO)
	stone(l,p,-12,0,24,6,INK)
	stone(l,p,-12,-1,24,3,seam)
	stone(l,p,-9,-4,18,5,dark)
	stone(l,p,-9,-5,18,2,c if lit else seam)
	match k:
		"lamp":
			stone(l,p,-5,-18,10,13,INK)
			stone(l,p,-4,-18,8,12,dark)
			stone(l,p,-3,-16,2,10,seam)
			stone(l,p,-7,-28,14,13,INK)
			stone(l,p,-5,-27,10,10,Color("fc8a43") if lit else Color("5180a5"))
			stone(l,p,-9,-30,18,4,INK)
			stone(l,p,-6,-33,12,4,dark)
			stone(l,p,-2,-36,4,4,GOLD)
			for x in [-9,8]:
				stone(l,p,x,-27,1,10,GOLD)
				stone(l,p,x-1,-18,3,5,Color("cf5046"))
			lens(l,p+Vector2(0,-22),20 if lit else 13,c)
			flare(l,p+Vector2(0,-22+sin(t*3)),IVORY)
		"mirror":
			var q=p+Vector2(0,-16)
			l.draw_circle(q,12,INK)
			l.draw_arc(q,11,0,TAU,12,GOLD,2)
			l.draw_circle(q,9,Color("437c9b"))
			l.draw_circle(q,7,c)
			l.draw_circle(q+Vector2(2,-2),6,dark)
			l.draw_line(q+Vector2(-7,3),q+Vector2(4,-7),IVORY,1)
			for j in 3:
				var u=fmod(t*0.6+j*0.333,1)
				l.draw_arc(p+Vector2(0,1),8+u*15,0.3,PI-0.3,24,Color(c,1-u),1.3)
		"tree":
			for i in [-1,1]:
				var limb=p+Vector2(i*12,-23)
				l.draw_line(p+Vector2(0,-4),limb,INK,6)
				l.draw_line(p+Vector2(0,-5),limb,Color("a27249"),3)
				for j in 6:
					var a=limb+Vector2((i*6+cos(j*5)*8),sin(j*3.7)*5-2).round()
					stone(l,a,-5,-4,10,9,Color("195454"))
					stone(l,a,-4,-5,8,6,Color("57ae79") if j%2 else Color("8bcb6a"))
					stone(l,a,-3,-5,4,2,c)
			l.draw_line(p-Vector2(12,24),p+Vector2(12,-24),INK,3)
			for j in 5:
				var q=p+Vector2(j*4-8,-24)
				var z=q+Vector2(sin(t*2+j)*2,9+sin(j)*4)
				l.draw_line(q,z,c,1)
				stone(l,z.round(),-1,-1,3,4,GOLD)
		"choir":
			for j in 5:
				var x=j*8-16
				var h=[17,26,33,26,17][j]
				stone(l,p,x-4,-h,8,h,INK)
				stone(l,p,x-3,-h,6,h-3,dark)
				stone(l,p,x-3,-h,6,3,GOLD)
				stone(l,p,x-2,-h+5,2,h-9,seam)
				var q=p+Vector2(x,-h+7)
				stone(l,q,-2,-2,4,4,INK)
				if lit or j==int(t*3)%5: flare(l,q,c)
	if not lit: l.mark(p+Vector2(0,-43+sin(t*3)*2),c)
	for j in (3 if l.low else 7):
		var q=p+Vector2(18*sin(j*7+t),-fmod(11*j+t*9,37))
		if lit and j%3==0: flare(l,q,c)
		else: stone(l,q.round(),0,0,2,2,c)

static func sites(l):
	var g=l.g
	for k in g.echo.pos:
		var p=g.echo.pos[k]
		if l.bounds.has_point(p): landmark(l,k,p*16,PALETTE[k],k in g.s.echo.solved)
	for shop in g.supply.SITES:
		var a=g.supply.SITES[shop]
		if not l.bounds.has_point(a): continue
		var stock=g.s.econ.shops[shop].stock
		var amt=stock[{"home":"meal","smith":"type","tutor":"book"}[shop]]
		for j in mini(3,ceili(amt/2.0)):
			var q=a*16+Vector2(18+9*(j%2),6-8*floori(j/2.0))
			l.crate(q,GOLD if shop=="home" else JADE)
		if shop=="smith" and stock.ore>0:
			for j in 8:
				var q=a*16+Vector2(12+sin(l.t*2+j)*6,-fmod(l.t*16+j*7,28))
				stone(l,q.round(),0,0,2,2,GOLD)
	if g.echo.until>l.t:
		var p=g.echo.origin*16
		lens(l,p,26,JADE)
		for j in 3:
			var d=l.t*2+j*TAU/3
			l.draw_arc(p,19,d,d+1.5,15,IVORY,1.6)
			flare(l,p+Vector2.RIGHT.rotated(d)*19,JADE)
		l.draw_arc(p,23,-PI/2,-PI/2+TAU*(g.echo.until-l.t)/5,36,JADE,1.5)
		if g.near(g.echo.origin,8): l.draw_dashed_line(p,g.s.p.pos*16,Color("e6fffca0"),1.1,4)

static func spirit(l,a,p,tint):
	if a.glass_warn>0:
		var q=a.glass_at*16
		l.draw_circle(q,29.6,Color("fe404259"))
		preload("res://encounters512.gd").evade(l,q,29.6,false,a.glass_warn/1.15)
		l.draw_arc(q,29.6,0,TAU,44,Color("ff7157"),2)
		l.draw_arc(q,29.6*a.glass_warn/1.15,0,TAU,44,IVORY,1)
	var v=p+Vector2(0,sin(l.t*4)*2-8)
	lens(l,v,20,Color("bf6cff"))
	for i in 3:
		var q=v+Vector2.RIGHT.rotated(l.t*2+i*TAU/3)*12
		l.mark(q,JADE)
	l.draw_circle(v,9,INK)
	l.draw_arc(v,8,0,TAU,6,Color("bd99fd")*tint,2)
	l.draw_circle(v,5,Color("7951af"))
	stone(l,v.round(),-4,-2,8,4,IVORY)
	var pupil=v if a.glass_warn<=0 else v+a.pos.direction_to(a.glass_at)*2
	stone(l,pupil.round(),-1,-2,2,4,Color("ef5185"))

static func trail(l):
	var r=l.g.echo
	if r.trace_until<=l.t: return
	var u=(r.trace_until-l.t)/0.42
	var a=r.trace[0]*16
	var b=r.trace[1]*16
	l.draw_line(a,b,Color(JADE,u*0.35),18*u)
	l.draw_line(a,b,Color(IVORY,u),3)
	l.draw_arc(b,12+24*(1-u),0,TAU,32,Color(JADE,u),2.5)
	for j in 9:
		flare(l,a.lerp(b,j/9.0)+Vector2(0,(j%2*2-1)*(1-u)*17),Color(JADE,u))
