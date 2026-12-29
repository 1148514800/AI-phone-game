extends RefCounted
# World-space shadow and light. Bake the dapple, beams and small set pieces
# once in the existing atlas. No full-screen shader or particle emitters.
const MINT=Color("8af5d9")
const SUN=Color("ffe498")
const GOLD=Color("fff6bc")
const BEACON=Color("ff8444")
const LOAM=["1e2c43","284455","28625b","47865e","68aa59","9cd875","e4ee95","71ffca","aee8ff","3f7689"]
const DAWN=["271b32","492639","9f3343","df4b39","fc8e47","ffbc64","ffe787","fff5c9","41959b","7df2d2"]
const TEMPLE=["171b34","232746","37416b","445483","6374a4","977154","dfac65","fff5b3","69e7e5","3f93b3"]
const FROST=["284365","426398","759cc5","9ecdf0","bde6ff","d5eeff","f2faff","fffedf","9af2eb","58afcc"]

static func install(a):
	const HEDGE=[
		"......22.......22......",
		"....226421..222442.....",
		"...2655421226555322....",
		".2255554322554554421...",
		"155654455342433455532..",
		"145556454443233545442..",
		"135443454332123343432..",
		"135433344332122433321..",
		"123333333221222332221..",
		".1223322221111122211...",
		"..12212211.....111.....",
		"...11211..............."]
	const MEADOW=["142630","1b343d","276047","468651","77b54f","a3cf61","edf390"]
	const BLOOM=["261f38","663449","9f495e","cc636a","ee8180","ffaf96","fff2d0"]
	a._sprite("hedge",HEDGE,MEADOW)
	a._sprite("rose",HEDGE,BLOOM)
	a._sprite("frost",HEDGE,FROST)
	const WHARF=[
		"......0000.......",
		".....066540......",
		"....06766540.....",
		"...0676655540....",
		"..066655544440...",
		".05555444443330..",
		"0888888888888880.",
		".00000000000000..",
		"..025666666520...",
		"..025066660520...",
		"..015066660510...",
		"...0256666520....",
		"...0199999910....",
		"..088857758880...",
		"..089857758980...",
		"..066855558660...",
		"...0088888800....",
		"....01100110.....",
		"....000..000....."]
	var coats=[["2e6572","66d6cf"],["93384b","ff8470"],["40315a","b58cd8"],["166059","77be6b"]]
	for i in 4:
		var local=DAWN.duplicate()
		local[8]=coats[i][0]
		local[9]=coats[i][1]
		a._sprite("dock"+str(i),WHARF,local)
	# Narrow shafts of reflected sky. Feathered, stepped falloff at each end.
	var beam=Image.create(116,96,false,Image.FORMAT_RGBA8)
	for y in 96:
		var end=sin(PI*pow(y/96.0,0.8))
		var w=17+y/5
		for x in range(-w,w+1):
			var d=absf(float(x)/w)
			var light=pow(1.0-d,1.3)*end
			if x in [-6,-7,-8,5]: light*=0.43
			if x<0 and x<-0.51*w and x>-0.66*w: light*=2.2
			beam.set_pixel(30+roundi(0.5*y)+x,y,Color(Color.WHITE,roundf(light*19)*0.05))
	a._add(a.sprites,"beam",beam)
	# The shade is draped across orthogonal paths; edges have zero alpha, so
	# whole patches can enter and leave the view without popping.
	var dapple=Image.create(112,80,false,Image.FORMAT_RGBA8)
	for y in 80:
		var bend=sin(y*0.24)*4+y*0.3
		for x in 112:
			var r=pow((x-56.0)/56.0,2)+pow((y-40.0)/40.0,2)
			if r>=1: continue
			var ink=0.67+sin((x-bend)*0.32)*0.15+sin(x*0.16-y*0.4)*0.26
			var leaf=posmod(x*y*7+x*13+y*17,37)
			if leaf<4: ink*=0.17
			if leaf>=30: ink*=0.64
			dapple.set_pixel(x,y,Color(Color.WHITE,round(16*ink*(1-r))/16))
	a._add(a.sprites,"dapple",dapple)
	a._sprite("fern",[
		"..........11.........",
		".....11..1551.....1..",
		"....1541.15421..1551.",
		".1...15411521..15521.",
		"151..15411421.15421..",
		"154211144142115421...",
		".154431433311421111..",
		"..1244333321421544541",
		"1111122233233222111..",
		"..145432222223343431.",
		".1522111111111211111.",
		".11.............1...."],LOAM)
	a._sprite("trailbell",[
		".....01....",
		".....01....",
		".....01....",
		".....01....",
		"....060....",
		"...05650...",
		"..0866900..",
		"..0691090..",
		".066989890.",
		".088898990.",
		"06555666660",
		".000060000.",
		"....090....",
		"....080....",
		"...08990...",
		"...08890...",
		"...08.90...",
		"....0..0..."],TEMPLE)
	a._sprite("canal",[
		"......0......",
		".....070.....",
		"....05660....",
		"...0111110...",
		".00056655000.",
		"0122211122210",
		".01246553210.",
		"..026776420..",
		"..036776430..",
		"..037776430..",
		"..024664320..",
		"..011333110..",
		".01155555110.",
		".00011111000.",
		"...0255220...",
		"...0212120...",
		"...020.020..."],DAWN)
	a._sprite("paper",[
		".......7.......",
		"......767......",
		"......656......",
		"......111......",
		"077666444446660",
		".0566665555550.",
		"..02333333220..",
		"...011111110..."],DAWN)
	a._sprite("snowdrift",[
		"..........77......",
		"......66666676....",
		".....6676566666...",
		"....56665765566...",
		"..765656565556666.",
		"665555455555566655",
		"444455544444554444",
		"....33333333333..."],FROST)
	a._sprite("frostbell",[
		".....66.......",
		".66..66..6....",
		".676.65.66....",
		"..57666665....",
		"...6656535.66.",
		"....54333.653.",
		"..22.323.583..",
		".165232.553...",
		".056535.331..6",
		"..055335216655",
		"...1332133331.",
		".1111111111..."],FROST)
	a._sprite("streamer",[
		".0111111111110.", "066666666666650", ".0155222225510.", "..06521112560..",
		"..05221112250..", "..05221212250..", "..05221912250..", "..05219991250..",
		"..05219891250..", "..05198689150..", "..01986768910..", "..05198689150..",
		"..05219891250..", "..05219991250..", "..05221912250..", "..05221212250..",
		"..05221112250..", "..06521112560..", "..02652125620..", "..01265256210..",
		"..00126562100..", "..0.0126210.0..", ".....01210.....", "......060......",
		"......060......", "......00......."],TEMPLE)
	a._sprite("canvas",[
		"0000000000000000000000","0555555555555555555550",
		"0088877778888777788800",".08886666888866668880.",".09997777999977779990.",
		".08887777888877778880.",".08886666888866668880.",".07886767887776767880.",
		".06666766776666766660.",".02226666222266662220.",".03332222333322223330.",
		".0333.33.3333.33.3330.","..00......00......00.."],DAWN)
	a._sprite("reed",[
		"......14........4..","......15...4...14..",".1....15...5...13..",
		".15...15...5...13..",".144..135..5..13...","..124..34..5..13.5.",
		"...12..14.14..3.54.","....12.13.13.13.4..","...3.2213.13.132...",
		"..541.212.12.12..3.","...31111111211113..","......11111111....."],LOAM)
	a._sprite("shorebird",[
		"76..............67","6676..........6766",".56666......66665.","...366677776663...",".....26666662.....",".......2442......."],FROST)

