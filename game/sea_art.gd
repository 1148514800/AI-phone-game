extends RefCounted
const C=preload("res://coast.gd")
const INK=Color("1c3846")
const JADE=Color("89fff2")
const GOLD=Color("ffc96b")
const IVORY=Color("fff2cf")
const RED=Color("de5554")
static func rect(l,p,x,y,w,h,color):
	l.draw_rect(Rect2(p+Vector2(x,y),Vector2(w,h)),color)

static func poly(l,p,coords,color):
	var points=PackedVector2Array()
	for v in coords: points.append(p+Vector2(v[0],v[1]))
	l.draw_colored_polygon(points,color)

static func lantern(l,p):
	rect(l,p,-1,-17,2,20,INK)
	rect(l,p,-4,-14,8,10,INK)
	rect(l,p,-3,-13,6,7,RED)
	rect(l,p,-1,-12,2,5,GOLD)
	l.draw_circle(p-Vector2(0,9),11,Color("ffb55824"))

static func house(l,p,high):
	rect(l,p,-27,-7,56,12,Color("48394455"))
	rect(l,p,-23,-27,46,27,INK)
	rect(l,p,-21,-25,42,22,Color("ae6946"))
	for x in [-17,8]:
		rect(l,p,x,-20,10,11,INK)
		rect(l,p,x+1,-19,8,9,GOLD)
		rect(l,p,x+4,-19,1,9,INK)
		rect(l,p,x,-15,10,1,INK)
	rect(l,p,-5,-17,10,16,INK)
	for i in range(2 if high else 1):
		var z=p-Vector2(0,i*15)
		poly(l,z,[[-31,-23],[-22,-26],[-8,-39],[8,-39],[22,-26],[31,-23],[27,-19],[-27,-19]],INK)
		poly(l,z,[[-26,-23],[-9,-37],[9,-37],[26,-23]],Color("2b7274"))
		for k in 4:
			rect(l,z,-10-k*4,-37+k*4,20+k*8,1,Color("60a8a1"))
		rect(l,z,-11,-40,22,2,GOLD)
		rect(l,z,-26,-22,52,2,Color("d45b42"))
	for x in [-24,24]: lantern(l,p+Vector2(x,1))

static func sail(l,p):
	rect(l,p,-1,-39,2,41,INK)
	var wave=round(sin(l.t*2)*2)
	poly(l,p,[[2,-37],[15+wave,-23],[18+wave,-9],[2,-9]],IVORY)
	poly(l,p,[[-2,-33],[-13,-10],[-2,-10]],Color("f89761"))
	rect(l,p,5,-21,7,2,RED)
	poly(l,p,[[-20,-6],[23,-6],[15,3],[-13,3]],INK)
	rect(l,p,-15,-5,33,3,Color("d48348"))
	rect(l,p,-14,4,31,1,JADE)

