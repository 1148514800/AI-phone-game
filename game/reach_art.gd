extends RefCounted
# Front layer. Positions are in world pixels (16 per cell) after visibility
# tests. Fixed art uses the same nearest-filtered atlas as the original valley.
const Land=preload("res://reach_land.gd")
const INK=Color("1c253a")
const TEAL=Color("83ffea")
const GOLD=Color("ffdf90")
const EMBER=Color("ff904e")
const LIGHTS=[
	[59,117],[64,120],[74,113],[77,120],[85,117],[91,117],[93,111],[96,109],
	[102,109],[105,113],[107,119],[115,119],[118,109],[124,109],[100,124],[111,124]
]
const CRYSTALS=[
	[84,15],[90,8],[92,22],[87,35],[93,26],[100,29],[103,38],[113,38],[108,9],
	[116,14],[100,14],[101,24],[115,24],[121,29],[130,31],[124,16],[133,8],
	[105,46],[111,46],[124,9],[119,35],[97,11],[115,32]
]
const FIRES=[
	[84,10],[90,10],[87,29],[95,29],[120,30],[128,30],[126,9],[132,9],
	[105,41],[111,41],[105,49],[111,49],[103,13],[113,13],[103,21],[113,21]
]
const CANOPY=Color("70cdae")
const LIFT={"gate":53,"mill":55,"bell":56,"glade":50,"hall":49,"inn":49,"caravan":48,"pier":48,"steps":34,"mouth":36,"hive":48,"smith":42,"tutor":43,"campfire":43,"west":44,"east":44}
var atlas=preload("res://reach_sprites.gd").new()
var tiles=atlas.sprites
var land
var t=0.0
var r={}
var labels=[]
var title_boxes=[]

func icon(id,p,scale=1.0,tint=Color.WHITE):
	var region=tiles[id]
	var size=(region.size*scale).round()
	land.draw_texture_rect_region(atlas.texture,Rect2((p-size/2).round(),size),region,tint)

func glow(p,size,c,alpha=0.7):
	var v=Vector2.ONE*size
	land.draw_texture_rect_region(atlas.texture,Rect2((p-v*0.5).round(),v),tiles.glow,Color(c,alpha))

func pixel(rect,c):
	land.draw_texture_rect_region(atlas.texture,rect,tiles.dot,c)

func disc(p,radius,c):
	if radius<=0: return
	var v=Vector2.ONE*radius
	land.draw_texture_rect_region(atlas.texture,Rect2(p-v,v*2),tiles.orb,c)

func sprite(key,dst,col,row,c):
	var cell=atlas.actors[key].size.x*0.25
	var region=Rect2(atlas.actors[key].position+Vector2(col,row)*cell,Vector2(cell,cell))
	land.draw_texture_rect_region(atlas.texture,dst,region,c)

func tile(id,x,y,w,h,p,tint=Color.WHITE,scale=1.0):
	var size=Vector2(w,h)*16*scale
	var dst=Rect2((p-size/2).round(),size)
	var src=Rect2(x*16,y*16,w*16,h*16)
	if atlas.patches.has(id) and atlas.patches[id].has(src):
		land.draw_texture_rect_region(atlas.texture,dst,atlas.patches[id][src],tint)
	elif id in atlas.actors: sprite(id,dst,x,y,tint)
	else: land.draw_texture_rect_region(land.TEX[id],dst,src,tint)

func box(p,x,y,w,h,c):
	pixel(Rect2((p+Vector2(x,y)).round(),Vector2(w,h)),Color(c))