# Use a soft phase of the saved world clock. Colour alone changes with the
# sun; the tide's wind and mist are always those of the actual sea season.
static func paint(l):
	var c=l.camera
	var t=l.t
	var woods=smoothstep(76,85,c.x)*(1.0-smoothstep(96,104,c.y))*(1.0-smoothstep(128,136,c.x))
	var deep=woods*(1.0-smoothstep(46,53,c.y))
	woods-=deep
	var snow=(1.0-smoothstep(27,36,c.y))*(1.0-smoothstep(77,83,c.x))
	var port=smoothstep(134,140,c.x)
	var angle=fposmod(t*(TAU/960.0),TAU)
	var dusk=pow(absf(sin(angle)),7)
	var night=smoothstep(0,1,-cos(angle))
	var season=l.g.sea.Folk.weather(l.g.s) if port>0.01 else 0
	var e=l.east
	var half=l.bounds.size*8
	var f=Rect2(c*16-half,half*2)
	var shadow=Color("20224c").lerp(Color("0d2654"),deep)
	var density=0.02+0.11*woods+0.14*deep+0.03*snow
	if season==2: density+=0.06*port
	density+=night*(0.34-0.24*deep)
	e.pixel(f,Color(shadow,density))
	if dusk>0.05 and deep<1.0: e.pixel(f,Color(Color("ff8b60"),(1.0-deep)*0.14*dusk))
	# Ground shadows remain aligned to scenery at changes of camera center.
	if l.low: return
	var shade=Color("132440").lerp(Color("0a473d"),woods*0.6)
	var alpha=0.18+woods*0.27+deep*0.16+snow*0.06
	for y in range(floori((f.position.y-96)/190.0),ceili((f.end.y+96)/190.0)):
		for x in range(floori((f.position.x-134)/247.0),ceili((f.end.x+134)/247.0)):
			var variant=posmod(x*89+y*23,11)
			var p=Vector2(x*247+variant*11,y*190+variant*7)
			if f.grow(132).has_point(p):
				e.icon("dapple",p,2.25,Color(shade,alpha))
	var beams=woods*0.23+deep*0.21+snow*0.14+0.10
	var color=SUN.lerp(MINT,woods*0.68).lerp(Color("9cc6ff"),maxf(deep,snow))
	color=color.lerp(Color("96c1ff"),night).lerp(Color("ffc16b"),dusk*(1.0-deep))
	var mul=1.0-0.58*night
	var broad=f.grow(202)
	for x in range(floori(broad.position.x/354.0),ceili(broad.end.x/354.0)):
		for y in range(floori(broad.position.y/307.0),ceili(broad.end.y/307.0)):
			var q=Vector2(x*354+sin(x*17+y*3+t*0.21)*14,y*307)
			if abs(q.y-c.y*16)>half.y+180: continue
			var k=0.8+0.14*cos(t*0.4+x*7-y*11)
			e.icon("beam",q,3.6,Color(color,beams*k*mul))
			e.icon("beam",q+Vector2(67,-8),2.85,Color(color,beams*k*0.54*mul))
			if deep<0.9: e.glow(q+Vector2(20,22),220,color,0.11+beams*0.25)
	# Recover warm light on lit lamps once shade and sky colour are in place.
	if night>0.1 or dusk>0.3:
		var light=0.74*night+0.42*dusk
		for at in e.LIGHTS:
			var q=Vector2(at[0],at[1])
			if not l.bounds.has_point(q): continue
			e.glow(q*16-Vector2(0,12),72,SUN,light)
		if l.bounds.position.y<=115 and l.bounds.end.y>=113:
			for x in [89,96,102,106,116,127]:
				var q=Vector2(x,113.45)
				if not l.bounds.has_point(q): continue
				e.glow(q*16-Vector2(0,5),47,BEACON,light)
				e.icon("star",q*16-Vector2(1,5),0.65,Color(GOLD,light))
	if snow>0.05:
		for v in [Vector2(25,14),Vector2(30,21),Vector2(34,17),Vector2(41,18),Vector2(50,13),Vector2(43,22),Vector2(55,19),Vector2(24,23)]:
			if not l.bounds.has_point(v): continue
			e.icon("snowdrift",v*16-Vector2(7,0),1.35)
			e.icon("frostbell",v*16+Vector2(0,-5),1.2)
			e.glow(v*16,35,Color("66c7ff"),0.42+0.13*sin(v.x+t*1.4))
	if port>0.1:
		for i in 3:
			var wind=29 if season==1 else 15
			var q=Vector2(2250+fposmod(t*wind+i*27,886),1830+sin(t*0.6+i)*10+i*10)
			if not l.bounds.has_point(q/16): continue
			var flap=sin(t*7+i)
			l.draw_set_transform(q.round(),0,Vector2(1.0,0.79+0.45*flap))
			e.icon("shorebird",Vector2.ZERO,0.95)
			l.draw_set_transform(Vector2.ZERO)
			e.icon("shadow",q+Vector2(5,41),0.82,Color(Color.WHITE,0.16))
	if deep>0.1:
		for at in e.FIRES:
			var q=Vector2(at[0],at[1])
			if l.bounds.has_point(q): e.glow(q*16-Vector2(0,18),42,BEACON,0.45)
		for at in [Vector2(103,16),Vector2(113,16),Vector2(96,25),Vector2(116,27),Vector2(89,36),Vector2(128,16),Vector2(93,10)]:
			if l.bounds.has_point(at):
				var p=at*16
				e.icon("streamer",p,1.36)
				e.glow(p,44,MINT,0.25+0.09*sin(t*2+at.x))