static func paint(l):
	var s=l.g.s
	var map=l.map
	if l.bounds.has_point(C.at("ship")) and not s.get("first",{}).get("active",false):
		lantern(l,C.at("ship")*16+Vector2(11,1))
		rect(l,C.at("ship")*16,2,-19,14,6,IVORY)
	if l.bounds.end.x<124: return
	if l.bounds.has_point(C.at("trade")): lantern(l,C.at("trade")*16)
	if l.bounds.end.x<132: return
	var t=l.t
	for y in range(floori(l.bounds.position.y),ceili(l.bounds.end.y)):
		for x in range(maxi(132,floori(l.bounds.position.x)),ceili(l.bounds.end.x)):
			var q=Vector2i(x,y)
			var p=Vector2(q)*16-Vector2.ONE*8
			var n=posmod(x*131+y*53+x*y*7,71)
			var water=map.water.has(q) or x>=200 or y>=132
			if water:
				var c=Color("197b90") if y>106 else Color("205878")
				rect(l,p,0,0,16,16,c.lerp(Color("48c3c0"),0.16+sin(0.32*y+0.14*x+t)*0.09))
				for d in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
					if not map.water.has(q+d) and x<199 and y<131:
						var v=Vector2(d)
						l.draw_line(p+Vector2(8,8)+v*6-v.orthogonal()*8,p+Vector2(8,8)+v*6+v.orthogonal()*8,Color("49beb5"),5)
						l.draw_line(p+Vector2(8,8)+v*7-v.orthogonal()*8,p+Vector2(8,8)+v*7+v.orthogonal()*8,IVORY,1)
				if n%3==0: rect(l,p,4+round(3*sin(t+n)),n%14,6+n%4,1,Color("b6ffff99"))
				if n%11==0: rect(l,p,1,6,4,1,Color("103d61"))
			else:
				var path=map.roads.has(q)
				var color=Color("eeb177") if path else (Color("7aa889") if y<=100 else Color("e2ca91"))
				rect(l,p,0,0,16,16,color.lightened(n*0.0014))
				rect(l,p,2+n%10,n%14,4,1,Color("90544955"))
				if not path and n%5==0:
					rect(l,p,3,6,10,5,Color("4b8470"))
					rect(l,p,4,4,6,5,Color("91bd74"))
					rect(l,p,7,4,3,2,IVORY)
			if map.bridges.has(q):
				rect(l,p,0,0,16,16,Color("764854"))
				for i in 4: rect(l,p,1,i*4,15,3,Color("c2865c") if (n+i)%3 else Color("daaa74"))
				for d in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
					if map.walls.has(q+d):
						var a=p+Vector2(8,8)+Vector2(d)*7
						l.draw_line(a-Vector2(d).orthogonal()*8,a+Vector2(d).orthogonal()*8,INK,2)
						rect(l,a,-2,-5,4,6,INK)
						rect(l,a,-2,-5,4,2,GOLD)
	for a in [[150,114],[156,112],[160,118],[170,114],[187,89],[183,114]]:
		var v=Vector2(a[0],a[1])
		if l.bounds.has_point(v): house(l,v*16,a[0] in [156,187])
	for v in [Vector2(146,122),Vector2(150,120),Vector2(154,125),Vector2(182,121),Vector2(172,87)]:
		if l.bounds.has_point(v): sail(l,v*16+Vector2(0,round(2*sin(t*2+v.x))))
	for k in C.SITES:
		var v=C.at(k)
		if v.x<132 or not l.bounds.has_point(v): continue
		var p=v*16
		if k in ["first","second","sail"]:
			var lit=s.sea.stage>=5 or k=="first" and s.sea.stage==4
			for dx in [-22,22]:
				rect(l,p,dx-3,-35,6,38,INK)
				rect(l,p,dx-2,-28,4,27,RED)
				rect(l,p,dx-4,-4,8,5,INK)
			rect(l,p,-29,-34,58,4,RED)
			rect(l,p,-34,-38,68,4,INK)
			rect(l,p,-27,-26,54,2,GOLD)
			for j in 3: l.draw_arc(p-Vector2(0,14),10+j*3,t+j,t+j+PI*1.6,18,JADE if lit else Color("fff8c8"),1.4)
			l.draw_circle(p-Vector2(0,14),5,JADE if lit else GOLD)
		elif k=="pool":
			for j in 4:
				var z=p+Vector2((j%2)*25-26,(j/2)*17-14)
				rect(l,z,0,0,24,16,Color("a96450"))
				rect(l,z,2,2,21,13,Color("87d5c7"))
				poly(l,z,[[2,11],[10,3],[19,11]],IVORY)
		else: lantern(l,p+Vector2(10,0))
		l.mark(p-Vector2(0,45 if k in ["first","second","sail"] else 20),GOLD)
	for i in 12:
		var h=s.sea.homes[i]
		var v=l.g.sea.folk.resident_pos(h,i)
		if l.bounds.has_point(v) and map.open(v) and i%3==s.sea.turns%3: person(l,v*16,i%4,false)
	for i in 4:
		var a=s.folk[s.sea.crew[i]].actor
		if l.g.People.on_duty(l.g,s.sea.crew[i]) and l.bounds.has_point(a.pos): person(l,(a.pos*16).round(),i,true)

