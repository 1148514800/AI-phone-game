extends RefCounted
# Render in the same 16-pixel space as Landscape. Animation is sampled from
# game time. No particles run independently while a menu is open.
const Combat=preload("res://combat.gd")
const FLAME=Color("ff632b")
const RED=Color("a72b37")
const SUN=Color("ffd453")
const CORE=Color("fffade")
const STORM=Color("5a47d9")
const ARC=Color("8ddfff")
const MINT=Color("61ffdc")
const SEA=Color("106371")
const INK=Color("1b253d")

func _diamond(l, pos, dir, long, wide, c):
	# Fade out before the four vertices collapse to a sub-pixel polygon.
	if wide<0.65 or long<0.65 or dir.is_zero_approx(): return
	var u=dir*long
	var v=dir.orthogonal()*wide
	l.draw_colored_polygon(PackedVector2Array([pos+u,pos+v,pos-u,pos-v]),c)

func _ring(l, p, r, c, width=1.0):
	if r<0.5: return
	l.draw_arc(p,r,0.0,TAU,32,c,width)

func _fire(l,b,t):
	var d=b.dir
	var p=b.pos*16-Vector2(0,4)
	var glow=8.0+sin(40*t)
	l.draw_circle(p,16,Color(FLAME,0.19))
	l.draw_circle(p,12,Color(FLAME,0.36))
	if b.age>0.15:
		var trail=minf((b.age-0.15)*228,37)
		var wobble=d.orthogonal()*sin(35*t)*3
		var v=d.orthogonal()
		l.draw_colored_polygon(PackedVector2Array([p-d*trail+wobble,p+v*8,p+d*9,p-v*8]),RED)
		for j in 5:
			var offset=v*(j-2)*2.3
			var tip=p+offset
			var tail=tip-d*trail*(0.4+0.19*(2-abs(j-2))+0.1*sin(t*25+j))
			l.draw_line(tail+wobble*0.7,tip,FLAME,4)
			l.draw_line(tail.lerp(tip,0.3),tip,SUN,2)
			_diamond(l,tail-d*4+offset*1.6,d,2.5,1.2,SUN)
	l.draw_circle(p,glow+1.5,RED)
	l.draw_circle(p,glow,FLAME)
	l.draw_circle(p+d*1.3,glow*0.76,SUN)
	l.draw_circle(p+d*2.6,glow*0.49,CORE)
	_diamond(l,p+d*4,d,7,2,Color.WHITE)

func _swirl(l,b,t):
	var p=b.pos*16
	var d=b.dir
	var a=d.angle()
	# A pair of cutting edges with staggered afterimages.
	for side in [-1,1]:
		var center=p-d*16+d.orthogonal()*(4.0*side)
		var theta=a+0.43*side
		for j in 3:
			var z=center-d*j*4
			l.draw_arc(z,18,theta-0.82,theta+0.82,14,Color(SEA,0.72-j*0.22),6-j)
			l.draw_arc(z,18,theta-0.8,theta+0.8,14,Color(MINT,1.0-j*0.28),4-j)
		l.draw_arc(center,18.5,theta-0.8,theta+0.8,14,CORE,1.6)
		for j in 4:
			var trail=fposmod(t*37+j*6,25)
			var r=p-d*trail+d.orthogonal()*side*(11+j*2+sin(trail)*2)
			_diamond(l,r,d,4.0,1.25,CORE if j%2 else MINT)

func _bolt(l,p,ray,age):
	var fade=clampf(1.9-2.0*age,0,1)
	var d=ray.normalized()
	var v=d.orthogonal()
	var torn=PackedVector2Array([p])
	var count=clampi(ceili(ray.length()/11.0),3,14)
	var step=floori(age*9)
	var reverse=1.0 if step%2 else -1.0
	for i in range(1,count):
		var x=sin(i*2.5+step*0.71)*5+reverse*3
		torn.append((p+ray*(float(i)/count)+v*x).round())
		reverse*=-1
	torn.append(p+ray)
	if ray.length()>1:
		for j in range(1,count,3):
			var branch=torn[j]+v*10*reverse-d*4
			l.draw_polyline(PackedVector2Array([torn[j],branch,branch-d*8+v*4*reverse]),Color(ARC,fade),1.4)
			reverse*=-1
		l.draw_polyline(torn,Color(STORM,0.3*fade),12)
		l.draw_polyline(torn,Color(STORM,fade),6)
		l.draw_polyline(torn,Color(ARC,fade),3.6)
		l.draw_polyline(torn,Color(CORE,fade),1.8)
	var w=1.0-age
	l.draw_circle(p,13*w,Color(ARC,0.48))
	_ring(l,p,8+15*age,Color(STORM,w),2)
	_ring(l,p,7+15*age,Color(CORE,w))
	for j in 4:
		var spoke=Vector2.RIGHT.rotated(j*PI/2+age*0.81)
		_diamond(l,p+spoke*(5+age*20),spoke,9*w,2*w,Color(CORE,fade))

