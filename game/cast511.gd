extends RefCounted
# Original 5.11 cast plates. Letters name materials; the same hair, accessories
# and seams are used on the map and on the 40-pixel guild miniatures.
const SWATCH="hdHrsSAaCM"
# hair, shadow, glint, warm skin shadow, skin, light, dye, dye shadow, trim, metal
const CLOTH={
	"shi":"775048 452f38 af7160 984e38 d68254 ffbc78 769539 365136 c4eb84 f1a450",
	"mi":"5b4051 352436 946479 884337 bd6746 fea66e dc664f 933e49 ffcb89 ffd657",
	"wu":"343348 211d36 696389 a74d37 e2754d ffa462 427baa 2d436d 91e8ff d35846",
	"xia":"394447 2a2436 68837c d37457 ffad82 ffdeb1 ff8b2d ae492e ffdf78 e9612f",
	"tao":"efa84e 9e4832 ffe18a cb6843 ff9c60 ffd596 ba4950 67354a ffc763 74ded0",
	"xiu":"256176 1d334e 479aa1 b06454 f5a579 ffd49e 299eaa 1e546d a3ffdb ff9c64",
	"lian":"583749 321e37 985752 9a4f3e d57453 ffbd78 b54b3c 643147 ffa868 f6d377",
	"yan":"a89ac3 504068 fef3dc be725a f8ab7f ffddb1 68518d 392d5f d6b7ff ffa943",
	"wan":"6b4b4b 3c293b be8370 cc6857 ffad7e ffd797 368d70 195162 a8eb9c ffd057"
}
const INK=Color("211f34")
const PAPER=Color("fff5cd")
const HEADS={
	# Herb collector. Wool cap, sprig, chin strap.
	"shi":[
		".............KK.....",
		"......KKKKKK.KCK.KK.",
		"....KKCAAAAAKKAKKCK.",
		"...KCAAAAAaaaKACAK..",
		"..KCAAACAAaaaaKaK...",
		"..KaaAAAAAAaaaaaK...",
		".KCCACCCCCAAAAAaK...",
		".KAAaAAaAAaAAaaaK...",
		"..KddrrrrrrrrddK....",
		"..KdhssSssssshdK....",
		"..KdhsssssssshdrK...",
		"..KrhsssssssshrK....",
		"...KdrssssssrdK.....",
		"....KdrrrrrrdK......",
		".....KKKKKKKK......."],
	# Seed keeper. Flower rosette above a long fringe.
	"mi":[
		"............KKK.....",
		"......KKKKKKAACK....",
		"....KKHHhhKCAAAAK...",
		"...KHHhhhKAAWMAACK..",
		"..KHHhhhhKCAMMAAK...",
		"..KhhhdhhhdKAAAKK...",
		".KdhhddhhhdhKKKhdK..",
		".KdhddrdhhdhhddhdK..",
		".KdhdrsrdhdssdhdhK..",
		".KdhdsSssdsssdhdhK..",
		".KdhhssssssssdhddK..",
		".KdhrssssssssrhdK...",
		".KdddrssssssrdddK...",
		"..KhhdrrrrrrdhhdK...",
		"..KddhKKKKKKdddK...."],
	# Hunter. Split topknot and swallow-tail ribbon.
	"wu":[
		"............KKKK....",
		"...........KHHhhdK..",
		".........KKdhhddhK..",
		".....KKKKMMKKdK.KK..",
		"...KKHHHhhhhddKK....",
		"..KHHhhhhdhhdhhK....",
		"..KdhhdhdddhhdddK...",
		"..KdhddrdhddrhhdK...",
		"..KddrssrdrrsrdhK...",
		"..KdrsSssdssssddK...",
		"..KdrssssssssrdK....",
		"..KCrssssssssrCK....",
		"..KKdrssssssrdKK....",
		"....KrrrrrrrrK......",
		".....KKKKKKKK......."],
	# Surveyor. Knotted tail, brass measuring pin.
	"xia":[
		"............KKKK....",
		"...........KHHhhdK..",
		".........KKMMdhhhdK.",
		".....KKKKHHhhKMdhK..",
		"...KKHHHHhhhhhdKdK..",
		"..KHHhhhhhddhhhdKK..",
		"..KhdhhdddhhhdddK...",
		"..KdhhdsrdhdhhddK...",
		"..KdhdsSsrdshhddK...",
		"..KdhsssssssshddK...",
		"..KdhsssssssshdK....",
		"..KdhsssssssshrK....",
		"...KdrssssssrdMK....",
		"...KdKrrrrrrKddK....",
		"....KKKKKKKKKKK....."],
	# Innkeeper. Butter-gold bun and folded cloth.
	"tao":[
		".......KKKKKK.......",
		"......KHHHhhhK......",
		"......KHhhhhhK......",
		".....KKhhhhddKK.....",
		"...KKHHHHhhhhhKK....",
		"..KHHHhhhhhhhhhdK...",
		"..KHHhhhhhhhhdddK...",
		"..KMMWWWWWWMMMMMK...",
		"..KhhrrrrrrrrhhK....",
		"..KhdssSSssssdhK....",
		"..KhdsSssssssdhK....",
		"..KhrssssssssrhK....",
		"..KKdrssssssrdKK....",
		"....KrrrrrrrrK......",
		".....KKKKKKKK......."],
	# Pilot. Pearl shell clasp, swept fringe, salt-blue braid.
	"xiu":[
		"....................",
		"......KKKKKK........",
		"....KKHHhHhhKK......",
		"...KHHHhhhhhhdKK....",
		"..KHHhhhhhhhhhdK....",
		"..KhhddhhdddhhhdK...",
		".KdhhdhhhhdKWWKdK...",
		".KdhddhrdhhKWMMKK...",
		".KdhdrssrdhhKMKdK...",
		".KdhdsSSsssdshhdK...",
		".KdhhsssssssshdhK...",
		".KdhhssssssssrhdK...",
		"..KddrssssssrddhK...",
		"...KdKrrrrrrKhhdK...",
		"....KKKKKKKKKMdK...."],
	# Salt merchant. Conical hat and red cord.
	"lian":[
		"........KK..........",
		".......KMMKK........",
		"......KWWMMMKK......",
		".....KWMMMCMMMKK....",
		"....KMMMCMMCCCaK....",
		"..KKMMCMCMCCaaaKK...",
		".KMMCCCCCCaaaaaaaK..",
		"KAAAAAAAAAAAAAAAAAK.",
		".KKKKKKKKKKKKKKKKK..",
		"..KddssssssssddK....",
		"..KdhsssssssshddK...",
		"..KhrssssssssrhdK...",
		".KdhdrssssssrdhdK...",
		"..KddKrrddrrKddhK...",
		"...KKKKKKKKKKKKK...."],
	# Beacon keeper. Upswept hair and amber-lensed headpiece.
	"yan":[
		"........K..KK.......",
		"......KKHKKhK.......",
		"....KKHHhHHhKKKK....",
		"....KhHhhhhhhhdK....",
		"..KKHhhhhhhhhhdK....",
		"...KhKKKKhhKKKKdK...",
		"..KaKWMMAKKWMMAKdK..",
		"..KaKMMMAKKMMMAKdK..",
		"..KhdKKKKrrKKKKdK...",
		"..KhhsSSssssshhdK...",
		"...KhsssssssshMK....",
		"...KhssssssssrMK....",
		"...KdrssssssrdK.....",
		"....KrrrrrrrrK......",
		".....KKKKKKKK......."],
	# Sailmaker. Asymmetric kerchief, shuttle pin and loose coils.
	"wan":[
		"...KKK..............",
		"..KCCAK.KKKKK.......",
		"...KCAKKCCCAAKK.....",
		"....KACCCAAAAaaK....",
		"...KCCAACAAAaaaK....",
		"..KCCAAAAAaaaaaaK...",
		"..KAAaaaaaaaMMMKK...",
		".KdhhhhdhhhdhhdhK...",
		".KdhhdrrdhhrddhhK...",
		".KdhhsSSsdssshdhK...",
		".KdhhsssssssshdhK...",
		".KddrssssssssrddK...",
		"KdhhKrssssssrKhhK...",
		".KddKKrrrrrrKKddhK..",
		"..KMKKKKKKKKKKMMK..."]
}

