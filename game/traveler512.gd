extends RefCounted
# A hand-drawn expedition hood, split pennant, brass sun pin and walking pack.
# Keep the ink, 24px grid and portrait scale of the nine guild members.
const Cast=preload("res://cast511.gd")
const P={
	"K":Cast.INK,"W":Cast.PAPER,"Y":Color("ffcf58"),"B":Color("b76337"),
	"A":Color("337390"),"a":Color("233858"),"C":Color("81e1dc"),"L":Color("50afa9"),
	"M":Color("f35138"),"m":Color("9f2e3e"),"H":Color("bf6941"),"h":Color("724039"),
	"d":Color("432b38"),"S":Color("ffe4b4"),"s":Color("ffba85"),"r":Color("d77555")}
const FRONT=[
	".......KKKKK....KKK.",
	".....KKWCCCCKK.KCWK.",
	"....KWCCLLLAACKWWK..",
	"...KCCLLLAAAAKCYKK..",
	"..KCLLAAaaAAAaKYBK..",
	"..KLAAaKKKKKaAaKKK..",
	".KCAaKKHHhhhhKKaaK..",
	".KLaKhdhhdhhdhhKaK..",
	".KAaKhrrddrhsrdKaK..",
	".KAaKdsSSrssssdKaK..",
	".KAaKdssssssssdKaK..",
	".KaaKhrssssssrhKaK..",
	"..KaKdrssssssrdKK...",
	"...KKKrrrrrrrrKK....",
	"....KMMmMMMmMmK....."]
const BACK=[
	".KKK...KKKKK........",
	".KWCKKKWCCCCKK......",
	"..KWWKCCLLLLLCK.....",
	"..KKYCLLLAAAAACK....",
	"..KBYKLLAAAAAAACK...",
	"..KKKLLLAAAAAAAaK...",
	".KCLLLLLAAAAAAAaaK..",
	".KLAAAAALLAAAAAaaK..",
	".KAaaaAAALLLAAaaaK..",
	".KaaAaaaaAAAAaaaaK..",
	".KaAAaKKaaaaaaKaaK..",
	".KaaaKaaKKKKKaaKaK..",
	"..KaaKAAaaaAAaaKK...",
	"...KKKaaaaaaaaKK....",
	"....KMMmMMMmMmK....."]
const SIDE=[
	"......KKKKKK....KKK.",
	"....KKWCCCCCKK.KCWK.",
	"...KWCCLLLLLACKWWK..",
	"..KCCLLLAAAAAKCYKK..",
	".KCLLAAaaAAAAaKYBK..",
	".KLAaKKKKKaAAaaKKK..",
	"KCaKKHHhhKKAAAaaaK..",
	"KaaKhhdhhhdKAAaaaK..",
	".KKhrddrhdhKaAaaaK..",
	"..KssSSsshdaKAAaaK..",
	".KsssssssdhaKaaaaK..",
	".KrssssrrdhaKaaaK...",
	"..KrsssssrdKaKaK....",
	"...KrrrrrdKaaaK.....",
	"....KMMmMMMmMmK....."]
const COAT=[
	"..KMMMYMMMMMmK..",
	".KMMMmmmmmmmmmK.",
	".KCWMMWYYWAAaaK.",
	".KLAAAMYYAAAaaK.",
	"..KaahhhhhhhBK..",
	"..KCLAAaAaaAaK..",
	".KLLAAaKKaAAaaK.",
	".KKKKKK..KKKKKK."]
const PACK=[".KKKKKK.","KWWWWWYK","KBhhhBBK","KBYYBBhK","KhhYhhhK","KBhhhhdK","KdddddKK",".KKKKKK."]
const BOOT=["KaaK","KBBK","KhhK","KKKK"]
const ARM=["KCLK","KAAK","KaaK","KssK",".KK."]
const UP=[".KK.","KssK","KYYK","KAAK","KaaK"]
const CUT=3
const CAST=4
const DOWN=5
const CROUCH=6
const LUNGE=7
const RELEASE=8
const DASH=9
const LAND=10
const HURT=11
const ROWS=12

static func _face(col,hurt):
	var f=Image.create(20,15,false,Image.FORMAT_RGBA8)
	Cast.stamp(f,0,0,[FRONT,BACK,SIDE][col],P)
	if col==1: return f
	for x in ([5] if col==2 else [7,12]):
		if hurt: Cast.stamp(f,x-1,10,["KK","rr"],P)
		else:
			f.fill_rect(Rect2i(x,9,1,2),P.K)
			f.set_pixel(x+(-1 if x<9 else 1),11,P.r)
	Cast.stamp(f,4 if col==2 else 9,12,["dd" if hurt else "rr"],P)
	return f

