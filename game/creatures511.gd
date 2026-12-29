extends RefCounted
# Read the silhouette before the telegraph. Plates, jaws and fins share
# the colour of the magic that drives them; the warning rings stay intact.
const ROCK=["221e36","493045","784351","b95b48","eb8358","79353c","ffcd82","fff2b4","bdefff","588cb4"]
const BRIAR=["1e283d","273455","285449","518742","8db848","dc4e40","ff874e","ffe481","ffefe7","a44147"]
const FROST=["192240","3c3159","444880","677ca5","93b9c7","357497","64bde6","dbffff","ffa156","f05b3d"]
const PEARL=["152543","263455","1a586f","398e9f","80dbc8","cc5b6b","ffa36d","ffde99","ffffca","70ffd8"]
const CORAL=["24223b","472540","803249","b8503f","ee8350","f15541","ffc277","ffde99","ffffda","75e8d0"]
const MANTA=["211936","472753","68407a","90537f","de7b73","d54b6c","ffab86","ffde99","fff7d1","7df2dd"]
const PLATE=[
	"....0.....", "...070.0..", "...076040.", ".0.0640460", ".040340640",
	".064344320","0033332221","0246766442","0346722332","0222633321",
	".021022011",".010886033","..01084032","..02622021","...0700111","...0600210","....00000."]
const LATERAL=[
	"..........0....0....","........070..040....","......0460..04600...",
	".....0764030460440..","...000644340440340..","..07644333044033300.",
	".0664433322333322340",".0433003322223332230","03320860021222211220",
	"00021843221032143210","0331022200103213200.","0642266101222121010.",
	".002070011111110.00.","..006022020220......","...0000000000......."]
const BARK=[
	".0......0..",".40....040.","0340..0430.","034304430.0",".0344430040",
	"..034323340","00033442333","04300022223","02406700000",".0306789595",
	".0200687587","..021090560","...00201901",".....021110","......00000"]
const SALT=[
	"............0.","..0.....0..070",".070...0700760",".0460076400640",
	"..066644306630","..034444303330","...02330000000","...00033444444",
	"..024444444333","..044330000090",".0433002234940","00330224339893",
	"03303243334940","02203233233390",".0202222222200","..000000000022",
	"...02888300220","..002228721002","..023322221111",".0230111103332",
	".030..02320120",".00..030.00000","....00........"]
const CLAW=[
	"...00....0.", "..060...060", ".0670...040", ".0740..0430", "07644004430", "06433444320", "04333333220", ".0322222210", "..01222210.", "...001110..", ".....000..."]

static func mirror(rows):
	var lines=[]
	for left in rows:
		var s=left
		for i in range(left.length()-2,-1,-1): s+=left[i]
		lines.append(s)
	return lines

static func quadruped(a,palette):
	var sheet=Image.create(96,144,false,Image.FORMAT_RGBA8)
	var side=a._paint(LATERAL,palette)
	var front=a._paint(mirror(PLATE),palette)
	var back=front.duplicate()
	# Cover the face and tusks from behind with the lower rock spurs.
	back.fill_rect(Rect2i(0,8,19,9),Color.TRANSPARENT)
	var spine=a._paint(mirror(["0332203444","0233102333",".024202332",".023310222",".022210001","..01100222","...0222111","....000000"]),palette)
	back.blend_rect(spine,Rect2i(Vector2i.ZERO,spine.get_size()),Vector2i(0,8))
	var hoof=a._paint(["0000","0320","0230","0110","0000"],palette)
	for col in 3:
		var hide=[front,back,side][col]
		for row in 6:
			var pose=Image.create(24,24,false,Image.FORMAT_RGBA8)
			var shift=[0,1,-1,0,0,0][row]
			for leg in [-1,1]:
				var h=leg*shift
				var feet=Vector2i(10+leg*5+h,18+mini(0,h))
				pose.blit_rect(hoof,Rect2i(0,0,4,5),feet)
			var offset=Vector2i(2,3+int(col==2)-absi(shift))
			if row==3: offset+=[Vector2i.DOWN,Vector2i.UP,Vector2i.LEFT][col]*2
			pose.blend_rect(hide,Rect2i(Vector2i.ZERO,hide.get_size()),offset)
			if row==5: pose.rotate_90(CLOCKWISE)
			sheet.blit_rect(pose,Rect2i(0,0,24,24),Vector2i(24*col,24*row))
			if col==2:
				pose.flip_x()
				sheet.blit_rect(pose,Rect2i(0,0,24,24),Vector2i(72,24*row))
	return sheet