static func person(l,p,i,named):
	var col=[Color("207d93"),RED,Color("544079"),Color("348868")][i]
	var dy=round(sin(l.t*7+i))
	rect(l,p,-6,3,12,3,Color("24334466"))
	rect(l,p,-4,1,3,4+dy,INK)
	rect(l,p,1,1,3,4-dy,INK)
	rect(l,p,-6,-9,12,11,INK)
	rect(l,p,-5,-9,10,10,col if named else Color("996453"))
	rect(l,p,-5,-4,10,2,GOLD)
	rect(l,p,-6,-17,12,10,INK)
	rect(l,p,-4,-15,8,7,Color("ffd094"))
	for x in [-3,2]: rect(l,p,x,-13,1,2,INK)
	poly(l,p,[[-10,-15],[0,-22],[10,-15]],GOLD if named else Color("e2ad65"))
	rect(l,p,-9,-16,18,2,col)
	if named:
		var id=l.g.s.sea.crew[i]
		if l.g.Agent.invitation(l.g,id):
			var at=p-Vector2(0,30+dy)
			l.draw_circle(at,6,INK)
			rect(l,at,-1,-4,2,5,GOLD)
			rect(l,at,-1,2,2,2,GOLD)
		else: l.mark(p-Vector2(0,25),JADE)

static func beast(l,a,p,tint):
	var queen=a.id=="reef_mother"
	var color=Color("6f447d") if a.thorn else Color("ca473d") if not queen else Color("235167")
	if a.get("foam",0)>l.t and queen:
		l.draw_circle(p,67,Color("fa684e35"))
		l.draw_arc(p,67,0,TAU,44,Color("ff8162"),2)
		l.draw_arc(p,67*(1-(a.foam-l.t)/1.8),0,TAU,44,IVORY,1.5)
	var q=p-Vector2(0,6+round(2*sin(l.t*4)))
	for i in [-1,1]:
		for j in 3:
			l.draw_line(q+Vector2(i*4,-4+j*4),q+Vector2(i*(16-j),j*5-5),INK,3)
		l.draw_circle(q+Vector2(i*14,-5),6,color*tint)
		rect(l,q,i*14-3,-11,6,3,IVORY)
	l.draw_circle(q,12,INK)
	l.draw_circle(q,10,color*tint)
	for i in [-1,1]: rect(l,q,i*4-1,-4,3,4,GOLD)
	if queen:
		if a.get("crack",0)<=l.t: l.draw_arc(q,15,0,TAU,8,JADE,2)
		poly(l,q,[[-7,-9],[-9,-18],[0,-14],[9,-18],[7,-9]],GOLD)

static func overlay(ui):
	var g=ui.g
	var s=g.s
	var r=g.sea
	if ui.p.x>=132:
		var season=r.Folk.weather(s)
		if season==2:
			for i in 5:
				var start=Vector2(fposmod(i*333+s.clock*26,ui.size.x+550)-260,i*154)
				ui.draw_circle(start,255,Color("e4f4ff0d"))
		if season==1:
			for i in 38:
				var point=Vector2(fposmod(i*151-s.clock*171,ui.size.x),fposmod(i*19+s.clock*75,ui.size.y))
				ui.draw_line(point,point+Vector2(-8,5),Color("ffedd27f"),2)
	if s.sea.wear:
		var point=ui.center+Vector2(0,6)
		ui.draw_polyline(PackedVector2Array([point+Vector2(-16,0),point+Vector2(-2,4),point+Vector2(14,-1),point+Vector2(21,4*sin(s.clock*6))]),JADE,4)
	if "tide" in s.skills or s.sea.stage>=3:
		var cd=ceili(maxf(s.sea.tide-s.clock,0))
		ui.button(Vector2(ui.size.x-ui.safe-76,303),128,"退潮 "+str(cd) if cd else "退潮 18","sea_cast",cd==0,67)
	if r.ring>s.clock:
		var v=ui.center+(r.center-ui.p)*48
		for i in 4: ui.draw_arc(v,maxf(2,(0.75+s.clock-r.ring)*340-i*11),0,TAU,64,Color(JADE,(r.ring-s.clock)*1.22),4)
	if r.folk.until>s.clock and ui.game.remaining<=0 and g.enemy(ui.p,7)==null:
		ui.text(ui.center-Vector2(0,156),r.folk.greeting,21,JADE,true,true,580)
	for k in C.SITES:
		var v=C.at(k)
		if v.distance_to(ui.p)<6:
			var z=ui.center+(v-ui.p)*48-Vector2(0,94)
			if z.y<165 or z.y>550 or z.x<ui.safe+296 or z.x>ui.size.x-ui.safe-210: continue
			if z.distance_to(ui.center)<92 or g.guild.IDS.any(func(who):return z.distance_to(ui.center+(g.guild.actor(s,who).pos-ui.p)*48-Vector2(0,52))<74): continue
			ui.text(z,C.SITES[k][1],20,IVORY,true,true)
