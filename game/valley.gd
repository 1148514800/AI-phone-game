extends RefCounted
const SIZE=Vector2i(80,132)
const EXTENT=Vector2i(200,132)
const ReachLand=preload("res://reach_land.gd")
const FORDS=[Vector2(39,103.5),Vector2(36,72),Vector2(30,33)]
const GATE=Vector2(54,72)
const POINTS={
	"desk":[Vector2(35,118),"驿站柜台"],
	"well":[Vector2(46,120),"应急井"],
	"sign":[Vector2(36,110),"浅槽木牌"],
	"cache":[Vector2(14,94),"行囊"],
	"pipe":[Vector2(60,87),"回水铜管"],
	"valve":[Vector2(56,78),"支渠绞盘"],
	"spring":[Vector2(32,77),"苔泉"],
	"sign2":[Vector2(39,80),"分岔木牌"],
	"note":[Vector2(19,49),"旧维护簿"],
	"camp":[Vector2(44,53),"避风火塘"],
	"berry":[Vector2(65,44),"山莓"],
	"leak":[Vector2(25,38),"冷泉"],
	"vent":[Vector2(33,22),"泄压槽"],
	"frost":[Vector2(41,14),"霜晶水尺"],
	"view":[Vector2(59,18),"旧观景台"],
	"storm":[Vector2(41,98),"雷纹宝箱"],
	"wind":[Vector2(9,88),"风蚀宝箱"],
	"plume":[Vector2(64,16),"霜羽宝箱"],
	"garden_gate":[Vector2(35,14),"回水主闸"],
	"garden_roof":[Vector2(47,10),"屋顶刻图"],
	"garden_shop":[Vector2(20,22),"西工坊"],
	"garden_nut":[Vector2(26,14),"漏水阀座"],
	"garden_bed":[Vector2(52,15),"霜花苗圃"]
}
const CHESTS=["storm","wind","plume"]
const SPRINGS=["well","spring","leak","camp"]
const ENEMIES=[[32,90,0],[48,92,1],[62,90,0],[16,79,0],[13,67,1],[59,78,0],[52,79,1],[39,63,0],[55,58,1],[23,52,0],[17,46,1],[60,46,0],[51,32,0],[51,36,1],[35,21,1],[44,18,0],[40,11,1],[59,21,0]]
# Linear spines with open basins, three lateral crossings and hidden spurs.
const TRAILS=[
	[[39,126],[39,96],[32,91],[35,79],[36,62],[44,53],[38,47],[27,42],[30,28],[41,19],[41,11]],
	[[28,120],[49,120],[52,114],[39,114],[25,111],[22,99],[33,91]],
	[[14,94],[22,95],[13,82],[13,64],[19,49],[31,43]],
	[[13,80],[29,80],[35,79],[56,78],[62,87],[52,92],[33,91]],
	[[56,78],[54,62],[60,45],[52,32],[50,25],[41,19],[59,18]],
	[[19,57],[37,61],[55,61]],[[44,53],[53,46],[65,44]],
	[[25,38],[31,40],[53,39]],[[25,23],[31,27],[49,27]]
]
var roads={}
var walls={}
var water={}
var bridges={}
var props=[]
var grove={}
var nav:=AStarGrid2D.new()
var rng=RandomNumberGenerator.new()
var flags=[]
var spans={}
var cache={}
var legacy_detail={}

func area(pos):
	var y=pos
	if pos is Vector2 or pos is Vector2i:
		y=pos.y
		if pos.x>=132: return preload("res://coast.gd").name_of(pos)
		if pos.x>=ReachLand.EAST:
			if y>=ReachLand.FOREST: return "灯河镇"
			if y>=ReachLand.RUIN: return "鸣铃林"
			return "沉钟地宫"
		if pos.x>=54 and y>107: return "东行山道"
	if y>106: return "折枝驿"
	if y>83: return "垂藤溪谷"
	if y>58: return "响石支渠"
	if y>30: return "松风台地"
	return "雪线遗址"

