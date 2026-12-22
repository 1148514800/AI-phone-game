extends SceneTree
const Valley=preload("res://valley.gd")
const Reach=preload("res://reach.gd")
var failed=0
func check(ok,msg):
	if not ok:
		print("FAIL ",msg)
		failed+=1

func _initialize():
	var m=Valley.new()
	var home=Vector2i(39,120)
	check(m.nav.region==Rect2i(0,0,200,132),"navigation bounds")
	var points=Reach.HERBS.duplicate()
	for site in Reach.SITES.values(): points.append(site[0])
	for guard in Reach.GUARDS: points.append(Vector2(guard[0],guard[1]))
	for xy in points:
		var q=Vector2i(xy)
		check(m.nav.get_id_path(home,q).size()>0,"entry "+str(q))
		check(m.nav.get_id_path(q,home).size()>0,"return "+str(q))
		for x in range(-2,3):
			for y in range(-2,3):
				if x*x+y*y<=4:
					var p=q+Vector2i(x,y)
					check(m.open(Vector2(p)),"clear radius at %s by %s"%[q,p])
	for key in Valley.POINTS:
		check(m.nav.get_id_path(home,Vector2i(Valley.POINTS[key][0])).size()>0,"legacy "+key)
	check(m.area(110)=="折枝驿" and m.area(Vector2(100,101))=="灯河镇","map names")
	check(m.area(Vector2(108,48))=="鸣铃林" and m.area(Vector2i(108,47))=="沉钟地宫","stair boundary")
	check(m.visible(Vector2(99,111),Vector2(100,101)),"open north gate sightline")
	for y in Valley.SIZE.y:
		if y<114 or y>122: check(not m.open(Vector2(79,y)),"side exit at y=%d"%y)
	for x in range(49,53):
		for y in range(121,124): check(not m.open(Vector2(x,y)),"inn wall")
	for b in Valley.ReachLand.BRIDGES:
		for y in range(b[1],b[2]+1):
			var q=Vector2i(b[0],y)
			check(m.bridges.has(q) and m.open(Vector2(q)),"bridge "+str(q))
	for q in m.water:
		if q.x>=80: check(m.open(Vector2(q))==m.bridges.has(q),"bank "+str(q))
	# Flood-fill the entire east without diagonal corner shortcuts.
	var visited={home:true}
	var frontier=[home]
	while not frontier.is_empty():
		var at=frontier.pop_back()
		for dir in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var q=at+dir
			if not visited.has(q) and m.open(Vector2(q)):
				visited[q]=true
				frontier.append(q)
	for x in range(80,m.EXTENT.x):
		for y in 132:
			var q=Vector2i(x,y)
			check(not m.open(Vector2(q)) or visited.has(q),"unreachable floor "+str(q))
	print("terrain30 · ",points.size()," eastern points, ",Valley.POINTS.size()," legacy points · ",failed," failures")
	quit(1 if failed else 0)

