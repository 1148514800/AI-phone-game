extends RefCounted
# One small atlas shared by all three eastern landscapes. Bake once, then let
# TileMapLayer cull the off-screen terrain exactly as in the western valley.
const Land=preload("res://reach_land.gd")
const SIZE=16
const TOWN=0
const WOOD=1
const STREAM=2
const PAVING=3
const PATH=4
const STONE=5
const WALL=6
const UNDER=7
const CUT=8
const WALK=9
const STAIR=10
var image=Image.create(256,176,false,Image.FORMAT_RGBA8)
var base=Vector2i.ZERO
var rng=RandomNumberGenerator.new()

func rect(x,y,w,h,c):
	image.fill_rect(Rect2i(base+Vector2i(x,y),Vector2i(w,h)),Color(c))

func _grass(wood):
	var greens=["356b56","396f57","3a7259","3b7459"] if wood else ["98b356","9ab857","92b650","9eb856"]
	var color=greens[rng.randi()%4]
	rect(0,0,16,16,color)
	for i in 4:
		var x=rng.randi()%12
		var y=rng.randi()%15
		rect(x,y,3,1,"326856" if wood else "87a248")
		rect(x+2,y+1,2,1,"518965" if wood else "b5cc63")

func _paving(mask,wood):
	rect(0,0,16,16,"94765a" if wood else "b58465")
	if wood:
		for i in 8:
			var x=rng.randi()%11
			var y=rng.randi()%15
			rect(x,y,4,1,"ac8863")
			rect(x+3,y+1,2,1,"806754")
	else:
		for j in 2:
			var x=0
			for width in ([9,7] if j==0 else [5,11]):
				rect(x,j*8,width-1,7,"d9ab7e" if rng.randf()<0.5 else "d6a378")
				rect(x+1,j*8,width-3,1,"e4b887")
				rect(x+2,j*8+6,width-3,1,"cd976e")
				x+=width
	if mask: _border(mask,"427c58" if wood else "94ad47","6d8251" if wood else "b5ac58")

func _border(mask,outer,inner):
	for i in 4:
		if not (mask & (1<<i)): continue
		for t in 8:
			var w=rng.randi()%3+1
			var a=t*2
			match i:
				0:
					rect(0,a,w,2,outer)
					rect(w,a,1,2,inner)
				1:
					rect(16-w,a,w,2,outer)
					rect(15-w,a,1,2,inner)
				2:
					rect(a,0,2,w,outer)
					rect(a,w,2,1,inner)
				3:
					rect(a,16-w,2,w,outer)
					rect(a,15-w,2,1,inner)

func _stream(mask):
	rect(0,0,16,16,"24869a")
	rect(1,6,6,1,"3399ab")
	rect(5,7,4,1,"3399ab")
	rect(10,12,5,1,"2d92a3")
	_border(mask,"735348","73ded9")
	if mask&4:
		rect(0,0,16,2,"4d4143")
		rect(1,0,8,1,"a78461")

func _brick(n,row):
	var flag=["31445e","334663","35415e","384862","354561"]
	if row in [STONE,CUT]:
		rect(0,0,16,16,"2c3b54")
		rect(0,0,15,15,flag[n%5] if row==STONE else "49647b")
		rect(1,0,13,1,"50627c" if row==STONE else "627995")
		rect(1,14,13,1,"34435a" if row==STONE else "43526d")
		if n%3==0:
			rect(10,1,1,3,"2f4058")
			rect(8,3,2,1,"2f4058")
			rect(7,4,1,2,"2f4058")
			rect(9,4,2,1,"50627c")
		else:
			rect(4,10,4,1,"465674")
			rect(8,9,2,1,"465674")
		if row==STONE and n%4==0:
			for j in 5:
				rect(j*2,14-j%2,2,2,"244451")
				rect(j*2,13-j%2,1,1,"33716a")
		if row==CUT and n%5==0:
			for a in 3:
				for b in [-1,1]:
					rect(7+b*a,5+a,1,1,"91bbb6")
					rect(7+b*a,9-a,1,1,"91bbb6")
	elif row==UNDER:
		rect(0,0,16,16,"10172b")
		for j in 3:
			var x=rng.randi()%11
			var y=rng.randi()%14
			rect(x,y,5,1,"171f37")
			rect(x+2,y+1,2,1,"202946")
		if n==1:
			rect(8,8,1,3,"3c7d91")
			rect(7,9,3,1,"418b96")
	else:
		rect(0,0,16,16,"172339")
		for j in 2:
			var x=0
			for w in ([12,4] if j==1 else [5,11]):
				rect(x,8*j,w-1,7,"35425e" if n%3==0 else "2b3753")
				rect(x+1,8*j,w-3,1,"4d5976")
				rect(x,8*j+5,w-1,2,"262e47")
				x+=w
		if n<8:
			rect(0,0,16,5,"495875")
			rect(1,0,14,1,"70819b")
			rect(0,4,16,1,"192438")
			rect(2,5,2,2,"1a273f")
			if n in [1,4,5]:
				rect(9,0,5,2,"3b7666")
				rect(11,2,2,5+n,"205359")
				rect(9,4,2,2,"32827a")
				rect(13,7,2,2,"479884")
		elif n==10:
			rect(3,3,10,10,"1c2e49")
			rect(7,4,2,8,"43839a")
			rect(4,7,8,2,"377489")
			rect(6,6,4,4,"4eb6c2")

