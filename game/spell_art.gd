extends RefCounted
# Render in the same 16-pixel space as Landscape. Animation is sampled from
# game time. No particles run independently while a menu is open.
const Encounters=preload("res://encounters512.gd")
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
const GLACIER=Color("377fdb")
const FROST=Color("b8faff")
const ROCK=Color("773e38")
const OCHRE=Color("da8442")
const MOON=Color("e6b8ff")
const ELEMENT={"fire":FLAME,"spike":FROST,"bolt":STORM,"gale":MINT,"quake":SUN}

func _diamond(l, pos, dir, long, wide, c):
	# One mask replaces the per-particle polygon tessellation and allows
	# adjacent embers, ice shards and flares to share a draw call.
	if wide<0.65 or long<0.65 or dir.is_zero_approx(): return
	l.draw_set_transform(pos,dir.angle())
	l.draw_texture_rect_region(l.east.atlas.texture,Rect2(-long,-wide,long*2,wide*2),l.east.tiles.shard,c)
	l.draw_set_transform(Vector2.ZERO)

func _ring(l, p, r, c, width=1.0):
	if r<0.5: return
	l.draw_arc(p,r,0.0,TAU,32,c,width)

# Art reacts to the same attack timers as combat. No separate animation clock.
func mantle(l,m,p,c):
	var angry=m.hp*2<=m.max_hp
	var frost=m.id=="watcher"
	var hue=MINT if l.g.combat.boss.open(m) else FLAME if angry else FROST if frost else SUN
	var raised=m.warn>0 or m.get("roar",0)>0 or m.get("stomp",0)>0
	var breath=sin(l.t*(8 if raised else 4))
	l.east.glow(p-Vector2(0,7),72 if raised else 55,hue,0.54+0.12*breath)
	for sign_ in [-1,1]:
		var anchor=p+Vector2(sign_*8,-7)
		if frost or m.thorn:
			l.draw_set_transform(anchor,sign_*(breath*0.13-(0.33 if raised else 0.0)),Vector2(-sign_,1))
			l.east.icon("feather" if frost else "thorn_leaf",Vector2(-9,-4),1.35,c)
			l.draw_set_transform(Vector2.ZERO)
		elif m.get("breed","")!="bell":
			l.east.icon("crystal",anchor+Vector2(sign_*4,-3),1.1,Color("ffcc8e")*c)
		if l.low: continue
		for i in 3:
			var h=fmod(l.t*16+9*i,26)
			var at=anchor+Vector2(sign_*(11+sin(i+h*0.28)*3),8-h)
			_diamond(l,at,Vector2.UP,3,1.5,Color(hue,1-h/28.0))

func dash(l,p,col):
	var d=l.g.s.dash
	var u=clampf(1-l.g.s.roll/0.26,0,1)
	var apex=sin(u*PI)
	var center=p-Vector2(0,6+4*apex)
	# Anchor the first echo at takeoff and let it dissipate on landing.
	for i in range(2 if l.low else 4,0,-1):
		var offset=d*minf(45*u,i*6)
		var glow=apex*(0.44-0.08*i)
		l.east.sprite("hero",Rect2(center-offset-Vector2(12,11),Vector2(24,24)),col,preload("res://traveler512.gd").DASH,Color(0.52,1,0.92,glow))
	if l.low: return
	for side in [-1,1]:
		var at=center+d.orthogonal()*side*(7+apex*6)-d*(8+side*3)
		_diamond(l,at,d,18*apex,1.4,Color(MINT,apex))
		_diamond(l,at+d*6,d,9*apex,0.86,Color(CORE,apex))
		l.east.icon("star",at-d*(9+u*14),0.83,Color(CORE,apex))

func weave(l,a,body):
	var hand=body+a.look*14-Vector2(0,4)
	var u=clampf(1-a.cast/0.31,0,1)
	var radius=4+sin(PI*u)*4
	l.east.glow(hand,36+radius*2,MINT,0.55+0.28*sin(PI*u))
	l.draw_arc(hand,radius,0,TAU,7,CORE,1.3)
	l.east.icon("star",hand,1.1,Color.WHITE)
	if l.low: return
	for i in 3:
		var dir=Vector2.from_angle(u*3+i*TAU/3)
		_diamond(l,hand+dir*(radius+3),dir,3.5,1.6,MINT)

