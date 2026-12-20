extends SceneTree
# Exercise the same touch targets used by players, not merely the route math.
var app
var g
var check_count=0
var failed=0
var capture=false
var graphic=false
var atlas

func _initialize():
	call_deferred("run")

func expect(value,label):
	if not value:
		failed+=1
		print("FAIL ",label)
	else:
		check_count+=1
		print("PASS ",label)

func frame():
	await process_frame
	await process_frame
	await process_frame

func tap(id):
	if not graphic:
		app.action(id)
		return
	for obj in app.hud.hits:
		if obj[1]!=id: continue
		for down in [true,false]:
			var event=InputEventScreenTouch.new()
			event.position=obj[0].get_center()
			event.index=1
			event.pressed=down
			root.push_input(event,true)
		await frame()
		return
	expect(false,"missing touch "+id)

func image(name_):
	if not graphic: return
	await frame()
	expect(app.page=="map" and not atlas.path.is_empty(),name_+" visible & routed")
	var legal=atlas.path.all(func(q):return g.map.open(Vector2(q)))
	var end=Vector2i(g.target()[1].round())
	expect(legal and atlas.path[0]==Vector2i(g.s.p.pos.round()) and atlas.path.back()==end,name_+" endpoints and terrain")
	var start=atlas.start_label
	var finish=atlas.dest_label
	expect(start.has_area() and finish.has_area() and not start.intersects(finish) and atlas.field.encloses(start) and atlas.field.encloses(finish),name_+" legible labels")
	expect(atlas.roadmap.all(func(v):return atlas.field.has_point(v)),name_+" route fits")
	var ok=true
	for hit in app.hud.hits:
		if hit[0].size.y<54 or not app.get_viewport_rect().encloses(hit[0]): ok=false
	expect(ok,name_+" touch size")
	if not capture: return
	await RenderingServer.frame_post_draw
	var dir=ProjectSettings.globalize_path("res://../evidence/phase231/atlas/")
	DirAccess.make_dir_recursive_absolute(dir)
	var file=dir+name_+"-"+str(root.size.x)+".png"
	root.get_texture().get_image().save_png(file)
	print("snapshot ",name_," ",root.size)

func run():
	app=load("res://main.tscn").instantiate()
	app.snapshot_path="user://atlas-"+Crypto.new().generate_random_bytes(8).hex_encode()
	root.add_child(app)
	g=app.g
	atlas=app.atlas
	graphic=DisplayServer.get_name()!="headless"
	capture=graphic and "capture" in OS.get_cmdline_user_args()
	app.action("begin")
	await frame()
	await tap("map")
	expect(app.page=="map" and atlas.kind(g)=="story","new journey points to story")
	await image("01-intro")
	await tap("atlas_orders")
	expect(app.page=="quests","empty commission opens guild orders")
	await tap("quest_herb")
	await tap("map")
	expect(atlas.kind(g)=="quest" and g.target()[1]==g.guild.PLOT,"real herb order selected")
	await image("02-order")
	await tap("atlas_mi")
	expect(g.s.market.track=="mi" and atlas.kind(g)=="person" and g.target()[1]==g.guild.actor(g.s,"mi").pos,"track Mi")
	await image("03-person")
	g.s.folk.mi.actor.pos=Vector2(44,53)
	expect(g.target()[1]==Vector2(44,53),"goal follows traveller")
	await tap("atlas_story")
	expect(atlas.kind(g)=="story" and g.s.market.commission=="herb","back to story retains contract")
	await tap("atlas_quest")
	expect(g.vault.restore().navigation=="quest","selection persisted")
	await tap("atlas_shi")
	await tap("atlas_clear")
	expect(g.s.market.track=="" and atlas.kind(g)=="quest","clear tracking restores pending goal")
	g.s.market.pocket.append("herb")
	expect(g.target()[1]==g.DESK,"harvest changes objective")
	g.s.market.commission=""
	g.s.p.pos=Vector2(28,92)
	g.s.done.storm=true
	g.s.folk.wu.actor.pos=Vector2(20,22)
	g.s.folk.shi.actor.pos=Vector2(20,95)
	await image("04-route")
	await tap("atlas_zoom")
	await image("05-overview")
	g.s.sample=true
	g.s.paid=true
	g.s.desk=["frost"]
	g.s.upgrade="water"
	g.s.p.pos=g.DESK
	expect(g.bounty(),"accept bounty at desk")
	await frame()
	await tap("atlas_story")
	expect(g.target()[1]==g.Valley.POINTS.garden_gate[0] and atlas.kind(g)=="story","unresolved chapter reachable during bounty")
	await image("06-valley")
	await tap("atlas_hunt")
	expect(g.target()[1]==g.by_id(g.s.hunt_target).pos,"bounty tracking reselected")
	await image("07-hunt")
	g.s.market.team="shi"
	g.s.market.track="shi"
	g.s.market.commission="map"
	await frame()
	await tap("atlas_team")
	expect(atlas.kind(g)=="team" and g.target()==g.guild.goal(g),"follow team while carrying a commission")
	await image("08-team")
	await tap("atlas_quest")
	expect(atlas.kind(g)=="quest" and g.s.market.team=="shi" and g.target()[1]==g.Valley.POINTS.pipe[0],"display order without leaving the party")
	await tap("atlas_hunt")
	g.s.market.team=""
	g.s.market.commission=""
	g.s.hunt_state="won"
	expect(g.target()[1]==g.DESK,"defeated bounty returns to desk")
	var saved=g.vault.folder
	g.vault.folder+="/missing"
	await tap("atlas_shi")
	expect(g.s.navigation=="hunt" and g.s.market.track=="","failed save restores previous goal")
	g.vault.folder=saved
	await tap("close")
	expect(app.page=="","leave map")
	atlas.field=Rect2(56,42,630,636)
	var route_start=Vector2(39,108)
	var route_end=Vector2(39,98)
	atlas.position_map(g,route_start,route_end)
	var across_planks=atlas.last_walk
	expect(atlas.path.any(func(pt):return g.map.bridges.has(pt)),"ford closed uses accessible bridge")
	g.s.ice[0]=8.0
	g.map.refresh(g.s)
	atlas.position_map(g,route_start,route_end)
	expect(atlas.last_walk<across_planks and atlas.path.any(func(pt):return g.map.spans.has(pt)),"ice bridge immediately shortens route")
	g.s.ice.clear()
	g.map.refresh(g.s)
	atlas.position_map(g,route_start,route_end)
	expect(atlas.last_walk==across_planks,"melted ice excluded from route")
	app.queue_free()
	await process_frame
	print("PASS Atlas navigation " if failed==0 else "FAIL Atlas navigation ",check_count," passed ",failed," failed, graphics=",graphic)
	quit(0 if failed==0 else 1)
