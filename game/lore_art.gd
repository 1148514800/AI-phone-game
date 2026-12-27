extends RefCounted
const HUES={"spike":"96eeff","quake":"ffd085","bolt":"caa0ff","fire":"ff9a66","gale":"87fdd2","arc":"e0cdff","shell":"ffdeb0"}
static func poly(l,p,points,tint):
	var a=PackedVector2Array()
	for q in points: a.append(p+Vector2(q[0],q[1]))
	l.draw_colored_polygon(a,tint)

static func markers(l):
	var g=l.g
	for site in g.study.SITES:
		if site in g.s.study.reads and not g.study.Margins.open_book(g.s,site): continue
		var row=g.study.SITES[site]
		if not l.bounds.has_point(row[0]): continue
		var special=site==g.study.current_site(g)
		var at=(row[0]*16+Vector2(12,-14+sin(l.t*3)*1.6)).round()
		var hue=Color(HUES[row[2]])
		var ink=Color("172539")
		l.draw_circle(at,9,ink)
		l.draw_arc(at,9,0,TAU,18,hue,1.0)
		if row[2] in g.study.GEAR:
			poly(l,at,[[0,-7],[5,-1],[0,6],[-5,-1]],hue)
			l.draw_line(at+Vector2(0,-4),at+Vector2(1,1),Color.WHITE,2)
		else:
			for i in [-1,1]:
				poly(l,at,[[0,-3],[5*i,-5],[6*i,3],[1*i,5]],hue)
			l.draw_line(at-Vector2(0,3),at+Vector2(0,5),ink,1)
		if special or (g.s.navigation=="study" and g.s.study.pin==site):
			for j in 4:
				var q=at+Vector2.RIGHT.rotated(l.t*1.8+j*PI/2)*12
				l.draw_rect(Rect2(q.round(),Vector2(2,2)),l.GOLD)

static func prism(l,a,p,c):
	var at=p+Vector2(0,-6+int(sin(l.t*4)))
	var dark=Color("281e44")*c
	var bright=Color("88ebf3")*c
	var light=Color("efe1ff")*c
	var purple=Color("8d70de")*c
	for i in [-1,1]:
		var step=1 if a.walk and sin(l.t*14)*i>0 else 0
		l.draw_rect(Rect2(at+Vector2(8*i-4,5-step),Vector2(8,6)),dark)
		l.draw_rect(Rect2(at+Vector2(8*i-3,6-step),Vector2(6,3)),purple)
		l.draw_rect(Rect2(at+Vector2(8*i-3,9-step),Vector2(2,1)),bright)
		poly(l,at,[[0,-9],[i*12,-13],[i*15,3],[i*9,7],[0,5]],dark)
		poly(l,at,[[0,-7],[i*11,-11],[i*13,2],[i*9,5],[0,4]],purple)
		poly(l,at,[[2*i,-3],[i*11,-11],[i*8,2]],bright)
		poly(l,at,[[2*i,-3],[i*11,-11],[i*5,-3]],light)
	poly(l,at,[[0,-19],[7,-6],[6,5],[0,10],[-6,5],[-7,-6]],dark)
	poly(l,at,[[0,-16],[5,-6],[0,0],[-5,-6]],bright)
	poly(l,at,[[0,-16],[0,0],[-5,-6]],light)
	for i in [-1,1]:
		l.draw_rect(Rect2(at+Vector2(i*3-1,2),Vector2(2,2)),Color("ffb77a"))
	l.draw_rect(Rect2(at+Vector2(-1,6),Vector2(2,1)),purple)