func _steps(n,stone):
	rect(0,0,16,16,"182139" if stone else "49323b")
	for j in 3:
		rect(0,j*5,16,4,"51627a" if stone else "ba774e")
		rect(0,j*5,16,1,"8395aa" if stone else "efb971")
		rect(n%9+2,j*5+2,4,1,"3c4b64" if stone else "996144")
	for side in [0,1]:
		if not n&(1<<side): continue
		var x=12*side
		rect(x,0,4,16,"293750" if stone else "5e3e3c")
		rect(x+1,0,2,16,"687f9a" if stone else "bc8562")

func _make_texture():
	rng.seed=7894
	for row in 11:
		for n in 16:
			base=Vector2i(n,row)*SIZE
			match row:
				TOWN,WOOD: _grass(row==WOOD)
				STREAM: _stream(n)
				PAVING,PATH: _paving(n,row==PATH)
				STONE,WALL,UNDER,CUT: _brick(n,row)
				WALK,STAIR: _steps(n,row==STAIR)
	return ImageTexture.create_from_image(image)

func _edge(q,dict):
	var n=0
	if not dict.has(q+Vector2i.LEFT): n|=1
	if not dict.has(q+Vector2i.RIGHT): n|=2
	if not dict.has(q+Vector2i.UP): n|=4
	if not dict.has(q+Vector2i.DOWN): n|=8
	return n

func install(land,tiles):
	var src=TileSetAtlasSource.new()
	src.texture=_make_texture()
	src.texture_region_size=Vector2i(SIZE,SIZE)
	var index=tiles.add_source(src)
	for row in 11:
		for n in 16: src.create_tile(Vector2i(n,row))
	var m=land.map
	for y in range(-11,145):
		for x in range(Land.EAST,168 if y<Land.RUIN else 132):
			var q=Vector2i(x,y)
			var n=rng.randi()%16
			var row=TOWN if y>=Land.FOREST else WOOD
			if x>=132:
				# Continue the eastern vault wall into the inaccessible margins.
				row=WALL if x==132 else UNDER
			elif m.bridges.has(q):
				row=WALK
				n=_edge(q,m.bridges)&3
			elif m.water.has(q):
				row=STREAM
				n=_edge(q,m.water)
			elif y>=43 and y<=50 and abs(x-108)<=2:
				row=STAIR
				n=1 if x==106 else 2 if x==110 else 0
			elif y<Land.RUIN:
				if m.walls.has(q):
					var below=m.walls.has(q+Vector2i.DOWN)
					var high=below and not m.walls.has(q+Vector2i(0,2))
					var edge=_edge(q,m.walls)
					if edge or high:
						row=WALL
						if high or edge&4: n%=8
						else: n=8+n%8
					else: row=UNDER
				else: row=CUT if m.roads.has(q) else STONE
			elif m.roads.has(q):
				row=PAVING if y>=Land.FOREST else PATH
				n=_edge(q,m.roads)
			elif not m.grove.has(q) and rng.randf()<0.22:
				var flowers=[0,1,2,4,5] if y>=Land.FOREST else [0,1,1,4,5,6]
				land.details.set_cell(q,2,Vector2i(flowers[rng.randi()%flowers.size()],11))
			land.ground.set_cell(q,index,Vector2i(n,row))
