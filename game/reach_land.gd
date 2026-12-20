extends RefCounted
# Static geometry only. Install once, after the original valley has consumed its
# decoration seed. None of the old forks can shortcut across the eastern edge.
const EAST=80
const FOREST=100
const RUIN=48
const ROUTES=[
	# A saddle behind the inn, then the south bank of Lantern River.
	[3,[[56,119],[61,119],[68,116],[71,116],[78,118],[92,118],[100,119],[112,118],[121,119],[126,118]]],
	[3,[[88,118],[88,111],[99,111],[100,101]]],
	[3,[[99,111],[109,111],[121,109],[121,119]]],
	[3,[[99,111],[100,119],[102,123],[112,123],[112,118],[110,117],[110,111]]],
	# Three rope bridges. A short footpath behind the apiary leads to a hollow.
	[3,[[100,101],[101,95],[99,90],[102,85],[100,80],[94,76],[94,68],[91,59]]],
	[3,[[99,90],[92,88],[87,81],[94,76]]],
	[3,[[100,80],[110,82],[114,87],[121,82],[118,75],[119,69],[120,66],[117,62],[120,58]]],
	[3,[[99,90],[107,89],[114,87]]],
	[3,[[110,82],[110,71],[106,65],[100,62],[91,59]]],
	[3,[[120,66],[114,65],[106,65],[108,57],[108,50]]],
	[2,[[120,58],[114,57],[108,57],[100,62]]],
	[1,[[120,58],[124,60],[128,60]]],
	# The stair and the upper two loops of the cistern.
	[2,[[108,50],[108,42],[108,35],[96,33],[91,31],[91,24],[87,18],[87,12]]],
	[2,[[108,35],[118,35],[124,32],[124,22],[129,17],[129,11]]],
	[2,[[91,31],[98,27],[108,20],[117,27],[124,32]]],
	[2,[[108,35],[108,20],[108,15],[108,11]]],
	[2,[[87,12],[97,12],[108,15],[119,12],[129,11]]]
]
# Rectangular basins clipped at the corners. Half extents in tiles.
const BASINS=[
	[71,116,5,4],[99,114,15,12],[89,115,6,9],[120,114,9,10],
	[99,90,6,4],[87,81,4,4],[100,80,5,4],[121,82,5,5],[118,75,4,3],
	[91,59,5,4],[106,65,6,4],[120,58,5,4],[128,60,3,3],
	[108,42,5,3],[91,31,8,5],[124,32,8,5],[108,18,9,7],[87,12,5,5],[129,11,5,5]
]
const HOUSES=[
	# door centre, base y, model
	[89,108,1],[95,108,2],[103,108,0],[108,108,1],[114,108,2],[121,106,0],[126,110,1],
	[96,122,2],[106,122,1],[117,122,2],[125,123,0]
]
const BRIDGES=[
	# x, upper bank, bottom bank, number of tiles
	[88,114,115,3],[100,114,115,5],[110,114,115,3],[121,114,115,3],
	[94,70,73,3],[110,74,77,3],[119,69,72,5]
]
var cleared={}
var rng=RandomNumberGenerator.new()

func install(m):
	rng.seed=321918
	for line in ROUTES:
		var trail=line[1]
		for i in range(1,trail.size()):
			var a=Vector2(trail[i-1][0],trail[i-1][1])
			var b=Vector2(trail[i][0],trail[i][1])
			for k in ceili(a.distance_to(b)*2)+1:
				var q=Vector2i(a.move_toward(b,k*0.5).round())
				_carve(m,q,line[0])
	for x in range(47,57):
		_carve(m,Vector2i(x,120 if x<53 else 119),1 if x<54 else 2)
	for spec in BASINS:
		for x in range(-spec[2],spec[2]+1):
			for y in range(-spec[3],spec[3]+1):
				if abs(x)+abs(y)<=spec[2]+spec[3]-2:
					cleared[Vector2i(spec[0]+x,spec[1]+y)]=true
	# Clear the existing valley's decorative overdraw and the short east spur.
	m.props=m.props.filter(func(a): return a[0].x<EAST and not (a[1]=="Nature" and a[0].x>=54 and cleared.has(Vector2i(a[0]))))
	for q in cleared:
		if q.x<EAST and q.x>=54:
			m.walls.erase(q)
			m.grove.erase(q)
	_water(m)
	for y in range(-11,145):
		for x in range(EAST,162):
			var q=Vector2i(x,y)
			if cleared.has(q) and (not m.water.has(q) or m.bridges.has(q)):
				m.walls.erase(q)
				m.grove.erase(q)
			else:
				m.walls[q]=true
				if m.water.has(q) or y<RUIN: m.grove.erase(q)
				else:
					m.grove[q]=true
					if (x%2==0 and y%2==0) or rng.randf()<0.07: _canopy(m,q)
	_town(m)
	cleared.clear()

func _carve(m,q,width):
	for dx in range(-width,width+1):
		for dy in range(-width,width+1):
			var at=q+Vector2i(dx,dy)
			if at.x<54 and m.walls.has(at): continue
			var d=dx*dx+dy*dy
			if d>width*width+1: continue
			cleared[at]=true
			if d<=2 and (width>1 or d==0 or q.y>=119): m.roads[at]=true

func _water(m):
	# Canal stops at a lock near the west approach. In the forest a waterfall
	# feeds a lower channel, allowing a third crossing by the mill.
	for x in range(82,136):
		for y in range(114,116): m.water[Vector2i(x,y)]=true
		var top=70 if x<103 else (74 if x<115 else 69)
		for y in range(top,top+4): m.water[Vector2i(x,y)]=true
		if x in [103,104,105,114,115]:
			for y in range(70,77): m.water[Vector2i(x,y)]=true
	for x in range(-5,6):
		for y in range(-3,4):
			if x*x+3*y*y<29: m.water[Vector2i(91+x,53+y)]=true
	for bridge in BRIDGES:
		var half=bridge[3]>>1
		for x in range(bridge[0]-half,bridge[0]+half+1):
			for y in range(bridge[1],bridge[2]+1): m.bridges[Vector2i(x,y)]=true

func _canopy(m,q):
	var r=rng.randf()
	if q.y>=FOREST:
		m.prop(q.x,q.y,"Nature",12 if r<0.5 else 16,2,4,3)
	elif r<0.11:
		m.prop(q.x,q.y,"Nature",16,5,4,3)
	else:
		m.prop(q.x,q.y,"Nature",0 if r<0.79 else 4,2,4,3)

func _town(m):
	for house in HOUSES:
		var x=house[0]
		var y=house[1]
		var type=house[2]
		if type==0: m.prop(x,y,"House",25,7,4,5)
		elif type==1: m.prop(x,y,"House",25,14,4,5)
		else: m.prop(x,y,"House",0,0,4,3)
		for i in range(-2,2):
			for j in range(-2,1):
				var q=Vector2i(x+i,y+j)
				m.grove.erase(q)
				m.walls[q]=true
				m.roads.erase(q)
	for p in [[86,109],[97,108],[106,107],[117,108],[125,119],[92,123],[110,124],[122,124]]:
		m.prop(p[0],p[1],"Nature",12,2,4,3)
	for p in [[86,116],[89,116],[92,117],[106,110],[114,117],[116,117],[107,124],[124,111]]:
		m.prop(p[0],p[1],"House",16,15,1,1)