func slash(l,a,p,key="hero"):
	var u=clampf(1-a.swing/0.24,0,1)
	var side=-1 if a.get("combo",0)==1 else 1
	var start=a.look.angle()-1.25*side
	var theta=start+(1-(1-u)*(1-u))*2.5*side
	start=lerpf(start,theta,smoothstep(0.5,1.0,u))
	var head=Vector2.from_angle(theta)
	var finish=a.get("combo",0)==2
	var radius=31 if finish else 26
	var tint=FLAME if finish else SUN
	var tool=key
	if key=="hero":
		var slots=l.g.s.study.slots
		tool=preload("res://traveler512.gd").weapon(slots)
		if slots.weapon=="arc": tint=MOON
		elif slots.weapon=="blade" and finish: tint=Color("ff9646")
	if u>0.02 and absf(theta-start)>0.02:
		l.draw_arc(p,radius-3,start,theta,15,Color(tint,0.36),7.0)
		l.draw_arc(p,radius,start,theta,15,tint,3.5)
		l.draw_arc(p,radius+1,lerpf(start,theta,0.17),theta,13,CORE,1.6)
	l.draw_set_transform(p+head*(radius-9),theta+PI/2)
	l.east.icon(tool,Vector2.ZERO,1.17 if tool=="arc_sword" else 1.42)
	l.draw_set_transform(Vector2.ZERO)
	if not l.low:
		l.east.glow(p+head*radius,32,tint,0.88)
		_diamond(l,p+head*radius,head,5,1.4,CORE)
		for j in 3:
			var ray=Vector2.from_angle(lerpf(theta,start,(j+1)*0.24))
			_diamond(l,p+ray*(radius+5+j),ray.orthogonal(),4.6-j,1.3,Color(tint,1-u))

func charge(l,m,p,tip):
	var progress=clampf(1-m.warn/(m.get("tell",0.8)+0.01),0,1)
	var v=m.aim.orthogonal()*3
	var center=p.lerp(tip,0.23+0.65*progress)
	l.draw_polyline(PackedVector2Array([center+v,center+m.aim*4,center-v]),CORE,1.8)
	if m.get("elite",false) and not m.thorn:
		# Show the committed stop. The damaging stomp still has its own tell.
		l.draw_arc(tip,6.5,0,TAU,8,INK,3)
		l.draw_arc(tip,6.5,0,TAU,8,SUN,1)
	if l.low: return
	l.east.glow(center,23,SUN,0.65)
	l.east.glow(p-Vector2(0,5),45,FLAME,0.32+0.4*progress)

func _guide(l):
	var cue=l.g.combat.fire_guide
	if not cue or cue.until<=l.t or l.g.guild.watch!="": return
	var at=cue.at*16
	var tip=cue.end*16
	var alpha=clampf((cue.until-l.t)*4.0,0,1)
	var hue=Color(FLAME if cue.kind=="wall" else SUN,alpha)
	if cue.kind!="wall":
		var radius=Combat.REACH.fire*16
		for i in 16:
			var start=i*TAU/16
			l.draw_arc(at,radius,start,start+0.23,6,Color(INK,0.68*alpha),2.8)
			l.draw_arc(at,radius,start,start+0.23,6,hue,1.1)
	if cue.kind=="empty": return
	var dir=at.direction_to(tip)
	for i in range(15,int(at.distance_to(tip))-5,8):
		var p=at+dir*i
		l.draw_line(p,p+dir*4,Color(INK,0.72*alpha),2.7)
		l.draw_line(p,p+dir*4,hue,1.3)
	if cue.kind=="wall":
		l.east.disc(tip,7,Color(INK,0.88*alpha))
		for i in [-1,1]:
			var axis=Vector2(i,1)*3.5
			l.draw_line(tip-axis,tip+axis,hue,2.2)
	else:
		_diamond(l,tip,dir,7,4,Color(INK,alpha))
		_diamond(l,tip,dir,5,2.4,hue)