static func town(e):
	var l=e.land
	if l.bounds.position.y>116 or l.bounds.end.y<113: return
	for x in [89,96,102,106,116,127]:
		var q=Vector2(x,113.45)
		if not l.bounds.has_point(q): continue
		var p=q*16
		e.icon("reed",p+Vector2(-9,-1))
		e.icon("canal",p+Vector2(0,-5))
		e.glow(p+Vector2(0,-7),46,BEACON,0.63+sin(x+e.t*3)*0.14)
		if l.low: continue
		for i in 4:
			var d=Vector2(sin(x+i*2+e.t*3)*3,6+i*3)
			e.pixel(Rect2((p+d-Vector2(3,0)).round(),Vector2(7-i,2)),Color(SUN,0.7-i*0.13))
	if l.low: return
	for i in 5:
		var x=83.0+fposmod(e.t*0.54+i*10.3,50)
		var y=114.3+cos(i*7+e.t*1.5)*0.24
		var q=Vector2(x,y)
		if not l.bounds.has_point(q) or l.map.bridges.has(Vector2i(q.round())): continue
		e.icon("paper",q*16)
		e.glow(q*16,30,BEACON,0.46)

static func grove(e):
	var l=e.land
	for anchor in [Vector2(88,85),Vector2(92,82),Vector2(94,93),Vector2(105,94),Vector2(107,85),Vector2(119,86),Vector2(92,62),Vector2(105,57),Vector2(113,68),Vector2(121,63),Vector2(123,76)]:
		if not l.bounds.has_point(anchor): continue
		var p=anchor*16
		e.icon("fern",p-Vector2(8,0))
		e.icon("fern",p+Vector2(8,2),0.74)
		e.icon("trailbell",p-Vector2(1+sin(l.t*2+anchor.x)*2,17),1.08)
		if not l.low: e.glow(p-Vector2(0,13),32,MINT,0.4+0.2*sin(l.t*2+anchor.x))