const COATS={
	"shi":["..KCCAAAAAACCK..",".KCAAWAAAAMAAAK.","KCAAhhhAAMAaaaAK","KKaaahhhMAaaaaKK","..KdddddMddddK..","..KCAAAahhaaAK..","...KKKKKKKKKK..."],
	"mi":["...KCCCCCCCCK...","..KWCAAMMAACWK..",".KWCAAMWWMAACWK.","KCAAAAMCCMaaaaaK","KAaAMAAAAAAMaaAK",".KCaCCCCCCCCaCK.","..KKKKKKKKKKKK.."],
	"wu":["..KAMMMMMMMAAK..","..KACAWhhACaaK..","..KAAAhWWaaAaK..","..KCAAaaaaaCaK..","...KddMMdddK....","...KAaaaAAaK....","...KKKKKKKKK...."],
	"xia":["...KCCCCCCCMK...","..KAAAAWAMAAAK..","..KCAAAWAAAAMK..","..KCAAAAAAaaMK..","..KddddddCChdK..","..KCAAAMMAHhdK..","..KKKKKKKKKKKK.."],
	"tao":["...KCCCCCCCCK...","..KCCAWWWWAACK..","..KCAWWMMWWAaK..","..KhhdWWWWdhhK..","..KAAWWWWWWAaK..",".KCAAWWWWWWAaaK.",".KKKKKKKKKKKKKK."],
	"xiu":["..KACCCCCCCAAK..","..KCAAAWWAAaaK..",".KCAAAMAAAAMaaK.","KCAAAMAAAaMaaaaK","KCaahhhhhMMaaaCK",".KKCAAaaaaaaCKK.","...KKKKKKKKKK..."],
	"lian":["..KCAAAAAMMMMK..","..KACAAAMMCAaK..","..KACAAMMCaAaK..","..KAACMMCaaAaK..","..KddMMddddddK..",".KCAAMaaAaaaCaK.",".KKKKKKKKKKKKKK."],
	"yan":["..KaaaMMaMaaMK..","..KaACMCCMaAaK..","..KAAAMWWMAAaK..",".KCAAAMMMMAaaaK.",".KCCAAaaaaaaCCK.","KCCKAAAAaaaaKCCK","KKKKKKKKKKKKKKKK"],
	"wan":["..KCCCMCCCAAAK..","..KACAMAAWWaaK..","..KACAAWWAAaaK..","..KAhMMhhdhAaK..",".KCAAAAAACCAaaK.","KWCCCCCCCWCCaaaK","KKKKKKKKKKKKKKKK"]
}