func _fire(l,b,t):
	var d=b.dir
	var p=b.pos*16-Vector2(0,4)
	var glow=8.0+sin(40*t)
	l.east.glow(p,67,Color("ff8f29"),0.84)
	if b.age>0.15:
		var trail=minf((b.age-0.15)*228,37)
		var wobble=d.orthogonal()*sin(35*t)*3
		var v=d.orthogonal()
		l.draw_colored_polygon(PackedVector2Array([p-d*trail+wobble,p+v*8,p+d*9,p-v*8]),RED)
		for j in range(0,5,2 if l.low else 1):
			var offset=v*(j-2)*2.3
			var tip=p+offset
			var tail=tip-d*trail*(0.4+0.19*(2-abs(j-2))+0.1*sin(t*25+j))
			l.draw_line(tail+wobble*0.7,tip,FLAME,4)
			l.draw_line(tail.lerp(tip,0.3),tip,SUN,2)
			_diamond(l,tail-d*4+offset*1.6,d,2.5,1.2,SUN)
	l.east.disc(p,glow+1.5,RED)
	l.east.disc(p,glow,FLAME)
	l.east.disc(p+d*1.3,glow*0.76,SUN)
	l.east.disc(p+d*2.6,glow*0.49,CORE)
	_diamond(l,p+d*4,d,7,2,Color.WHITE)

func _swirl(l,b,t):
	var p=b.pos*16
	var d=b.dir
	var a=d.angle()
	var hue=SUN if b.get("returning",false) else MINT
	# A pair of cutting edges with staggered afterimages.
	for side in [-1,1]:
		var center=p-d*16+d.orthogonal()*(4.0*side)
		var theta=a+0.43*side
		for j in (1 if l.low else 3):
			var z=center-d*j*4
			l.draw_arc(z,18,theta-0.82,theta+0.82,14,Color(SEA,0.72-j*0.22),6-j)
			l.draw_arc(z,18,theta-0.8,theta+0.8,14,Color(hue,1.0-j*0.28),4-j)
		l.draw_arc(center,18.5,theta-0.8,theta+0.8,14,CORE,1.6)
		for j in 4:
			var trail=fposmod(t*37+j*6,25)
			var r=p-d*trail+d.orthogonal()*side*(11+j*2+sin(trail)*2)
			_diamond(l,r,d,4.0,1.25,CORE if j%2 else hue)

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
	l.east.glow(p,62,ARC,0.85*w)
	if not l.low: l.east.glow(p+ray,51,Color("cb92ff"),0.88*w)
	_ring(l,p,8+15*age,Color(STORM,w),2)
	_ring(l,p,7+15*age,Color(CORE,w))
	for j in 4:
		var spoke=Vector2.RIGHT.rotated(j*PI/2+age*0.81)
		_diamond(l,p+spoke*(5+age*20),spoke,9*w,2*w,Color(CORE,fade))

func _burst(l,p,u,radius):
	var r=radius*16*(1-pow(1-u,3))
	var fade=1-u
	l.east.glow(p,2.9*r,SUN,0.63*fade)
	l.draw_circle(p,r,Color(RED,0.31*fade))
	_ring(l,p,r,Color(RED,fade),4.6)
	_ring(l,p,r-1,Color(SUN,fade),2.4)
	for j in range(0,12,2 if l.low else 1):
		var d=Vector2.RIGHT.rotated(j*TAU/12)
		var z=p+d*(r*(0.65+0.13*sin(j*31.6)))
		var s=fade*(1.0+0.22*sin(j*88.9))
		_diamond(l,z,d,15*s,6*s,FLAME)
		_diamond(l,z,d,10*s,3.3*s,SUN)
		var ember=p+d*r*(1.0+0.32*u)+Vector2.UP*11*u
		_diamond(l,ember,d,4*s,2*s,Color(CORE,fade))
	# Shell opens away from the target to reveal the damage and remaining HP.
	l.east.disc(p,14*fade,Color(FLAME,0.85*fade))
	if u<0.42:
		l.east.disc(p,11*(1-u/0.42),CORE)
		_diamond(l,p,Vector2.RIGHT,32*(1-u/0.42),3,CORE)

