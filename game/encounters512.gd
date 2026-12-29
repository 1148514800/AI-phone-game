extends RefCounted
# New silhouettes for the three relic guardians. Each change of posture
# uses the live windup, not a second clock counting down in the renderer.
const C=preload("res://creatures511.gd")
const SNOW=["211e36","38315c","394d79","4875a4","6caac4","7ae5fa","b6f6ff","e8fffe","ffba6d","ffc94d"]
const MOTH=["251939","402554","62437e","95508d","d64f66","ee8750","ffd476","ffffca","8ffff8","41bacb"]
const RAY=["1b1d3d","382953","53427a","78599f","b385d7","65caf1","75efe4","ffe6ab","ff9652","fc745a"]
const IRON=["251e34","423046","74404b","a75137","ee7f37","ffcf67","fef1d1","7ca3b0","486173","fb4349"]
const SAFE=Color("8affdc")

static func install(a):
	a._sprite("trap_hide",C.mirror([
		"....0......","...050...00","..0540..067","..043000078",
		".0043488878",".0654377777",".0543211111","05443287667",
		"03432187008","03211867594",".0218675433",".0018877222",
		"..054311111","..043220033",".067720.032",".00000..000"]),IRON)
	a._sprite("trap_jaw",["...000000...",".0067676700.","067777777760","087088880780",".0800780070.","..0..00..0.."],IRON)
	a._sprite("rill_mask",C.mirror([
		"....0.....","..0070...0","..07650006","..06533667",".005036775","0675327752",
		"0553327721",".023137711","..02187781","..03257751","..07667776","...0577111",
		"....036665",".....01223","......0000"]),SNOW)
	a._sprite("rill_paw",[".00000.","0766540","0555430","0303030","0606060",".0.0.0."],SNOW)
	a._sprite("moth_wing",[
		"...0000.......","..0766600.....",".0765444600...",".06533034560..",
		"065302803560..","0633087033500.","0333000032360.","02333332222360",
		".0222333331130","..001222211100","...0333211330.","..0554322330..",
		"..065503330...",".075503330....",".06003300.....",".00..00......."],MOTH)
	a._sprite("moth_chime",C.mirror([
		"0....","060..",".0600",".0366",".0276",".0066",".0811",".0226",
		".0635",".0633","06533","07766",".0000","...06","....0"]),MOTH)
	a._sprite("thunder_fin",[
		"000.............","0730000.........",".07553300.......",".0765553300.....",
		"..05506633500...","..033706653330..","...03257063350..","...032307633350.",
		"....02270633350.",".....02276355550","......0223355500",".......0222220..",
		"........00000..."],RAY)
	a._sprite("thunder_mask",C.mirror([
		"....00","...056","..0567",".03576","035763","023770","032073",".02098",
		".05332","..0655","...022","....00"]),RAY)
	a._sprite("evade",["00......","0700....","077700..",".0777700","..077770",".0777700","077700..","0700....","00......"],MOTH)

static func ironjaw(l,m,p,tint):
	var e=l.east
	var armed=m.warn>0
	var aim=m.aim if armed else m.look
	var charge=clampf(1-m.warn/m.get("tell",0.78),0,1)
	var center=p-Vector2(0,5+round(sin(l.t*5)))
	var mouth=center+aim*5+Vector2(0,3)
	e.icon("trap_hide",center,1.16,tint)
	if armed: e.glow(mouth,32,Color("ff884b"),0.85)
	for side in [-1,1]:
		var opening=(2+4*charge) if armed else 1
		l.draw_set_transform(mouth+Vector2(0,side*opening),0,Vector2(1,-side))
		e.icon("trap_jaw",Vector2.ZERO,1.0,tint)
	l.draw_set_transform(Vector2.ZERO)
	if not armed: return
	# The central line and both fan rails use the true locked direction.
	for k in ([-1,0,1] if m.get("fan",false) else [0]):
		var ray=aim.rotated(k*l.g.combat.FAN)
		var point=m.pos*16+ray*(32+charge*25)
		l.draw_set_transform(point,ray.angle())
		e.icon("evade",Vector2.ZERO,1.2)
	l.draw_set_transform(Vector2.ZERO)

static func guardian(l,m,p,tint):
	var e=l.east
	var phase=clampf(m.pulse/1.35,0,1)
	var up=m.pulse>0
	var time=l.t
	var breath=round(sin(time*6))
	var center=p+Vector2(0,-6+breath)
	var blink=Color.WHITE if not up else Color("ffdda4").lerp(Color.WHITE,phase)
	if up:
		var radius=l.g.wild.radius(m.wild)*16
		var eye=m.wild=="chime"
		evade(l,m.mark*16,2.1*16 if eye else radius,eye,phase)
		e.glow(center,51,Color(l.g.wild.TONE[m.wild]),0.58)
	match m.wild:
		"rill":
			center.y+=round(3*(1-phase)) if up else 0
			for i in [-1,1]:
				var lift=round(sin(time*12)*i*2) if m.walk else 0
				e.icon("rill_paw",p+Vector2(i*6,3-lift-(5 if up else 0)),1.3,tint)
			e.icon("rill_mask",center,1.3,tint*blink)
		"chime":
			center.y+=round(sin(time*5)*2)
			for side in [-1,1]:
				var beat=0.28*sin(time*12)
				var scale=1.16 if up else 0.91+beat
				var angle=0.3+phase*0.5 if up else beat
				l.draw_set_transform(center,side*angle,Vector2(side*scale,1.0))
				e.icon("moth_wing",Vector2(-8,0),1.13,tint)
			l.draw_set_transform(Vector2.ZERO)
			e.icon("moth_chime",center,1.22,tint*blink)
		"foam":
			for side in [-1,1]:
				var angle=0.5*(1-phase) if up else sin(time*5)*0.24
				l.draw_set_transform(center,side*angle,Vector2(side,1))
				e.icon("thunder_fin",Vector2(-9,-1),1.14,tint)
			l.draw_set_transform(Vector2.ZERO)
			e.icon("thunder_mask",center,1.34,tint*blink)
			if up:
				var z=m.mark*16
				for i in 4:
					var d=Vector2.RIGHT.rotated(i*PI/2)
					l.draw_line(z+d*5,z+d*11,Color("fff2a0"),1.5)

# Inner refuge gets inward chevrons. A disk attack has outward chevrons.
# Keep the stationary rim and moving time indicator on low effects too.
static func evade(l,p,r,inward,left):
	var pulse=1.0-clampf(left,0,1)
	for i in 4:
		var d=Vector2.RIGHT.rotated(i*PI/2+PI/4)
		var point=p+d*(r+(6 if inward else -6)+(3 if inward else -3)*pulse)
		var v=-d if inward else d
		l.draw_set_transform(point,v.angle())
		l.east.icon("evade",Vector2.ZERO,0.82,SAFE if inward else Color.WHITE)
	l.draw_set_transform(Vector2.ZERO)