func _init():
	rng.seed=7791
	nav.region=Rect2i(Vector2i.ZERO,EXTENT)
	nav.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	nav.update()
	var clear={}
	# Half-tile interpolation can visit the same rounded centre several times.
	# Paint each footprint once, before any decoration consumes the map RNG.
	var painted={}
	var shoulder:Array[Vector2i]=[]
	for x in range(-5,6):
		for y in range(-5,6):
			if x*x+y*y<27: shoulder.append(Vector2i(x,y))
	for trail in TRAILS:
		for j in range(1,trail.size()):
			var a=Vector2(trail[j-1][0],trail[j-1][1])
			var b=Vector2(trail[j][0],trail[j][1])
			for i in range(0,ceil(a.distance_to(b)*2)+1):
				var c=Vector2i(a.move_toward(b,i*0.5).round())
				if painted.has(c): continue
				painted[c]=true
				for offset in shoulder:
					var q=c+offset
					if offset.length_squared()<=2: roads[q]=true
					clear[q]=true
	for key in POINTS:
		if key in CHESTS or key.begins_with("garden_"): continue
		var pos=POINTS[key]
		for i in range(-4,5):
			for j in range(-4,5):
				clear[Vector2i(pos[0])+Vector2i(i,j)]=true
	for cross in [[102,105,22],[70,74,13],[32,34,51]]:
		for y in range(cross[0],cross[1]+1):
			for x in SIZE.x:
				var q=Vector2i(x,y)
				water[q]=true
				if absi(x-cross[2])<=1:
					bridges[q]=true
				else:
					walls[q]=true
	for i in 4:
		var c=GATE if i==3 else FORDS[i]
		for q in water:
			if absf(q.x-c.x)<=1 and absf(q.y-c.y)<3:
				spans[q]=i
	var spawns={}
	for spec in ENEMIES:
		var at=Vector2i(spec[0],spec[1])
		spawns[at]=true
		clear[at]=true
	for y in range(-10,SIZE.y+10):
		for x in range(-16,SIZE.x+16):
			var q=Vector2i(x,y)
			if not nav.is_in_boundsv(q) or x<5 or x>74 or y<5 or y>126:
				walls[q]=true
			if water.has(q) or water.has(q+Vector2i.UP): continue
			if (not clear.has(q) and not (y>108 and x>24 and x<53 and y<126)) or (y>=126 or y<6):
				grove[q]=true
				walls[q]=true
				if (x%2==0 and y%2==0) or rng.randf()<0.11:
					tree(x,y)
			elif not roads.has(q) and rng.randf()<0.068:
				var near=false
				for key in POINTS:
					if key in CHESTS or key.begins_with("garden_"): continue
					var site=POINTS[key]
					if site[0].distance_to(Vector2(q))<2: near=true
				if not near and y<108 and not spawns.has(q):
					tree(x,y)
					walls[q]=true
	# The roofs extend above the collision footprint.
	for spec in [[33,116,25,7,4,5],[48,116,25,14,4,5],[28,122,25,7,4,5],[51,123,25,14,4,5],[43,111,25,14,4,5],[42,10,25,14,4,5]]:
		prop(spec[0],spec[1],"House",spec[2],spec[3],spec[4],spec[5])
		for i in range(-2,2):
			for j in range(-2,1):
				walls[Vector2i(spec[0]+i,spec[1]+j)]=true
	for coords in [[30,117],[31,117],[45,116],[49,117],[35,115],[29,123],[46,115],[53,123],[48,124],[36,115]]:
		prop(coords[0],coords[1],"House",16+rng.randi_range(0,1),15,1,1)
	for q in [[37,116],[44,116],[32,123],[45,123],[36,106],[42,106],[33,75],[39,75],[27,35],[33,35],[38,14],[44,14]]:
		prop(q[0],q[1],"House",21,13,1,2)
	for q in [[35,123],[43,123],[36,114],[45,114]]:
		prop(q[0],q[1],"House",22,12,3,2)
	prop(31,119,"Element",3,3,2,2)
	prop(35,117,"House",16,16,3,2)
	prop(54,116,"Nature",12,2,4,3)
	prop(29,116,"Nature",12,2,4,3)
	prop(44,120,"Nature",0,18,3,3)
	for site in POINTS:
		var p=POINTS[site][0]
		match site:
			"desk": prop(p.x,p.y,"Element",11,1,3,1)
			"well","spring","leak": prop(p.x,p.y,"House",3,15,2,2)
			"sign","sign2": prop(p.x,p.y,"House",31,15,2,1)
			"cache","note": prop(p.x,p.y,"Element",4,0,1,1)
			"berry": prop(p.x,p.y,"Nature",3,18,3,3)
			"camp": prop(p.x,p.y,"House",3,8,3,3)
			"view": prop(p.x,p.y,"House",0,15,3,3)
			"pipe","valve","frost","vent":
				for i in range(4): prop(p.x+i*2-3,p.y-1,"Pipes",6,0,2,1)
				prop(p.x,p.y,"House",0,19,3,3)
	# Carve only these glades after laying out v1.0 terrain, keeping legacy
	# snapshots and random decoration stable elsewhere.
	var glades={}
	for c in [Vector2i(41,98),Vector2i(13,92),Vector2i(11,90),Vector2i(9,88),Vector2i(64,16),Vector2i(62,18)]:
		for i in range(-2,3):
			for j in range(-2,3):
				var q=c+Vector2i(i,j)
				glades[q]=true
				walls.erase(q)
				grove.erase(q)
	# The repair loop and garden stairs only open new paths. Do this after
	# consuming the legacy decoration RNG, keeping existing snapshots valid.
	for trail in [
		[Vector2i(33,22),Vector2i(20,22),Vector2i(20,18),Vector2i(26,14),Vector2i(41,14)],
		[Vector2i(41,14),Vector2i(47,14),Vector2i(47,10),Vector2i(52,10),Vector2i(52,15),Vector2i(52,18)]]:
		for i in range(1,trail.size()):
			var start=Vector2(trail[i-1])
			var end=Vector2(trail[i])
			for k in ceili(start.distance_to(end)*2)+1:
				var c=Vector2i(start.move_toward(end,k*0.5).round())
				var radius=4 if c.x<23 else 2
				for x in range(-radius,radius+1):
					for y in range(-radius,radius+1):
						var q=c+Vector2i(x,y)
						if x*x+y*y>radius*radius+2: continue
						glades[q]=true
						walls.erase(q)
						grove.erase(q)
						if x*x+y*y<=1: roads[q]=true
	props=props.filter(func(a):return not (a[1]=="Nature" and glades.has(Vector2i(a[0]))))
	prop(18,18,"House",25,14,4,5)
	for i in range(16,20):
		for j in range(16,19):
			var q=Vector2i(i,j)
			walls[q]=true
			roads.erase(q)
	prop(20,22,"Element",11,1,3,1)
	prop(20,21,"Element",0,1,1,1)
	for x in [27.5,30.5,33.5]: prop(x,14,"Pipes",1,0,3,1)
	prop(35,14,"House",0,19,3,3)
	prop(26,14,"House",0,15,3,3)
	prop(47,10,"House",31,15,2,1)
	# Keep the old grass decoration RNG sequence, including off-map tiles.
	for y in range(-11,145):
		for x in range(45,102):
			var q=Vector2i(x,y)
			if not (water.has(q) or roads.has(q) or grove.has(q)): legacy_detail[q]=true
	# Preserve ties in the western canopy draw order before adding new props.
	props.sort_custom(func(a,b):return a[0].y<b[0].y)
	ReachLand.new().install(self)
	preload("res://coast.gd").install(self)
	for q in walls:
		if nav.is_in_boundsv(q): nav.set_point_solid(q,true)