func paint(l):
	land=l
	t=l.t
	r=l.g.s.reach
	var b=l.bounds
	labels.clear()
	if b.end.x<55 or b.position.x>136: return
	if l.camera.x>=Land.EAST and b.position.x<Land.EAST and b.position.y<Land.RUIN:
		# The snow garden lies behind the western rock face, above the vault.
		var end=Vector2(Land.EAST-0.5,Land.RUIN-0.5)*16
		land.draw_rect(Rect2((b.position*16).floor(),end-(b.position*16).floor()),Color("161b30"))
		for j in 5:
			var at=Vector2(78-j%2,6+7*j)
			if b.has_point(at):
				icon("crystal",at*16,0.85,Color("7767b6"))
				glow(at*16,42,TEAL,0.25)
	if b.end.y>=50 and b.position.y<120 and b.end.x>=80: _crossings()
	if b.end.y>=100: _town()
	if b.position.y<=99 and b.end.y>=48 and b.end.x>=80: _grove()
	if b.position.y<=50 and b.end.x>=80: _deep()
	for id in l.g.reach.SITES:
		var at=l.g.reach.SITES[id][0]
		if not b.has_point(at): continue
		var p=at*16
		var off=p-Vector2(0,23 if id in ["tutor","smith","hive","campfire","vault"] else 14)
		match id:
			"post":
				tile("House",31,15,2,1,p-Vector2(0,8))
				tile("House",21,13,1,2,p-Vector2(22,8))
			"pier","caravan":
				_coach(off,id=="pier")
			"hall","inn":
				_stall(off,id=="inn")
			"smith":
				tile("House",16,15,1,1,off+Vector2(25,0))
				tile("House",14,13,2,2,off+Vector2(33,-6))
				_npc(off,"shi",Color("ffb491"))
				tile("Element",2,3,2,1,off+Vector2(-8,8))
				_flame(off+Vector2(30,-10))
			"tutor":
				_npc(off,"mi",Color("c7d5ff"))
				for j in 3:
					var a=t*1.4+TAU*j/3
					var dot=off+Vector2(cos(a)*17,sin(a)*6)
					glow(dot,13,TEAL)
					land.mark(dot,TEAL)
			"gate":
				_gate(off)
			"campfire":
				tile("House",3,8,3,3,off-Vector2(30,8))
				icon("hearth",off)
				if not land.low: glow(off,78,EMBER,0.33+0.04*sin(t*7))
				_flame(off-Vector2(0,8))
			"reed":
				if not "far_reed" in l.g.s.done:
					for x in [-12,0,12]: _herb(off+Vector2(x,abs(x)/3))
			"hive":
				tile("Nature",4,2,4,3,off-Vector2(12,13),CANOPY)
				if not "far_hive" in l.g.s.done: _hive(off)
			"mill": _mill(off)
			"pond":
				tile("House",3,15,2,2,off)
				glow(off,50,TEAL,0.6)
				tile("Element",4,0,1,1,off+Vector2(10,-4))
			"glade":
				tile("Nature",0,5,4,3,off-Vector2(0,9),CANOPY)
				tile("House",3,8,3,3,off,Color("9cbd91"),0.9)
				if not "far_glade" in l.g.s.done: glow(off,30,GOLD)
			"steps","mouth":
				for x in [-36,36]:
					tile("House",0,19,3,3,off+Vector2(x,-3),Color("99b7e9"),0.8)
					icon("crystal",off+Vector2(x,-16))
				if id=="mouth":
					for y in 4:
						box(p,-29,1+y*3,58,2,"9a826c")
					for x in [-27,25]:
						box(p,x,1,2,12,"71534f")
			"west","east":
				_disc(off,32,TEAL if id=="west" else EMBER)
				tile("House",0,19,3,3,off,Color("bddeff") if id=="west" else Color("ffc486"),0.8)
				if id=="east": _flame(off-Vector2(0,9))
				else: icon("crystal",off-Vector2(0,9),1.35)
				if id in r.tuned: glow(off,70,TEAL)
			"bell": _bell(off)
			"vault":
				var open="far_vault" in l.g.s.done
				_disc(off,27,GOLD)
				glow(off,65,GOLD,0.2 if open else 0.65)
				land.draw_texture_rect_region(land.CHEST,Rect2(off-Vector2(12,12),Vector2(24,24)),Rect2(16 if open else 0,0,16,16))
			"rift":
				_disc(off,26,TEAL)
				tile("House",3,19,2,2,off,Color("a9dafa"))
				icon("crystal",off-Vector2(0,10),1.4)
				glow(off,55,TEAL)
		var label=l.g.reach.label(l.g,id)
		if label!="":
			labels.append([p-Vector2(0,LIFT.get(id,35)),label,TEAL if id in l.g.reach.STOPS else GOLD])
	for pos in l.g.reach.gather_spots(l.g):
		if b.has_point(pos):
			_herb(pos*16-Vector2(0,5))
			land.mark(pos*16-Vector2(0,20+sin(t*4)*2),TEAL)