static func palette(id):
	var dye={"K":INK,"W":PAPER}
	var rgb=CLOTH[id].split(" ")
	for i in SWATCH.length(): dye[SWATCH[i]]=Color(rgb[i])
	return dye

static func stamp(img,x0,y0,rows,dye):
	for y in rows.size():
		var line=rows[y]
		for x in line.length():
			if line[x]!=".": img.set_pixel(x0+x,y0+y,dye[line[x]])

static func head(id,p,col):
	var cell=Image.create(20,15,false,Image.FORMAT_RGBA8)
	stamp(cell,0,0,HEADS[id],p)
	# Turn the face away. Keep the cap, folds, braids and headpiece.
	if col==1:
		for y in range(7,14):
			for x in range(3,16):
				var c=cell.get_pixel(x,y)
				if c in [p.s,p.S,p.r]:
					cell.set_pixel(x,y,p.d if y>=12 or x%5==0 and y>9 else p.h)
		if id in ["wu","xia","wan","xiu"]:
			stamp(cell,7,8,[".KhhK.","KHHhhK","KhhhdK",".MMMK.",".KhdK.",".KhdK."],p)
		return cell
	if col==2:
		for y in range(8,14):
			for x in range(9,15):
				if cell.get_pixel(x,y) in [p.s,p.S,p.r]:
					cell.set_pixel(x,y,p.d if x==9 or y>11 else p.h)
		cell.fill_rect(Rect2i(4,9,3,3),p.s)
		cell.set_pixel(3,11,p.s)
		stamp(cell,9,10,["rrd","srd"],p)
	for x in ([6] if col==2 else [7,12]):
		cell.fill_rect(Rect2i(x,9,1,2),INK)
		if id in ["wu","yan","lian"]:
			cell.set_pixel(x-1 if x==7 else x+1,9,INK)
		elif id!="shi":
			cell.set_pixel(x-1 if x<9 else x+1,11,p.r)
	cell.fill_rect(Rect2i(5 if col==2 else 9,12,2,1),p.r)
	return cell

