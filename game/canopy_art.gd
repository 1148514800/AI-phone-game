extends RefCounted
# Add a shaded base, dappled canopies, roof trim and lit windows to the
# original tile art. Pack only the used motifs, once, in a shared texture.
const CELL=Vector2i(80,96)
const NATURE=[
	[0,2],[4,2],[8,2],[12,2],[16,2],
	[0,5],[4,5],[12,5],[16,5],[0,18],[3,18]
]
const HOUSES=[[25,7,4,5],[25,14,4,5],[0,0,4,3]]
const LEAF={
	0xadbc3a:Color("8ab946"),0x74a334:Color("559546"),
	0x4a7f4b:Color("31745c"),0x345a52:Color("245259"),
	0x141b1b:Color("1c343f"),0x4e484a:Color("54404a"),
	0xe46d3a:Color("ba6142"),0x965746:Color("80423b"),
	0xffcba9:Color("ffbcaa"),0xef9597:Color("f18387"),
	0xcf736d:Color("b1586d"),0xffffff:Color("e8f8ff"),
	0xf2eaf1:Color("b6d9ee"),0xabc2bc:Color("7fa6cd")
}
const LEAF_LIT={
	0xadbc3a:Color("c6dc67"),0x74a334:Color("97c54e"),
	0xffcba9:Color("fff1cc"),0xffffff:Color("ffffff")
}
const ROOF={
	0x141b1b:Color("281f30"),0x61372e:Color("5b3440"),
	0xa3754e:Color("ad704f"),0x965340:Color("864344"),
	0xffad5d:Color("ffb461"),0xf38c4c:Color("de7448"),
	0xeecf9b:Color("ffde90")
}
const TINT=[Color("c2e1d7"),Color("ebf8ed"),Color("efffe7"),Color("d3eddb"),Color("fff9dc")]
const GROVE=[Color("68bfc8"),Color("92ddcb"),Color("91beb8"),Color("87dbb0"),Color("aad8d0")]
var image=Image.create(CELL.x*5,CELL.y*3,false,Image.FORMAT_RGBA8)
var texture
var regions={}

func bake(l):
	var leaves=l.TEX.Nature.get_image()
	var roof=l.TEX.House.get_image()
	var i=0
	for motif in NATURE+HOUSES:
		var home=motif.size()==4
		var size=Vector2i(motif[2],motif[3]) if home else Vector2i(3,3) if motif[1]==18 else Vector2i(4,3)
		var source=Rect2i(Vector2i(motif[0],motif[1])*16,size*16)
		var img=(roof if home else leaves).get_region(source)
		var dst=Vector2i(i%5,i/5)*CELL
		var base=dst+Vector2i((CELL.x-source.size.x)/2,CELL.y-source.size.y-8)
		_shadow(dst+Vector2i(41,84),source.size.x/2+5,home)
		if home: _house(img,motif[1])
		else: _tree(img)
		image.blend_rect(img,Rect2i(Vector2i.ZERO,source.size),base)
		regions[Vector2(source.position)]=Rect2(Vector2(base-Vector2i(4,0)),Vector2(source.size+Vector2i(12,8)))
		i+=1
	l.east.atlas.bake(l,self,leaves,roof)

func _shadow(p,r,home):
	for y in range(-9,10):
		var half=roundi(r*(1.0-0.45*pow(absf(y/9.0),4) if home else sqrt(1.0-y*y/100.0)))
		var color=Color("19384a55") if absi(y)<7 else Color("21415332")
		image.fill_rect(Rect2i(p+Vector2i(-half,y),Vector2i(half*2,1)),color)

func _tree(img):
	for y in img.get_height():
		for x in img.get_width():
			var c=img.get_pixel(x,y)
			if c.a<0.1: continue
			var rgb=c.to_rgba32()>>8
			var tint=LEAF.get(rgb,c)
			if LEAF_LIT.has(rgb):
				# The three rounded crowns have different sunlit shoulders.
				var left=x-32 if y<19 else x-16 if x<32 else x-48
				var depth=y-9 if y<19 else y-28
				var n=posmod((x/3)*79+(y/2)*117+(x/3)*(y/2)*19,31)
				var sun=clampf(0.19-0.018*left-0.028*depth,0.0,0.56)
				if n<4: sun+=0.32
				if n==0 and (x+y)%3: sun=1.0
				tint=tint.lerp(LEAF_LIT[rgb],sun)
				if n>26 or left+depth>15: tint=tint.lerp(Color("413254"),0.12)
			img.set_pixel(x,y,tint)