func titles():
	title_boxes.clear()
	# Keep letterforms at screen resolution under the 3x pixel-art transform.
	var half=land.get_viewport_rect().size*0.5
	for item in labels:
		var p=item[0].round()
		var delta=(p-land.camera*16)*land.scale
		if abs(delta.x)>half.x-94 or delta.y>half.y-45 or delta.y<176-half.y: continue
		if abs(delta.x)>half.x-360 and delta.y>half.y-310: continue
		if abs(delta.x)<87 and abs(delta.y+12)<57:
			p.y=round(land.camera.y*16+(16 if delta.y>0 else -26))
		var size=20
		var width=land.font.get_string_size(item[1],0,-1,size).x
		title_boxes.append(Rect2(land.to_global(p)-Vector2(width/2+14,17),Vector2(width+28,34)))
		land.draw_set_transform(p,0,Vector2.ONE/land.scale)
		box(Vector2.ZERO,-width*0.5-11,-16,width+22,32,"142838ee")
		box(Vector2.ZERO,-width*0.5-13,-11,3,22,item[2])
		box(Vector2.ZERO,width*0.5+10,-11,3,22,item[2])
		land.draw_string(land.font,Vector2(-width/2,7).round(),item[1],0,-1,size,item[2])
	land.draw_set_transform(Vector2.ZERO)

func _coach(p,station):
	if station:
		tile("House",21,13,1,2,p+Vector2(-30,-2))
		tile("House",16,15,1,1,p+Vector2(28,2))
	box(p,-22,-7,44,15,"553138")
	box(p,-21,-6,42,12,"b96546")
	for x in [-13,13]:
		disc(p+Vector2(x,7),7,INK)
		disc(p+Vector2(x,7),5,Color("d18f59"))
		disc(p+Vector2(x,7),3,Color("63363a"))
	tile("House",16,16,3,2,p-Vector2(0,11),Color.WHITE if station else Color("b3dadb"))
	tile("Element",0,1,1,1,p+Vector2(1,-2))

func _npc(p,key,shade):
	icon("host_"+key,p-Vector2(0,1+round(sin(t*3))),1.45,shade)

func _stall(p,inn):
	var tint=Color("ffbcb0") if inn else Color("79eadf")
	box(p,-23,-21,3,29,"663945")
	box(p,20,-21,3,29,"663945")
	tile("House",16,16,3,2,p-Vector2(0,18),tint)
	for x in range(-16,17,8):
		box(p,x-2,-28,4,7,"924753" if inn else "286769")
		box(p,x-2,-22,4,1,"fce099")
	_npc(p-Vector2(10,4),"tao" if inn else "wu",Color.WHITE)
	tile("Element",11,1,3,1,p+Vector2(0,13))
	tile("Element",0,1,1,1,p+Vector2(17,9))
	for x in [-23,23]:
		var lamp=p+Vector2(x,-6)
		icon("lantern",lamp)
		if not land.low: glow(lamp,30,GOLD,0.4)

func _lamp(p):
	icon("post",p-Vector2(0,9))
	if r.flow=="town":
		glow(p-Vector2(0,12),54,GOLD,0.88)
		box(p,-2,-15,4,4,"fff4ae")

func _gate(p):
	for x in [-43,43]:
		box(p,x-4,-25,9,42,"512637")
		box(p,x-2,-25,5,42,"af4431")
		box(p,x-5,12,11,5,"34434e")
		icon("lantern",p+Vector2(x*0.8,-12),1.3)
	box(p,-56,-28,112,7,"833b34")
	box(p,-58,-30,116,4,"343a4e")
	box(p,-47,-18,94,3,"753737")
	for x in [-56,56]:
		box(p,x-4,-34,8,5,"343a4e")
		box(p,x-3,-36,6,2,"efa540")