func _burst(l,p,u):
	var r=Combat.FIRE_RADIUS*16*(1-pow(1-u,3))
	var fade=1-u
	l.draw_circle(p,r,Color(RED,0.31*fade))
	_ring(l,p,r,Color(RED,fade),4.6)
	_ring(l,p,r-1,Color(SUN,fade),2.4)
	for j in 12:
		var d=Vector2.RIGHT.rotated(j*TAU/12)
		var z=p+d*(r*(0.65+0.13*sin(j*31.6)))
		var s=fade*(1.0+0.22*sin(j*88.9))
		_diamond(l,z,d,15*s,6*s,FLAME)
		_diamond(l,z,d,10*s,3.3*s,SUN)
		var ember=p+d*r*(1.0+0.32*u)+Vector2.UP*11*u
		_diamond(l,ember,d,4*s,2*s,Color(CORE,fade))
	# Shell opens away from the target to reveal the damage and remaining HP.
	l.draw_circle(p,14*fade,Color(FLAME,0.85*fade))
	if u<0.42:
		l.draw_circle(p,11*(1-u/0.42),CORE)
		_diamond(l,p,Vector2.RIGHT,32*(1-u/0.42),3,CORE)

func _effect(l,e,t):
	var p=e.pos*16
	var v=clampf(e.ttl/e.span,0.01,0.999)
	var u=1-v
	match e.kind:
		"burst": _burst(l,p,u)
		"bolt": _bolt(l,p,e.ray*16,u)
		"spark":
			var radius=13+12*v
			_ring(l,p,radius,Color(FLAME,v),2.0)
			for i in 3:
				var a=t*12+i*TAU/3
				l.draw_arc(p,radius-3,a,a+1.42,8,Color(CORE,v),1.6)
				_diamond(l,p+Vector2.RIGHT.rotated(a)*radius,Vector2.RIGHT,2,3,SUN)
		"sweep":
			var a=e.ray.angle()-2.5+TAU*u
			l.draw_arc(p,33,a-2.5,a,18,Color(RED,v),5)
			l.draw_arc(p,35,a-2.7,a,18,Color(SUN,v),3)
			l.draw_arc(p,36,a-2.1,a,18,Color(CORE,v),1.5)
		"gust":
			for i in 3:
				var a=e.ray.angle()+i*TAU/3+u*2
				l.draw_arc(p,6+u*12,a,a+1.47,10,Color(MINT,v),2.2)
		"quake":
			_ring(l,p,(1-v*v)*Combat.STOMP_RADIUS*16,Color(RED,v),7)
			_ring(l,p,(1-v*v)*Combat.STOMP_RADIUS*16,Color(SUN,v),3)
		"rim","howl":
			var boss=l.g.combat.boss
			var r=16*lerpf(boss.SAFE,boss.RIM,u) if e.kind=="rim" else boss.SPREAD*16*(1-v*v)
			_ring(l,p,r,Color(RED,v),6)
			_ring(l,p,r,Color(SUN,v),2)
			for k in 12:
				var dir=Vector2.RIGHT.rotated(TAU*k/12+0.09)
				_diamond(l,p+dir*r,dir,7*v,3*v,CORE)
		"block":
			var a=e.ray.angle()
			l.draw_arc(p,15+u*5,a-0.95,a+0.95,12,Color(CORE,v),2.6)
			for i in [-1,0,1]:
				var d=e.ray.rotated(i*0.69)
				_diamond(l,p+d*(14+11*u),d,5*v,1.8*v,ARC)
		"strike","fall","shatter":
			var small=e.kind=="strike"
			var color=ARC if e.kind=="shatter" else SUN
			var count=5 if small else 10
			for j in count:
				var d=Vector2.RIGHT.rotated(j*TAU/count+0.8)
				var z=p+d*((9 if small else 21)*u+4)
				_diamond(l,z,d,5*v,1.9*v,color if j%2 else CORE)

