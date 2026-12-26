extends RefCounted
# Terrain is baked into the same tile layer as the valley. Only a sparse set
# of anchored reflection points needs animation. No game RNG or map writes.
const DEEP=0
const SHOAL=1
const SURF=2
const SAND=3
const DUNE=4
const TURF=5
const PIER=6
const BANK=7
const STEP=3
const LILY=BANK+STEP*4
const COLORS=[
	["a1bc60","799b50","c3d977","e1a26f","c88860","ffd392","ef9271"],
	["81b868","579256","afd378","d49967","b67b59","f5c790","fff19d"],
	["70b080","458972","a0ce8b","c89870","a67961","e8be8c","93e9db"],
	["deedf6","b5d4e5","fbfeff","a4ccdf","8db9d6","d3eff8","ffffff"]
]
var sheet=Image.create(256,16*(LILY+1),false,Image.FORMAT_RGBA8)
var origin=Vector2i.ZERO
var rng=RandomNumberGenerator.new()
var index
var waves={}

func ink(x,y,w,h,c):
	sheet.fill_rect(Rect2i(origin+Vector2i(x,y),Vector2i(w,h)),Color(c))

func edge(n,light,mid,dark):
	for side in 4:
		if not n&(1<<side): continue
		for j in 8:
			var depth=2+rng.randi()%3
			for k in depth+1:
				var color=light if k==0 else mid if k==1 else dark
				match side:
					0: ink(k,j*2,1,2,color)
					1: ink(15-k,j*2,1,2,color)
					2: ink(j*2,k,2,1,color)
					3: ink(j*2,15-k,2,1,color)

func water(n,row):
	var tint=Color("185477").lerp(Color("2798a3"),n/16.0)
	if row==SHOAL: tint=Color("2798a3").lerp(Color("39b8b4"),n/16.0)
	if row==SURF: tint=Color("42b9ae")
	ink(0,0,16,16,tint)
	for i in 3:
		var x=rng.randi()%10
		var y=rng.randi()%14
		ink(x,y,5,1,tint.lerp(Color("73c6c5"),0.18))
		ink(x+4,y+1,2,1,tint.lerp(Color("72c8c3"),0.12))
	if row==SURF: edge(n,"fff8d6","b4f4da","62d5c2")

func beach(n,row):
	var green=row==TURF
	var path=row==DUNE
	ink(0,0,16,16,("d9a579" if path else "77ae80" if green else "e5ca93"))
	for i in 4:
		var x=rng.randi()%11
		var y=rng.randi()%15
		ink(x,y,3,1,"598f73" if green else "c48e69" if path else "cfb07c")
		ink(x+2,y+1,2,1,"aeca84" if green else "edbd8a" if path else "ffdfa1")
	if path:
		if n: edge(n,"bd8b64","d59f70","e3ae7e")
		return
	if n%5!=0: return
	if n==10 or n==15:
		ink(6,10,7,2,"61906c" if green else "bc9172")
		ink(7,7,5,4,"db937d")
		ink(7,7,5,2,"ffb681")
		ink(6,8,2,2,"fff2ba")
		ink(9,6,1,3,"ffdf94")
		return
	# Succulent rosettes and tiny conches on the high tide line.
	ink(3,10,11,2,"427966" if green else "bfa473")
	ink(2,6,11,4,"226961")
	ink(4,4,7,6,"388867")
	ink(3,5,3,3,"83bf68")
	ink(9,3,2,5,"649d52")
	ink(10,4,3,3,"a2db78")
	ink(7,6,2,3,"efffa0")
	ink(7,6,3,1,"ff9770")

func pier(n):
	ink(0,0,16,16,"583946")
	for i in 4:
		ink(0,i*4,15,3,"b7784f" if i%2 else "c68e5f")
		ink(0,i*4,15,1,"e0a96e")
		ink(i*2,i*4+1,5,1,"b37652")
		ink(1,i*4+1,1,1,"594048")
	for side in 4:
		if not n&(1<<side): continue
		var x=14*(side%2) if side<2 else 6
		var y=14*(side%2) if side>=2 else 6
		if side<2:
			ink(x,0,2,16,"353345")
			ink(x+side,0,1,16,"805042")
		else:
			ink(0,y,16,2,"353345")
			ink(0,y+side%2,16,1,"805042")
		x=clampi(x-1,0,12)
		y=clampi(y-2,0,10)
		ink(x,y,4,6,"3a3242")
		ink(x,y,4,2,"f7c67d")
		ink(x+1,y+2,2,3,"915f4b")

func valley(n,row,road,stream):
	var zone=(row-BANK)/STEP
	var style=(row-BANK)%STEP
	var palette=COLORS[zone]
	if style==2:
		ink(0,0,16,16,palette[0])
		for i in (0 if n<6 else 1 if n<11 else 3):
			var x=rng.randi()%11
			var y=rng.randi()%12+2
			ink(x,y,4,1,palette[1])
			ink(x+1,y-1,1,2,palette[1])
			ink(x+3,y-2,1,2,palette[2])
			ink(x+2,y-1,1,1,palette[2])
			if n==12 and i==0: ink(x,y-2,2,2,palette[6])
		return
	var src=road if style else stream
	var tile=Vector2i(16,16) if n>=9 else Vector2i(n%3,n/3)*16
	var ramp={0xadbc3a:Color(palette[0]),0xa8a129:Color(palette[1]),
		0xd3865f:Color(palette[3]),0xbd7959:Color(palette[4]),
		0x71ddee:Color("369ead" if zone!=2 else "3794ac"),
		0x79b8ce:Color("36728b"),0x965340:Color("75514a"),0xffffff:Color("ecfff2")}
	for y in 16:
		for x in 16:
			var c=src.get_pixelv(tile+Vector2i(x,y))
			var rgb=c.to_rgba32()>>8
			sheet.set_pixelv(origin+Vector2i(x,y),ramp.get(rgb,c))
	if n>=9:
		var wet=style==0
		for i in (2 if wet else 1):
			var x=rng.randi()%10
			var y=rng.randi()%15
			ink(x,y,5,1,"49b2b7" if wet else palette[4])
			ink(x+3,y+1,3,1,"5fc1bb" if wet else palette[5])