func _town():
	preload("res://sunlit511.gd").town(self)
	for at in LIGHTS:
		var q=Vector2(at[0],at[1])
		if land.bounds.has_point(q): _lamp(q*16)
	# Suspended festival lights and shopfront displays.
	for x in [89,99,109,120]:
		var q=Vector2(x,109)
		if not land.bounds.has_point(q): continue
		var p=q*16
		icon("garland",p-Vector2(0,14))
		if r.flow=="town":
			for j in [-54,-18,18,54]:
				glow(p+Vector2(j,-17 if abs(j)==54 else -11),36,GOLD,0.88)
	for at in [[92,109],[105,109],[123,117]]:
		var q=Vector2(at[0],at[1])
		if land.bounds.has_point(q): tile("House",22,20,3,2,q*16)
	# Broken reflections between the piers move with the current.
	if land.low or land.bounds.end.y<114 or land.bounds.position.y>115: return
	for x in [84,92,96,105,107,114,117,126,130]:
		var q=Vector2(x,114)
		if not land.bounds.has_point(q): continue
		for j in 4:
			var h=fposmod(j*7+t*5+x,25)
			var at=q*16+Vector2(sin(h*0.5+x)*3,h-4)
			var a=sin(h*PI/25)*(0.74 if r.flow=="town" else 0.36)
			box(at,-4,0,6+j%3*3,1,Color(GOLD if j%2 else TEAL,a))


func _crossings():
	for bridge in Land.BRIDGES:
		var q=Vector2(bridge[0],bridge[1])
		if not land.bounds.has_point(q): continue
		var h=16*(bridge[2]-bridge[1]+1)
		for side in [-1,1]:
			var p=q*16+Vector2(side*(bridge[3]*8-2),-8)
			land.draw_set_transform(p+Vector2(0,h/2-4),0,Vector2(side,1))
			icon("rail_short" if h==32 else "rail_long",Vector2.ZERO)
			land.draw_set_transform(Vector2.ZERO)
			if q.y>=100 and r.flow=="town":
				for v in [p,p+Vector2(0,h)]: glow(v-Vector2(0,11),24,GOLD,0.85)
	if land.bounds.position.y>80: return
	for coord in [[103,72,3],[114,72,2],[89,51,3]]:
		var q=Vector2(coord[0],coord[1])
		if not land.bounds.has_point(q): continue
		var p=q*16-Vector2(8,8)
		var w=coord[2]*16
		box(p,0,-5,w,40,"287c95")
		for j in range(0,w,4):
			var off=round(fposmod(j*37+t*49,28))
			var h=sin(74*j)*3
			box(p,j,h,4,32-h,"55c8d7" if j%8==0 else "8ce4e6")
			box(p,j,off-1,2,7,"d6fffd")
			disc((p+Vector2(j,31+sin(t*5+j)*2)).round(),4,Color("d4fffa"))
			box(p,j,38+sin(t*5+j)*3,7,1,"98ecea")

func _herb(p):
	glow(p,45,Color("90ffb3"),0.45+sin(t*4)*0.2)
	icon("herb",p,1.4)
	for j in (2 if land.low else 5):
		var k=fposmod(t*9+j*15,19)
		box(p,sin(j*2.4+k*0.2)*9,-k,1,2,"c5ffce")

func _hive(p):
	for i in 5:
		var width=round(sin(i*0.7)*6+5)
		box(p,-width,i*4-13,width*2,5,"762e33")
		box(p,1-width,i*4-13,width*2-2,3,"ffb946")
		box(p,3-width,i*4-13,width,1,"ffe27f")
	land.draw_circle(p,3,INK)
	for i in 4:
		var d=Vector2(sin(t*2+i*3)*21,cos(t*3+i)*10)
		box(p+d,-1,-1,4,3,"402431")
		box(p+d,0,-1,2,3,"ffc944")
		box(p+d,-1,-3,2,2,"fff8cb")

