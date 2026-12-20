extends SceneTree
# Visits actual sites. No teleports, invented inventory, invulnerability or enemy overrides.
const World=preload("res://expedition.gd")
var g
var minimum=100
var low=100
var spent=0
var gathered=0
var last=3
var empty=0
var peak=0
var casts=0
var shortage=0
var total=0.0
var failed=false
var spot=""
var stock=false

func step(dt,dir,attack=false):
	var s=g.s
	g.tick(dt,dir,attack)
	minimum=mini(minimum,s.p.hp)
	low=minf(low,s.energy)
	if s.food<last: spent+=last-s.food
	if s.food>last: gathered+=s.food-last
	last=s.food
	if s.food==0: empty+=1
	if s.energy<16: shortage+=1
	peak=maxi(peak,s.food)
	total+=dt
	if s.events.any(func(e):return e.id=="return"): failed=true

func stand(sec):
	for i in roundi(sec*50): step(0.02,Vector2.ZERO,true)

func walk(to):
	for i in 3500:
		var s=g.s
		if failed or g.near(to,0.78): return
		var danger=g.enemy(s.p.pos,6)
		if danger!=null and not danger.get("elite",false) and s.energy>=50 and s.spell_cd<=0 and g.spell("fire"): casts+=1
		if s.p.hp<=54 and s.food and s.meal_cd<=0: g.eat()
		step(.02,g.map.step_to(s.p.pos,to),g.enemy(s.p.pos,2.1)!=null)
	failed=true

func site(key):
	if failed: return
	spot=key
	walk(g.Valley.POINTS[key][0])
	if not failed: g.interact(key)
	print("VISIT ",key," t=",snapped(g.s.clock,.1)," hp=",g.s.p.hp," food=",g.s.food," energy=",roundi(g.s.energy)," xia=",g.s.x.hp)

func tour(prep):
	g=World.new("user://field-trip-"+Crypto.new().generate_random_bytes(9).hex_encode())
	var s=g.s
	minimum=100
	low=100
	spent=0
	gathered=0
	last=s.food
	empty=0
	peak=0
	casts=0
	shortage=0
	total=0
	failed=false
	walk(g.CAMP)
	g.meet(true,35)
	walk(Vector2(39,107))
	g.cast(false)
	stand(.4)
	g.cast(true)
	site("storm")
	if prep: site("cache")
	else: walk(g.Valley.POINTS.cache[0])
	site("wind")
	site("pipe")
	walk(g.Valley.POINTS.valve[0])
	stand(7)
	if not s.done.has("valve"): failed=true
	walk(Vector2(54,67))
	if prep: site("camp")
	else: walk(g.Valley.POINTS.camp[0])
	site("note")
	walk(Vector2(30,36))
	g.cast(false)
	stand(.4)
	g.cast(true)
	walk(Vector2(30,30))
	site("frost")
	if not failed: g.sample()
	walk(Vector2(50,39))
	walk(Vector2(54,76))
	walk(g.DESK)
	stand(4)
	var ok=not failed and g.finish(true)
	print("TOUR ",JSON.stringify({"prepared":prep,"finish":ok,"last_site":spot,"seconds":snapped(total,.1),"meals_spent":spent,"gathered":gathered,"lowest_hp":minimum,"lowest_energy":roundi(low),"before_reward":last,"empty_seconds":empty*.02,"below_dodge_seconds":shortage*.02,"fireballs":casts,"peak_food":peak}))
	return ok

func _init():
	var first=tour(false)
	var ok=tour(true) and first
	print("PASS long route with supply stops" if ok else "FAIL long route")
	quit(0 if ok else 1)