func _boss(l,m,p):
	var b=l.g.combat.boss
	if m.get("roar",0)>0:
		var r=b.SPREAD*16
		l.draw_circle(p,r,Color("ee492b57"))
		_ring(l,p,r,RED,3.5)
		_ring(l,p,r,SUN)
		_ring(l,p,r*clampf(m.roar/b.ROAR,0,1),CORE,1.8)
		for k in 10:
			var u=Vector2.RIGHT.rotated(k*TAU/10)
			_diamond(l,p+u*(r+3),u,5,2.7,RED)
	elif m.get("echo",0)>0:
		var v=clampf(m.echo/b.ECHO,0,1)
		if m.thorn:
			for k in [-1.5,-0.5,0.5,1.5]:
				var dir=m.aim.rotated(k*Combat.FAN)
				var tip=dir*m.get("reach",13.6)*16
				l.draw_line(p,p+tip,Color("6a236086"),8)
				l.draw_line(p,p+tip,Color("ff775c"),1.1)
				_diamond(l,p+tip*(1-v),dir,6,2.2,CORE)
		else:
			var inner=b.SAFE*16
			var radius=b.RIM*16
			_ring(l,p,(radius+inner)*0.5,Color("c533445e"),radius-inner)
			_ring(l,p,radius,RED,3.5)
			_ring(l,p,radius,SUN)
			_ring(l,p,lerpf(inner,radius,v),CORE,1.6)
			_ring(l,p,inner,SEA,3)
			_ring(l,p,inner,MINT,1.25)
			for k in 8:
				var u=Vector2.RIGHT.rotated(k*TAU/8+0.4)
				_diamond(l,p+u*(inner+7),u,4,2,CORE)
	if b.open(m):
		var window=maxf(m.frozen,m.get("opening",0.0))
		var ratio=clampf(window/maxf(m.get("counter_span",2.0),0.1),0,1)
		l.draw_arc(p,19,-PI/2,-PI/2+TAU*ratio,36,SEA,2.6)
		l.draw_arc(p,19,-PI/2,-PI/2+TAU*ratio,36,MINT,1.0)
		# Distinct mint chevrons frame the counter window, independent of the bar.
		for side in [-1,1]:
			var z=p+Vector2(side*(19+sin(l.t*18)*2),-9)
			l.draw_polyline(PackedVector2Array([z+Vector2(side*4,-5),z,z+Vector2(side*4,5)]),SEA,3.4)
			l.draw_polyline(PackedVector2Array([z+Vector2(side*4,-5),z,z+Vector2(side*4,5)]),MINT,1.6)
	else:
		for k in 3:
			var axis=Vector2.RIGHT.rotated(l.t*1.3+TAU*k/3)
			var z=p+axis*Vector2(18,12)-Vector2(0,7)
			_diamond(l,z,Vector2.UP,5,3,INK)
			_diamond(l,z,Vector2.UP,4,2,ARC if m.thorn else FLAME)

func paint(land):
	var s=land.g.s
	for m in s.monsters:
		if m.hp<=0 or not land.bounds.has_point(m.pos): continue
		var p=m.pos*16
		if m.get("elite",false):
			_boss(land,m,p)
			var c=FLAME if m.hp*2<m.get("max_hp",145) else SUN
			var z=p+Vector2(0,-27)
			_diamond(land,z,Vector2.UP,5,5,INK)
			_diamond(land,z,Vector2.UP,3,3,c)
			for sign_ in [-1,1]:
				var wing=z+Vector2(5*sign_,-1)
				land.draw_line(wing,wing+Vector2(sign_*5,-3),INK,4.0)
				land.draw_line(wing,wing+Vector2(sign_*5,-3),c,2.0)
		if m.get("burn",0)>0:
			for i in 4:
				var phase=fposmod(s.clock*1.83+i*0.25,1.0)
				var spot=p+Vector2(sin(phase*5+i*9)*8,7-18*phase)
				_diamond(land,spot,Vector2.UP,4.3,2.6,FLAME)
				_diamond(land,spot,Vector2.UP,2.5,1.25,SUN)
		if Combat.armored(m):
			var a=m.aim.angle()
			land.draw_arc(p,14,a-1.1,a+1.1,12,INK,4.0)
			land.draw_arc(p,14,a-1.1,a+1.1,12,ARC,2.0)
			_diamond(land,p+m.aim*14,m.aim,3,3,CORE)
		if m.warn>0 and m.get("fan",false):
			for sign_ in [-1,1]:
				var end=p+m.aim.rotated(Combat.FAN*sign_)*m.get("reach",11.4)*16
				land.draw_line(p,end,Color("ef523b78"),6)
				land.draw_line(p,end,Color("ffe399b8"),1)
		if m.get("stomp",0)>0:
			var r=Combat.STOMP_RADIUS*16
			land.draw_circle(p,r,Color("e6383766"))
			_ring(land,p,r,Color("ab152d"),3)
			_ring(land,p,r,Color("ffe274"),1)
			_ring(land,p,r*clampf(1.01-m.stomp/land.g.combat.boss.STOMP,0.02,1),CORE,1.6)
	for b in s.missiles:
		if b.kind=="fire": _fire(land,b,s.clock)
		else: _swirl(land,b,s.clock)
	for e in s.effects:
		if land.bounds.has_point(e.pos): _effect(land,e,s.clock)