func _mill(p):
	tile("Pipes",1,0,3,1,p+Vector2(-26,8))
	tile("House",0,19,3,3,p+Vector2(0,2),Color("c6cfa4"))
	var hub=p-Vector2(0,7)
	land.draw_arc(hub,24,0,TAU,24,INK,5)
	land.draw_arc(hub,24,0,TAU,24,Color("af5b39"),3)
	for i in 8:
		var a=TAU*i/8+(0.18 if r.flow=="" else t)
		land.draw_set_transform(hub,a)
		box(Vector2.ZERO,1,-1,28,3,"773f35")
		box(Vector2.ZERO,18,-3,12,7,"472f32")
		box(Vector2.ZERO,19,-2,10,5,"c36542" if r.flow=="" else "409797")
		box(Vector2.ZERO,19,-2,10,1,"ffcf7d" if r.flow=="" else "96ffe6")
	land.draw_set_transform(Vector2.ZERO)
	land.draw_circle(hub,7,INK)
	land.draw_circle(hub,5,GOLD)
	land.draw_circle(hub,3,Color("a55337") if r.flow=="" else TEAL)
	if r.flow!="": glow(hub,60,TEAL)

func _grove():
	preload("res://sunlit511.gd").grove(self)
	for at in [[85,85],[105,91],[125,85],[112,61],[104,54],[117,55]]:
		var q=Vector2(at[0],at[1])
		if land.bounds.has_point(q): tile("Nature",0,5,4,3,q*16,Color(CANOPY,0.32+0.68*smoothstep(1.0,3.0,land.camera.distance_to(q))))
	for at in [[103,96],[90,89],[124,85],[93,80],[114,68],[88,62],[96,57],[105,55],[123,57]]:
		var q=Vector2(at[0],at[1])
		if land.bounds.has_point(q): tile("Nature",3,18,3,3,q*16,Color(Color("9ad4bd"),0.35+0.65*smoothstep(0.8,2.0,land.camera.distance_to(q))),0.65)
	if land.camera.y>101: return
	if not land.low:
		for at in [[95,92],[88,86],[108,92],[105,92],[96,84],[103,78],[115,78],[120,64],[111,68],[87,62],[99,57],[125,61]]:
			var q=Vector2(at[0],at[1])
			if not land.bounds.has_point(q): continue
			var center=q*16
			glow(center,45,TEAL,0.34+sin(q.x+t*2)*0.13)
			icon("spore",center)
			icon("spore",center+Vector2(-8,3),0.63)
	for j in ((18 if land.low else 44) if r.flow=="wood" else (7 if land.low else 19)):
		var p=land.camera*16+Vector2(fposmod(j*161+sin(t+j)*8+t*3,560)-280,fposmod(j*131-t*(4+j%5),260)-130)
		if p.y<48*16 or p.y>=100*16 or p.x<80*16: continue
		var a=0.6+sin(j+t*3)*0.32
		glow(p,13,TEAL,a)
		if a>0.82 and j%3==0: icon("star",p,0.72,Color("f5ffd9"))
		else: box(p,0,0,2,2,"d3ffba")

func _disc(p,radius,c):
	glow(p,radius*3.4,c,0.17)
	for j in 8:
		var a=TAU*j/8
		land.draw_arc(p,radius,a+0.03,a+PI/4-0.03,7,INK,3)
		land.draw_arc(p,radius,a+0.03,a+PI/4-0.03,7,Color(c,0.7),1)
		land.mark(p+Vector2.RIGHT.rotated(a)*radius,c)
	land.draw_arc(p,radius-5,0,TAU,48,Color(c,0.5),1)

func _flame(p):
	glow(p,55,EMBER,0.6+sin(t*8)*0.1)
	icon("fire",p+Vector2(0,round(sin(t*8))),1.4)
	for i in 3:
		var h=fposmod(i*23+t*12,22)
		box(p,sin(h*0.3+i)*4,-h,1,2,"ffe072")