static func frame(id,p,face,col,row):
	var img=Image.create(24,24,false,Image.FORMAT_RGBA8)
	var travel=row==1 or row==2
	var attack=row==3 or row==4
	var dx=(-2 if attack else 0) if col==2 else 0
	var dy=1 if row==3 and col==0 else 0
	var back=col==1
	# Passing and contact poses, with counter-swing of the sleeves.
	for side in [-1,1]:
		var stride=side*(1 if row==1 else -1) if travel else 0
		var boot=12+3*side-2+stride
		var lift=1 if stride>0 else 0
		stamp(img,boot,20-lift,["KaaK","Khhd","KKKK"],p)
	stamp(img,4+dx,13+dy,COATS[id],p)
	if back:
		stamp(img,8,14,["KAAAAaaK","KhhhhhdK","KHHhhhdK","KddMMddK","KhhMMhdK","KKKKKKKK"],p)
	if col==2 and row!=4:
		stamp(img,16+dx,14,["KhhK","KHHK","KddK","KMhK","KhhK","KKKK"],p)
	for side in [-1,1]:
		var swing=side*(1 if row==1 else -1) if travel else 0
		var arm=10+dx+side*(7 if attack else 6)+swing
		var y=15-swing
		if attack:
			y=10 if row==4 else 13
			if col==2 and side==1: y=15
		stamp(img,arm,y,["KCAK","KAAK","KaaK","KssK",".KK."],p)
	var x0=2+dx
	var y0=dy+(0 if row==4 else 1)
	img.blend_rect(face,Rect2i(0,0,20,15),Vector2i(x0,y0))
	if id=="xiu":
		stamp(img,x0+14,y0+13,["KMK","KhK","Khd","KMK","Khd"],p)
	if row==5:
		img.rotate_90(CLOCKWISE)
		var down=Image.create(24,24,false,Image.FORMAT_RGBA8)
		down.blit_rect(img,Rect2i(0,0,24,21),Vector2i(0,3))
		return down
	return img

static func sheet(id):
	var p=palette(id)
	var body=Image.create(96,144,false,Image.FORMAT_RGBA8)
	for col in 3:
		var face=head(id,p,col)
		for row in 6:
			var pose=frame(id,p,face,col,row)
			body.blit_rect(pose,Rect2i(0,0,24,24),Vector2i(col*24,row*24))
			if col==2:
				pose.flip_x()
				body.blit_rect(pose,Rect2i(0,0,24,24),Vector2i(72,row*24))
	return body

# The mugshot is drawn at double the map pixel resolution. Eyes, mouth,
# nose, hair glints and rim light are resolved only here.
static func portraits(id):
	var p=palette(id)
	var bust=frame(id,p,head(id,p,0),0,0).get_region(Rect2i(2,0,20,20))
	bust.resize(40,40,Image.INTERPOLATE_NEAREST)
	for y in 40:
		for x in range(39,-1,-1):
			var c=bust.get_pixel(x,y)
			if c.a==0:
				bust.set_pixel(x,y,p.a.lerp(INK,0.74-(x+y)*0.005))
			elif c==p.H and x>0 and y>0 and bust.get_pixel(x,y-1)!=c:
				bust.set_pixel(x,y,p.H.lerp(PAPER,0.5))
			elif c==INK and x>0 and x<18 and bust.get_pixel(x-1,y).a<1.0:
				bust.set_pixel(x,y,p.C)
	var result=[]
	for mood in 3: # calm / close friend / wounded
		var f=bust.duplicate()
		for x in [14,24]:
			var eyes=x-1 if x<20 else x
			f.fill_rect(Rect2i(eyes,19,3,5),p.s)
			if mood==1:
				stamp(f,eyes,20,[".K.","K.K"],p)
			else:
				stamp(f,eyes,20,["KKK","KWK","K.K","d.d"],p)
				f.set_pixel(eyes+1,22,p.a)
				f.set_pixel(eyes+1,23,p.A)
				if mood==2: f.set_pixel(eyes+(2 if x<20 else 0),19,INK)
			f.fill_rect(Rect2i(eyes-(1 if x<20 else -1),24,3,1),p.r.lerp(p.s,0.42))
		f.fill_rect(Rect2i(18,26,4,2),p.s)
		f.set_pixel(19,24,p.r)
		if id in ["shi","xia","mi"]:
			for x in [12,15,24,27]: f.set_pixel(x,24,p.r)
		if id=="yan": f.set_pixel(28,23,p.M)
		if mood==0:
			if id in ["shi","xia","tao","xiu"]:
				stamp(f,17,25,["d....d",".dddd."],p)
			else: f.fill_rect(Rect2i(18,26,4,1),p.d)
		elif mood==1:
			stamp(f,17,25,["K....K",".KKKK.",".rrrr."],p)
		else:
			stamp(f,17,26,[".KKKK.","K....K"],p)
		result.append(ImageTexture.create_from_image(f))
	return result