func _house(img,kind):
	for y in img.get_height():
		for x in img.get_width():
			var c=img.get_pixel(x,y)
			if c.a<0.1: continue
			var rgb=c.to_rgba32()>>8
			var tint=ROOF.get(rgb,c)
			if kind==14 and y<45+absi(x-31)*0.5 and rgb in [0xa3754e,0x965340,0x61372e]:
				tint={0xa3754e:Color("508584"),0x965340:Color("33646a"),0x61372e:Color("293c51")}[rgb]
			if x>35 and rgb!=0xeecf9b: tint=tint.lerp(Color("422640"),0.14)
			# Individual courses of fired tiles catch the morning light.
			if kind==7 and rgb in [0xffad5d,0xf38c4c,0xe66a3a] and y<45+absi(x-31)/2:
				var k=(x+(y/6)%2*5)%10
				if y%6==0 and k<9: tint=tint.lerp(Color("9f4339"),0.32)
				elif y%6==1 and k<6: tint=tint.lerp(Color("fffdb0"),0.45)
			if kind==14 and y<44 and (x<26 or x>37) and rgb==0xa3754e:
				if (y+absi(x-31))%9==3: tint=tint.lerp(Color("b7edc4"),0.55)
			if rgb in [0xffad5d,0xf38c4c,0xe66a3a] and y%5==2 and (x/3+y)%4:
				tint=tint.lerp(Color("fff699"),0.23)
			img.set_pixel(x,y,tint)
	for x in [7,53]:
		var y=img.get_height()-15
		if kind==7:
			img.fill_rect(Rect2i(x,y+6,5,6),Color("583043"))
			img.fill_rect(Rect2i(x+1,y+7,3,4),Color("ffc967"))
			img.fill_rect(Rect2i(x+1,y+9,3,1),Color("fff7af"))
		elif kind==0:
			img.fill_rect(Rect2i(x,y+1,4,10),Color("fdb555"))
			img.fill_rect(Rect2i(x+1,y+2,2,8),Color("fff8c4"))
		else:
			img.fill_rect(Rect2i(x,y,3,11),Color("562837"))
			img.fill_rect(Rect2i(x,y+1,2,8),Color("c94936"))
			img.fill_rect(Rect2i(x,y+1,2,1),Color("ffdb7e"))

func prop(l,raw):
	var at=raw[0]
	var kind=raw[1]
	var source=raw[2]
	var dst=Rect2(at*16-Vector2(source.size.x/2,source.size.y-9),source.size)
	var home=kind=="House" and source.size.x==64 and source.size.y>=48
	var plant=kind=="Nature"
	var color=Color.WHITE
	var tex=l.TEX[kind]
	if (plant or home) and regions.has(source.position):
		tex=texture
		source=regions[source.position]
		dst=Rect2(dst.position-Vector2(4,0),source.size)
	elif l.east.atlas.patches.has(kind) and l.east.atlas.patches[kind].has(source):
		tex=texture
		source=l.east.atlas.patches[kind][source]
	if plant:
		var n=posmod(int(at.x*109+at.y*59+at.x*at.y*7),5)
		color=(GROVE if at.x>=80 and at.y<100 else TINT)[n]
		if at.y<30: color=Color("eaf4ff")
		elif raw[2].position==Vector2(192,32): color=Color(1,0.87+0.03*n,0.91+0.02*n)
	# Clip the visual overhang of dense rows at build time. Keep roots and
	# collision in the original cell, regardless of camera and draw rate.
	if plant and dst.size.y>=48:
		var q=Vector2i(at)
		var centered=l.map.roads.has(q) and l.map.open(at)
		var side=l.map.roads.has(q+Vector2i.LEFT) or l.map.roads.has(q+Vector2i.RIGHT)
		for depth in [1,2]:
			var north=q+Vector2i.UP*depth
			if centered or side or l.map.roads.has(north) or l.map.roads.has(north+Vector2i.RIGHT) or l.map.roads.has(north+Vector2i.LEFT):
				# Grow shorter, narrower trees below a path. Scale around
				# the roots, not the shadow, preserving the crown's shape.
				if depth==1 and raw[2].position!=Vector2(48,288):
					var hedge="frost" if q.y<30 else "rose" if raw[2].position in [Vector2(192,32),Vector2(0,288)] else "hedge"
					tex=texture
					source=l.east.tiles[hedge]
					dst=Rect2(at*16-Vector2(11,11 if centered else 9),source.size)
				else:
					var ratio=0.39 if depth==1 else 0.75
					dst.position=(at*16+(dst.position-at*16)*ratio).round()
					dst.size=(dst.size*ratio).round()
				break
	return [at,tex,source,dst,color,plant,home]