func tree(x,y):
	var variant
	var r=rng.randf()
	if y<31: variant=[8,2] if r<0.52 else [4,5]
	elif y>104: variant=[12,2] if r<0.45 else [16,2]
	elif y<61: variant=[0,2] if r<0.7 else [4,2]
	else: variant=[16,2] if r<0.45 else ([0,2] if r<0.75 else [4,2])
	if r>0.88 and y<105:
		var rock=12 if y>60 else 16
		prop(x,y,"Nature",rock,5,4,3)
	else:
		prop(x,y,"Nature",variant[0],variant[1],4,3)

func prop(x,y,tex,u,v,w,h):
	props.append([Vector2(x,y),tex,Rect2(u*16,v*16,w*16,h*16)])

func refresh(s):
	var current=[s.ice.has(0),s.ice.has(1),s.ice.has(2),s.done.has("valve")]
	if flags==current: return
	flags=current
	for q in spans:
		nav.set_point_solid(q,not flags[spans[q]])
	cache.clear()

func open(pos:Vector2) -> bool:
	var q:=Vector2i(pos.round())
	return nav.is_in_boundsv(q) and not nav.is_point_solid(q)

func visible(a:Vector2,b:Vector2) -> bool:
	if not open(a) or not open(b): return false
	var last:=Vector2i(a.round())
	if last==Vector2i(b.round()): return true
	var steps:=ceili(a.distance_to(b)*5)
	for i in range(1,steps+1):
		var next:=Vector2i(a.lerp(b,float(i)/steps).round())
		if next==last: continue
		if nav.is_point_solid(next): return false
		if next.x!=last.x and next.y!=last.y:
			if nav.is_point_solid(Vector2i(last.x,next.y)) and nav.is_point_solid(Vector2i(next.x,last.y)): return false
		last=next
	return true

func step_to(pos:Vector2,target:Vector2) -> Vector2:
	var a:=Vector2i(pos.round())
	var b:=Vector2i(target.round())
	if not nav.is_in_boundsv(a) or not nav.is_in_boundsv(b) or nav.is_point_solid(a) or nav.is_point_solid(b): return Vector2.ZERO
	if a==b: return pos.direction_to(target)
	var key:=Vector4i(a.x,a.y,b.x,b.y)
	if not cache.has(key):
		var route:=nav.get_id_path(a,b)
		if cache.size()>500: cache.clear()
		if route.size()<2: return Vector2.ZERO
		# Reuse the long cross-region path for following offscreen parties.
		var count=route.size()-1 if a.x>=ReachLand.EAST or b.x>=ReachLand.EAST else 1
		for i in count:
			cache[Vector4i(route[i].x,route[i].y,b.x,b.y)]=Vector2(route[i+1])
	return pos.direction_to(cache[key])

func safe(pos):
	var q=Vector2i(pos.round())
	if open(pos) and not water.has(q): return pos
	for d in range(1,15):
		for v in [Vector2i.DOWN,Vector2i.UP,Vector2i.RIGHT,Vector2i.LEFT]:
			var n=q+v*d
			if open(Vector2(n)) and not water.has(n): return Vector2(n)
	return Vector2(39,120)