# A stepped silhouette keeps the airborne shard distinct from a thorn.
func _ice(l,b,t):
	for ray in b.rays:
		if not l.bounds.has_point(ray.pos): continue
		var d=ray.dir
		var v=d.orthogonal()
		var p=(ray.pos*16+Vector2.UP*4).round()
		if not l.low: l.east.glow(p,46,ARC,0.79)
		var n=fposmod(t*46,8)
		for i in 3:
			var dot=p-d*(11+n+i*6)+v*(3-i*3)
			l.draw_rect(Rect2(dot.round(),Vector2(2,2)),FROST if i==0 else GLACIER)
		l.draw_line(p-d*17,p+d*6,Color(GLACIER,0.45),7)
		_diamond(l,p,d,14,5,INK)
		_diamond(l,p,d,12,4,GLACIER)
		_diamond(l,p+v+d*2,d,10,2.5,FROST)
		l.draw_line((p-d*5).round(),(p+d*11).round(),CORE,1.6)
		_diamond(l,p-d*6+v*4,v,3,1.5,Color.WHITE)

func _snow(l,p,u):
	var v=1-u
	var radius=4+(1-v*v)*17
	l.east.glow(p,71,FROST,0.72*v)
	for i in 6:
		var d=Vector2.UP.rotated(i*TAU/6)
		var tip=(p+d*radius).round()
		var root=(p+d*(radius-11*v)).round()
		l.draw_line(root,tip,Color(GLACIER,v),3)
		l.draw_line(root,tip,Color(FROST,v),1.4)
		for side in [-1,1]:
			l.draw_line(tip-d*5,tip+d.orthogonal()*side*4*v,Color(FROST,v),1.6)
		_diamond(l,tip+d*u*4,d,4*v,2*v,CORE)

func _crescent(l,b,t):
	var p=b.pos*16
	var d=b.dir
	var a=d.angle()
	for i in 3:
		var c=p-d*(22+4*i)
		l.draw_arc(c,22,a-1.15,a+1.15,18,Color(STORM,0.53-0.18*i),6-i)
		l.draw_arc(c,22,a-1.08,a+1.08,18,Color(MOON,0.9-0.34*i),3-i)
	l.draw_arc(p-d*22,23,a-0.96,a+0.96,18,CORE,1.6)
	for i in [-1,1]:
		var tip=p-d*11+d.orthogonal()*20*i
		_diamond(l,tip,d,7,2.0,MOON)
		_diamond(l,tip-d*5,d.orthogonal(),3+sin(t*27),1.0,CORE)

func _stone(l,p,height,lit):
	var x=p.round()
	var w=3 if height<7 else 4
	var h=roundi(height)
	l.draw_rect(Rect2(x+Vector2(-w-1,-h+2),Vector2(2*w+2,h)),INK)
	l.draw_rect(Rect2(x+Vector2(-w,-h),Vector2(2*w,h+1)),ROCK)
	l.draw_rect(Rect2(x+Vector2(-w,-h),Vector2(w-1,h)),OCHRE)
	l.draw_rect(Rect2(x+Vector2(-w+1,-h-2),Vector2(2*w-2,3)),SUN if lit else OCHRE)
	if lit:
		l.draw_rect(Rect2(x+Vector2(-w+1,-h-2),Vector2(w,2)),CORE)
		l.draw_rect(Rect2(x+Vector2(-w,-h+2),Vector2(2,3)),SUN)

func _fault(l,p,r,u):
	var v=1-u
	var d=Vector2.RIGHT
	l.draw_circle(p,r,Color(OCHRE,0.34*v))
	_ring(l,p,r,Color(ROCK,v),5)
	_ring(l,p,r-1,Color(SUN,v),2)
	for j in 9:
		var pt=p+d*(r*0.78+u*9)
		_stone(l,pt-Vector2(0,12*sin(PI*u)),4+v*(3+j%4),true)
		_diamond(l,pt+d*8,d,4*v,2*v,CORE)
		d=d.rotated(TAU/9)