# Arms counter the stride. On a dash the front foot tucks, then plants on
# landing. The torso winds away from the cut before following the blade.
static func _pose(col,row):
	var img=Image.create(24,24,false,Image.FORMAT_RGBA8)
	var stride=1 if row==1 else -1 if row==2 else 0
	var lean=[0,0,0,-1,0,0,1,-2,-1,-2,-1,1][row] if col==2 else 0
	var sink=[0,0,0,1,0,0,1,0,0,3,2,1][row]
	var push=[0,0,0,2,2,0,0,2,3,2,1,-1][row]
	for i in [-1,1]:
		var x=10+i*(3+int(row in [CUT,LUNGE,LAND]))
		var y=19
		if col==2:
			x+=i*stride*2
			y-=int(stride*i<0)
		else:
			x+=stride
			y-=int(stride*i>0)*2
		if row==DASH:
			y-=2 if i==-1 else 4
			x+=i*2
		Cast.stamp(img,x,y,BOOT,P)
	Cast.stamp(img,4+lean,12+mini(2,sink),COAT,P)
	if col==1:
		Cast.stamp(img,8,14+mini(2,sink),PACK,P)
	elif col==2:
		Cast.stamp(img,14+lean,12+sink,PACK,P)
	for i in [-1,1]:
		var arm=10+lean+i*(6+push)+stride*i
		var h=15-i*stride+sink
		var palm=ARM
		if row in [CAST,RELEASE]:
			palm=UP
			h=8 if row==CAST else 11
		elif row in [CROUCH,CUT,LUNGE,HURT]:
			h=13-i*2 if row!=LUNGE else 13+i
		elif row==DASH:
			h=16 if i==-1 else 12
		if col==2 and i==1 and push>0: h=15
		Cast.stamp(img,clampi(arm,0,20),h,palm,P)
	img.blend_rect(_face(col,row==HURT),Rect2i(0,0,20,15),Vector2i(2+lean,sink))
	if row==DOWN:
		img.rotate_90(CLOCKWISE)
		var floor_pose=Image.create(24,24,false,Image.FORMAT_RGBA8)
		floor_pose.blit_rect(img,Rect2i(0,0,24,20),Vector2i(0,4))
		return floor_pose
	return img

static func sheet():
	var img=Image.create(96,ROWS*24,false,Image.FORMAT_RGBA8)
	for col in 3:
		for row in ROWS:
			var pose=_pose(col,row)
			img.blit_rect(pose,Rect2i(0,0,24,24),Vector2i(col*24,row*24))
			if col==2:
				pose.flip_x()
				img.blit_rect(pose,Rect2i(0,0,24,24),Vector2i(72,row*24))
	return img

static func portrait():
	var bust=_pose(0,0).get_region(Rect2i(2,0,20,20))
	bust.resize(40,40,Image.INTERPOLATE_NEAREST)
	for y in 40:
		for x in 40:
			if bust.get_pixel(x,y).a==0:
				bust.set_pixel(x,y,P.a.lerp(P.L,0.12+(x+y)*0.006))
	for x in [13,24]:
		Cast.stamp(bust,x,18,["KKK","KWK","KaK","dLd"],P)
		bust.fill_rect(Rect2i(x-1,22,4,1),P.s.lerp(P.r,0.45))
	Cast.stamp(bust,17,23,["sssrss","dssssd",".dddd."],P)
	Cast.stamp(bust,29,6,[".WW.","WYYW","WYYB",".BB."],P)
	return ImageTexture.create_from_image(bust)

static func install(a):
	a._add(a.actors,"hero",sheet())
	var metal=["211f34","453552","624584","a472cc","c7a5f6","fdf4ef","83fffb","ffa746","d27633"]
	var amber=["211f34","502635","864333","cb683c","ffad44","fff5ba","87eeed","ffdc6b","f45630"]
	a._sprite("arc_sword",[".....00","....050","...0540","..05430",".05430.",".05420.",".05420.",".05420.",".05430.",".05640.","0703400","0777770",".00600.","..010..","..070..","..010..","..000.."],metal)
	a._sprite("knuckle",[".0.0.0.", "0707070","0747440","0434030","0035030","..0400.","..030..","..000.."],amber)
	a._sprite("guard",[".0000000.","054447440","043717330","003727300",".0345430.",".0023200.","..00000.."],a.SLATE)
	a._sprite("shell",["....0....","..00500..",".0577740.","055744430","074454430","003744200",".0033200.","..00000.."],amber)
	a._sprite("lens",["..0..",".060.","05630","06420",".030.","..0.."],metal)
	a._sprite("trail",["..0..",".070.","05440","04330","07770","..0.."],amber)


static func pose(a,roll,walk):
	if a.hp<=0: return DOWN
	if roll>0: return DASH if roll>0.075 else LAND
	if a.hurt>0.62: return HURT
	if a.cast>0: return CAST if a.cast>0.16 else RELEASE
	if a.swing>0:
		if a.swing>0.19: return CROUCH
		return LUNGE if a.swing>0.09 else CUT
	return walk

static func weapon(slots):
	return "arc_sword" if slots.weapon=="arc" else "blade"

static func gear(l,body,a,row,c):
	if row==DOWN: return
	var wear=l.g.s.study.slots
	var side=1 if a.look.x>=0 else -1
	var base=body+Vector2(0,2 if row in [DASH,LAND] else 0)
	if row<3:
		# The blade belongs in the hand even as the far sleeve swings back.
		var wrist=base+Vector2(10*side,-2+int(row==2)-int(row==1))
		l.draw_set_transform(wrist,-0.31*side,Vector2(side,1))
		l.east.icon(weapon(wear),Vector2(0,-3),1.0,c)
		l.draw_set_transform(Vector2.ZERO)
	if wear.armor!="":
		var tone=c
		if wear.armor=="shell" and a.get("shell_ready",0)>l.t: tone*=Color("988e98")
		l.east.icon(wear.armor,base+Vector2(-5*side,0),1.0,tone)
	if wear.weapon=="blade":
		var fist=Vector2(7*side,1)
		if row in [CAST,RELEASE]: fist=Vector2(9*side,-5)
		l.east.icon("knuckle",base+fist,1.0,c)
	if wear.charm!="":
		var pin=base+Vector2(3*side,1)
		if wear.charm=="lens" and a.cast>0: l.east.glow(pin,24,Color("7bfaff"),0.96)
		l.east.icon(wear.charm,pin,1.0,c)
