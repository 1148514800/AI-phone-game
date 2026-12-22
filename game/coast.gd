extends RefCounted
# The sandbars share the valley navigation graph. Only the planks and islands
# interrupt the open sea. Never consume the legacy terrain RNG.
const SITES={
	"ship":[Vector2(40,124),"南渡船"],
	"port":[Vector2(150,118),"白帆渡"],
	"loom":[Vector2(156,114),"祭织屋"],
	"pool":[Vector2(169,117),"月盐田"],
	"first":[Vector2(166,104),"南灯龛"],
	"second":[Vector2(166,94),"北灯龛"],
	"sail":[Vector2(185,91),"潮织天仪"],
	"well":[Vector2(155,120),"米汤摊"],
	"trade":[Vector2(126,119),"盐栈"],
	"cache":[Vector2(186,115),"海底书房"]}
const LAND=[[152,117,10,7],[168,116,9,6],[166,104,6,4],[166,93,7,6],[183,91,10,7],[186,115,6,5]]
const PATHS=[[128,118,150,118],[150,118,156,114],[156,114,169,117],[169,117,186,115],[166,116,166,94],[166,94,185,91],[185,91,186,115]]

static func install(m):
	m.props=m.props.filter(func(p):return p[0].x<132 and not (p[1]=="Nature" and p[0].x>=128 and p[0].y>=116 and p[0].y<=121))
	for y in m.EXTENT.y:
		for x in range(132,m.EXTENT.x):
			var q=Vector2i(x,y)
			m.walls[q]=true
			m.water[q]=true
			m.grove.erase(q)
			for a in LAND:
				var d=Vector2(float(x-a[0])/a[2],float(y-a[1])/a[3])
				if d.length_squared()<1.0+0.1*sin(x*3+y*1.3):
					m.water.erase(q)
					m.walls.erase(q)
					break
	for a in PATHS:
		var p=Vector2(a[0],a[1])
		var dest=Vector2(a[2],a[3])
		for i in ceili(p.distance_to(dest)*2)+1:
			var c=Vector2i(p.move_toward(dest,i*0.5).round())
			for dx in range(-1,2):
				for dy in range(-1,2):
					var q=c+Vector2i(dx,dy)
					m.walls.erase(q)
					m.grove.erase(q)
					m.roads[q]=true
					if m.water.has(q): m.bridges[q]=true
	for a in [[150,114],[156,112],[160,118],[170,114],[187,89],[183,114]]:
		for x in range(-1,2):
			var q=Vector2i(a[0]+x,a[1])
			m.walls[q]=true
			m.roads.erase(q)

static func at(id):
	return SITES[id][0]

static func name_of(pos):
	if pos.y<101: return "潮织遗庭"
	if pos.x>177: return "沉书礁"
	if pos.x>161: return "月盐浅洲"
	if pos.x<143: return "灯河栈桥"
	return "白帆渡"