func _earth(l,b,p):
	if b.get("spent",false): return
	var radius=16*Combat.QUAKE_RADIUS
	var fade=clampf((Combat.FIELD_TIME-b.age)*3.0,0.0,1.0)
	var pulse=0.6+0.4*cos(b.age*9)
	l.draw_circle(p,radius,Color(ROCK,0.17*fade))
	_ring(l,p,radius,Color(ROCK,0.68*fade),2.5)
	_ring(l,p,radius-1,Color(SUN,0.78*fade),1)
	var d=Vector2.RIGHT.rotated(0.18)
	for i in 8:
		var v=d.orthogonal()
		var end=(p+d*(radius-1)).round()
		var seam=PackedVector2Array([(p+d*(10+sin(i*43)*3)).round(),(p+d*20-v*4).round(),(p+d*25+v*4).round(),end])
		l.draw_polyline(seam,Color(ROCK,0.77*fade),3)
		l.draw_polyline(seam,Color(SUN,0.66*fade),1)
		if b.advanced and fade>0.06:
			_stone(l,end,(7+3*pulse)*fade,true)
			var spark=end+Vector2.UP*(13+fposmod(b.age*21+i,9))
			l.draw_rect(Rect2(spark.round(),Vector2(2,2)),Color(CORE,fade))
		else:
			_diamond(l,end,d,3*fade,2,Color(SUN,fade))
		d=d.rotated(TAU/8)

func _echo(l,b,p):
	var phase=clampf(b.age/Combat.ECHO_DELAY,0,1)
	var r=Combat.ECHO_RADIUS*16
	l.draw_circle(p,r,Color(STORM,0.23))
	_ring(l,p,r,Color(STORM,0.8),3)
	_ring(l,p,r,ARC,1)
	_ring(l,p,r*(1-phase),CORE,1.3)
	for j in 4:
		var dir=Vector2.RIGHT.rotated(j*PI/2+phase*1.24)
		_diamond(l,p+dir*r,dir,6,3,STORM)
		_diamond(l,p+dir*r,dir,4,2,CORE)

func _embers(l,b,p):
	var r=Combat.CINDER_RADIUS*16
	var fade=clampf((Combat.FIELD_TIME-b.age)*2.0,0,1)
	l.draw_circle(p,r,Color(RED,0.28*fade))
	_ring(l,p,r,Color(FLAME,fade),1.5)
	for i in range(0,12,2 if l.low else 1):
		var phase=fposmod(b.age*2+i*0.27,1)
		var d=Vector2.RIGHT.rotated(i*TAU/12)
		var at=p+d*(r-3-9*sin(i*42.73))+Vector2.UP*phase*10
		_diamond(l,at,Vector2.UP,6-2*phase,2.6,Color(FLAME,(1-phase)*fade))
		_diamond(l,at,Vector2.UP,3,1.3,Color(SUN,(1-phase)*fade))

func _prism(l,m,p,t):
	var tone=ELEMENT.get(m.get("resist",""),MOON)
	for i in 3:
		var d=Vector2.RIGHT.rotated(t*1.9+i*TAU/3.0)
		var z=(p+d*Vector2(17,9)+Vector2.UP*5).round()
		_diamond(l,z,Vector2.UP,6,4,INK)
		_diamond(l,z,Vector2.UP,5,3,tone)
		_diamond(l,z+Vector2(-1,-1),Vector2.UP,2,1,CORE)