func _deep():
	if not land.low:
		for j in 17:
			var p=land.camera*16+Vector2(fposmod(j*87+sin(t+j)*5,496)-248,fposmod(j*151-t*(2+j%6),268)-134)
			if p.x<=80*16 or p.x>132*16 or p.y>48*16: continue
			var col=Color("70dfdf") if p.x<116*16 else Color("b7adff")
			box(p,0,0,1,2,Color(col,0.37+sin(j+t*2)*0.27))
	for xy in CRYSTALS:
		var q=Vector2(xy[0],xy[1])
		if not land.bounds.has_point(q): continue
		var p=q*16
		var c=Color("a192ff") if q.x>115 else TEAL
		tile("Nature",0,13,1,1,p,Color("7895b1"))
		icon("crystal",p+Vector2(0,-9),1.6,Color("e0aeff") if q.x>115 else Color.WHITE)
		icon("crystal",p+Vector2(8,-3),0.85)
		glow(p-Vector2(0,9),59,c,0.55+0.14*sin(t*2+q.y))
	for xy in FIRES:
		var q=Vector2(xy[0],xy[1])
		if not land.bounds.has_point(q): continue
		var p=q*16
		glow(p,93,EMBER,0.18+sin(t*3+q.x)*0.04)
		box(p,-5,-12,10,16,"1e2238")
		box(p,-3,-10,6,14,"48566b")
		box(p,-6,-13,12,4,"bc744e")
		box(p,-6,-12,12,1,"f8c477")
		box(p,-6,2,12,3,"2b2b47")
		_flame(p-Vector2(0,19))
	for xy in [[105,11],[111,11],[103,15],[113,15],[97,24],[115,26],[127,15],[89,35],[129,35],[92,9],[96,37]]:
		var q=Vector2(xy[0],xy[1])
		if land.bounds.has_point(q): tile("Nature",16,5,4,3,q*16,Color("8995b7"),0.68)

func _bell(p):
	var c=TEAL if r.rung else GOLD
	_disc(p,47,c)
	for x in [-25,25]:
		box(p,x-3,-30,7,39,"232032")
		box(p,x-1,-30,3,39,"795548")
		box(p,x-5,5,11,5,"44394a")
		box(p,x-4,6,9,1,"d59152")
	box(p,-32,-33,64,6,"342d40")
	box(p,-33,-32,66,2,"b0754c")
	icon("bell",p-Vector2(0,10),1.65,Color.WHITE if r.rung else Color("c3c0b4"))
	if r.rung:
		glow(p,90,TEAL,0.65)
		for j in 3:
			var f=fposmod(j/3.0+t*0.33,1)
			land.draw_arc(p,20+40*f,0,TAU,64,Color(TEAL,0.7-f*0.7),1)

func monster(a,p,c):
	var step=round(sin(t*13)*2) if a.walk else 0
	var pos=p+Vector2(0,-5+step)
	match a.breed:
		"moth":
			pos.y+=round(sin(t*4)*2)
			glow(pos,40,TEAL,0.36)
			for side in [-1,1]:
				var scale=1.3+sin(t*23)*0.11 if a.warn>0 else 0.68+sin(t*15)*0.23
				land.draw_set_transform(pos,0,Vector2(side*scale,1))
				icon("wing",Vector2(-5,0),1.15,c)
			land.draw_set_transform(Vector2.ZERO)
		"warden":
			if a.warn>0 or a.rush>0:
				var turn=a.aim.angle()
				land.draw_arc(pos,16,turn-0.95,turn+0.95,12,INK,4)
				land.draw_arc(pos,16,turn-0.95,turn+0.95,12,GOLD,2)
			icon("warden",pos,1.4,c)
		"bell":
			var peaceful=r.tuned.size()==2
			glow(pos,50,TEAL if peaceful else EMBER,0.45)
			var angle=sin(t*14)*0.16 if a.warn>0 or a.get("roar",0)>0 else 0.0
			var windup=clampf(a.get("stomp",0)/land.g.combat.boss.STOMP,0,1)
			land.draw_set_transform(pos-Vector2(0,round(7*windup)),angle)
			icon("giant",Vector2.ZERO,1.52,c if not peaceful else Color("89f1ff"))
			land.draw_set_transform(Vector2.ZERO)