func install(l,tiles):
	rng.seed=53244
	var src=TileSetAtlasSource.new()
	var road=l.TEX.Floor.get_image().get_region(Rect2i(0,112,48,48))
	var stream=l.TEX.Water.get_image().get_region(Rect2i(0,96,48,48))
	for row in LILY+1:
		for n in 16:
			origin=Vector2i(n,row)*16
			match row:
				DEEP,SHOAL,SURF: water(n,row)
				SAND,DUNE,TURF: beach(n,row)
				PIER: pier(n)
				LILY: lily(n)
				_: valley(n,row,road,stream)
	src.texture=ImageTexture.create_from_image(sheet)
	src.texture_region_size=Vector2i(16,16)
	index=tiles.add_source(src)
	for row in LILY+1:
		for n in 16: src.create_tile(Vector2i(n,row))
	sheet=null

func lily(n):
	ink(0,0,16,16,"369ead")
	ink(2,11,12,1,"77d5ce")
	ink(4,7,9,4,"187484")
	ink(3,6,10,4,"55804d")
	ink(4,5,8,4,"8ab14a")
	ink(6,4,5,2,"d2d960")
	ink(4,7,3,1,"369ead")
	if n==2:
		ink(5,4,6,2,"fa8a91")
		ink(7,2,3,3,"fff6ce")
	elif n==3:
		ink(10,11,5,1,"a6ebe1")
		ink(1,3,5,1,"49c3c9")

func west(l,q,snow):
	var zone=3 if snow else 0 if q.y>=105 else 1 if q.y>60 else 2
	var row=BANK+STEP*zone
	var n=posmod(q.x*73+q.y*53+q.x*q.y*7,16)
	if l.map.water.has(q) or l.map.roads.has(q):
		var water_tile=l.map.water.has(q)
		var v=l.edge(q,l.map.water if water_tile else l.map.roads)
		row+=0 if water_tile else 1
		n=9+n%7 if v==Vector2i.ONE else v.x+3*v.y
	else: row+=2
	l.ground.set_cell(q,index,Vector2i(n,row))

func coast(l):
	var m=l.map
	for y in range(preload("res://reach_land.gd").RUIN,150):
		for x in range(132,224):
			var q=Vector2i(x,y)
			var n=posmod(x*79+y*31+x*y*17,997)%16
			var row=DUNE if m.roads.has(q) else TURF if y<=100 else SAND
			var border=x>=200 or y>=132 or y<0
			if m.bridges.has(q):
				row=PIER
				n=_mask(q,m.walls,true)
			elif border or m.water.has(q):
				# Local shallows follow the island ellipses. The deep current
				# fades from indigo to teal without a straight latitude seam.
				var depth=clampf((y-88)*0.55,2.0,15.0)+3.2*sin(y*0.24+x*0.11)+1.9*sin(y*0.42-x*0.17)
				if y>=72 and y<=137:
					for island in preload("res://coast.gd").LAND:
						var dx=absf(x-island[0])
						var dy=absf(y-island[1])
						if dx>island[2]+10 or dy>island[3]+10: continue
						var offset=Vector2(dx/island[2],dy/island[3]).length()-1.0
						depth=maxf(depth,32.0-offset*31)
				n=clampi(roundi(depth)+n%2,0,31)
				row=DEEP if n<16 else SHOAL
				n%=16
				if not border and x<199 and y>0 and y<131:
					var shore=_mask(q,m.water,false)
					if shore:
						n=shore
						row=SURF
			elif row==DUNE: n=_mask(q,m.roads,false)
			l.ground.set_cell(q,index,Vector2i(n,row))
	for q in m.water:
		if q.x>=132 and q.y<preload("res://reach_land.gd").RUIN: continue
		if m.bridges.has(q) or m.spans.has(q) or (q.x*31+q.y*67+q.x*q.y)%5!=0: continue
		if not waves.has(q.y): waves[q.y]=[]
		waves[q.y].append(Vector2(q)*16+Vector2(0,posmod(q.x*5+q.y*3,11)-5))

func _mask(q,dict,match_inside):
	var mask=0
	var side=1
	for d in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
		if dict.has(q+d)==match_inside: mask|=side
		side*=2
	return mask

func glints(l):
	var b=l.bounds.grow(-3)
	for row in range(floori(b.position.y),ceili(b.end.y)):
		if not waves.has(row): continue
		for p in waves[row]:
			if p.x<b.position.x*16 or p.x>b.end.x*16 or l.low and int(p.x/16)%2: continue
			var u=sin(p.y+p.x*0.19+l.t*2.2)
			var v=(p+Vector2(3*u,0)).round()
			l.draw_rect(Rect2(v-Vector2(3,0),Vector2(6,1)),Color(0.77,1,0.93,0.46+0.37*u))
			if not l.low and u>0.53:
				l.draw_rect(Rect2(v+Vector2(-6,2),Vector2(4,1)),Color("8eedde"))
				l.draw_rect(Rect2(v+Vector2(0,-1),Vector2(1,3)),Color("fff7d6"))