func _effect(l,e,t):
	var p=e.pos*16
	var v=clampf(e.ttl/e.span,0.01,0.999)
	var u=1-v
	if not l.low and e.kind in ["mantle59","vortex59","beacon59"]:
		preload("res://creatures511.gd").seal(l,p,e.kind,u)
	match e.kind:
		"mantle59":
			for i in 8:
				var d=Vector2.UP.rotated(i*PI/4+.42*u)
				var ice=p+d*(30-13*u)
				_diamond(l,ice,d,3*v,8*v,Color(ARC if i%2 else FLAME,v))
				_diamond(l,ice,d,1.5*v,4*v,Color(CORE,v))
			_ring(l,p,17,Color(MINT,v),2.0)
		"vortex59":
			for i in 3:
				var a=i*TAU/3+u*3.4
				var r=14+46*(1-v*v)
				l.draw_arc(p,r,a-1.6,a,12,Color(MINT,v),2)
				var d=Vector2.RIGHT.rotated(a)
				_diamond(l,p+d*r,d.orthogonal(),3*v,7*v,Color(SUN,v))
		"beacon59":
			for i in 5:
				var d=Vector2.UP.rotated(i*TAU/5-u*2)
				var pt=p+d*(8+14*v)+Vector2.UP*30*u
				l.draw_line(pt,pt+Vector2.DOWN*9*v,Color(FLAME,v),3)
				_diamond(l,pt,Vector2.UP,2*v,6*v,Color(SUN if i%2 else ARC,v))
		"burst": _burst(l,p,u,Combat.FIRE_RADIUS)
		"lava": _burst(l,p,u,Combat.LAVA_RADIUS)
		"spread": _burst(l,p,u,Combat.SPREAD_RADIUS)
		"snow": _snow(l,p,u)
		"fault": _fault(l,p,Combat.QUAKE_RADIUS*16*(1-v*v),u)
		"fault_stop": _fault(l,p,14*(1-v*v),u)
		"mirror","shell":
			var tone=MOON if e.kind=="mirror" else SUN
			for i in 6:
				var theta=i*TAU/6+0.22*u
				var d=Vector2.UP.rotated(theta)
				var edge=p+d*(17+8*u)
				_diamond(l,edge,d,5*v,9*v,Color(INK,v))
				_diamond(l,edge,d,4*v,8*v,Color(tone,v))
				_diamond(l,edge+d*1.7,d,1.5*v,5*v,Color(CORE,v))
			_ring(l,p,17+8*u,Color(tone,v),1.6)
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
			if not l.low:
				var center=p-Vector2(0,6)
				l.east.glow(center,43 if small else 65,color,0.78*v)
				l.east.icon("star",center,(2.4 if small else 3.4)*v+0.2,Color(CORE,v))
			for j in count:
				var d=Vector2.RIGHT.rotated(j*TAU/count+0.8)
				var z=p+d*((12 if small else 22)*(1-v*v)+4)-Vector2(0,5)
				_diamond(l,z,d,6*v,2.2*v,color if j%2 else CORE)

func _boss(l,m,p):
	var b=l.g.combat.boss
	if m.get("roar",0)>0:
		var r=b.SPREAD*16
		l.east.glow(p,r*2.3,RED,0.34)
		l.draw_circle(p,r,Color("ee492b57"))
		_ring(l,p,r,RED,3.5)
		_ring(l,p,r,SUN)
		_ring(l,p,r*clampf(m.roar/b.ROAR,0,1),CORE,1.8)
		Encounters.evade(l,p,r,false,m.roar/b.ROAR)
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
			Encounters.evade(l,p,inner,true,v)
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
	_guide(land)
	for b in s.missiles:
		if not land.bounds.has_point(b.pos): continue
		match b.kind:
			"quake": _earth(land,b,b.pos*16)
			"cinder": _embers(land,b,b.pos*16)
			"echo": _echo(land,b,b.pos*16)
	for m in s.monsters:
		if m.hp<=0 or not land.bounds.has_point(m.pos): continue
		var p=m.pos*16
		if m.get("breed","")=="prism": _prism(land,m,p,s.clock)
		if m.get("elite",false):
			_boss(land,m,p)
			var c=FLAME if m.hp*2<m.get("max_hp",145) else SUN
			var z=p+Vector2(0,-38)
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
			Encounters.evade(land,p,r,false,m.stomp/land.g.combat.boss.STOMP)
			_ring(land,p,r,Color("ab152d"),3)
			_ring(land,p,r,Color("ffe274"),1)
			_ring(land,p,r*clampf(1.01-m.stomp/land.g.combat.boss.STOMP,0.02,1),CORE,1.6)
	for b in s.missiles:
		if b.kind=="spike":
			_ice(land,b,s.clock)
			continue
		if not land.bounds.has_point(b.pos): continue
		match b.kind:
			"fire": _fire(land,b,s.clock)
			"gale": _swirl(land,b,s.clock)
			"arc": _crescent(land,b,s.clock)
	for e in s.effects:
		if land.bounds.has_point(e.pos): _effect(land,e,s.clock)