static func install(a):
	a._add(a.actors,"boar",quadruped(a,ROCK))
	a._add(a.actors,"rime",quadruped(a,FROST))
	a._sprite("bramble",mirror(BARK),BRIAR)
	a._sprite("matriarch",mirror(SALT),PEARL)
	a._sprite("pincer",CLAW,PEARL)
	a._sprite("rust_claw",CLAW,CORAL)
	a._sprite("reef_crab",mirror([".0......00","040...0632","0340003443",".034444433",".023333332","..00000000",".022772002","0032077202","0233221112",".010321111",".00.021020","...00.0000"]),CORAL)
	a._sprite("reef_manta",mirror(["000...........","04900.........","0344900...0000",".0344440004664",".0244344334333","..023252332222","...03233221991","....0233211771",".....021122001","......00012220","........000110","..........0000","............03",".............0"]),MANTA)
	a._sprite("reef_eel",[
		".............0......","..........0.0700....",".........0400490....",
		".......003440390....",".....00233322220....","....034433099200....",
		"...0344321000210....","..03433920491120....","..02222210122020.00.",
		"...00777710003200340",".....000000013340920","...00711710012339920",
		"...02222210112333220","....001100011112220.", "......000012210000..",
		"..........0000......"],MANTA)
	a._sprite("snowburst",[
		".....0.....", "..0..0..0..", "...0.0.0...", "....000....", "...00.00...", "0000...0000", "...00.00...", "....000....", "...0.0.0...", "..0..0..0..",".....0....."],["ffffff"])
	a._sprite("flametail",[
		"...0....", "...00...", "..000...", ".00000.0", "00000000", "000..000", "000...00", ".00..00."],["ffffff"])

static func reef(l,a,q,tint):
	var queen=a.id=="reef_mother"
	var e=l.east
	if a.id in ["reef_manta","reef_eel"]:
		var scale=Vector2(-1 if a.id=="reef_eel" and a.look.x>0 else 1,1.0+0.16*sin(l.t*7))
		l.draw_set_transform(q,0,scale)
		e.icon(a.id,Vector2.ZERO,1.26,tint)
		l.draw_set_transform(Vector2.ZERO)
		return
	var armored=queen and a.get("crack",0)<=l.t
	if queen:
		e.glow(q,56,Color("6bffe6") if armored else Color("ffc66f"),0.52)
	var wave=a.get("foam",0)>l.t
	if queen and not armored: tint=tint*Color("ffa89b")
	e.icon("matriarch" if queen else "reef_crab",q,1.14,tint)
	for i in [-1,1]:
		var phase=sin(l.t*7+i)*0.14
		var offset=Vector2(i*(17 if queen else 12),-6 if wave else -2)
		l.draw_set_transform(q+offset,-i*(phase+(0.32 if wave else -0.06)),Vector2(-i,1))
		e.icon("pincer" if queen else "rust_claw",Vector2.ZERO,1.23 if queen else 0.93,tint)
	l.draw_set_transform(Vector2.ZERO)
	if armored:
		l.draw_arc(q,17,0,TAU,8,Color("9bffe0"),1.6)
	elif queen:
		e.icon("star",q+Vector2(0,-2),1.0+sin(l.t*5)*0.2,Color("ffdb73"))

# Each paired element has a short-lived, distinct shape at its true impact.
static func seal(l,p,kind,u):
	var e=l.east
	var a=sin(PI*u)*0.77
	if kind=="mantle59":
		e.glow(p,58,Color("72c8ff"),a)
		e.icon("snowburst",p,(1.3+1.2*u),Color(Color("fff4d4"),a))
	elif kind=="vortex59":
		e.glow(p,68,Color("8bffaf"),a)
		for i in 4:
			var v=Vector2.from_angle(2.6*u+i*TAU/4)
			e.icon("leaf",p+v*(15+28*u),1.7,Color(Color.WHITE,a))
	else:
		e.glow(p,60,Color("ff9f3e"),a)
		e.icon("flametail",p+Vector2.UP*(6+18*u),1.7,Color(Color("ffb46b"),a))
		e.icon("flametail",p+Vector2.UP*(4+16*u),1.05,Color(Color("fff3af"),a))
