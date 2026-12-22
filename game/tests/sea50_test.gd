extends SceneTree
var errors=0
var app
var g
func ok(x,line):
	if not x: errors+=1
	print("PASS " if x else "FAIL ",line)

func choose(site,cmd):
	g.s.p.pos=g.sea.Coast.at(site)
	app.show_page("sea_"+site)
	app.action("sea_"+cmd)

func _initialize(): call_deferred("run")
func run():
	app=load("res://main.tscn").instantiate()
	app.snapshot_path="user://sail-test-"+Crypto.new().generate_random_bytes(8).hex_encode()
	root.add_child(app)
	app.action("begin")
	g=app.g
	var s=g.s
	var c=s.sea
	var total=g.society.wealth(g)
	for k in g.sea.Coast.SITES:
		ok(g.map.nav.get_id_path(Vector2i(g.HOME),Vector2i(g.sea.Coast.at(k))).size()>0,"walk "+k)
	app.show_page("sea_ship")
	app.action("sea_board")
	ok(s.p.pos==g.HOME,"no remote boarding")
	choose("ship","board")
	g.tick(0.04,Vector2.ZERO,false)
	ok(c.spawn and g.target()[1]==Vector2(156,114),"landing and tracking")
	choose("loom","begin")
	choose("pool","salt")
	choose("pool","salt")
	ok(c.stage==2 and c.salt==2,"cooldown")
	choose("loom","learn")
	s.p.pos=g.sea.Coast.at("first")
	g.sea.cast(g)
	s.clock+=23.0
	g.sea.tick(g)
	ok(c.stage==3,"expired lamps reset")
	g.sea.cast(g)
	s.clock+=5.0
	s.p.pos=g.sea.Coast.at("second")
	g.sea.cast(g)
	ok(c.stage==5,"light both")
	choose("sail","school")
	ok(c.ending=="","guard blocks verdict")
	g.combat.harm(g,g.by_id("reef_mother"),1200)
	choose("sail","school")
	choose("loom","award")
	choose("loom","award")
	ok(c.stage==7 and c.wear and c.cape and c.ending=="school","school verdict and cape")
	for i in 26: g.sea.folk.shift(g)
	ok(c.pupils==12 and s.market.medicine>=1,"school diffusion")
	app.show_page("sea_codex")
	app.action("sea_bind")
	ok(not s.done.has("sea_codex"),"no incomplete volume")
	c.archive=true
	c.known={"空心灯芯":0,"双潮刻度":1,"盐封织谱":3}
	app.action("sea_bind")
	ok(s.done.has("sea_codex"),"bind island research")
	s.clock+=12.0
	g.sea.cast(g)
	ok(is_equal_approx(c.tide-s.clock,3.0),"codex cooldown")
	var credits=s.reach.credit
	choose("trade","sell")
	ok(c.salt==0 and s.reach.credit>credits and total==g.society.wealth(g),"trade conserves currency")
	g.council.sea_window=[s.clock,s.clock,s.clock,s.clock]
	c.news_at=-500.0
	ok(not g.council.budget(g,"shi",1) and g.council.budget(g,"shi",5),"urgent capacity")
	g.council.sea_window.append_array([s.clock,s.clock])
	ok(not g.council.budget(g,"shi",5),"hard cap")
	ok(g.save(),"save")
	var old=s.duplicate(true)
	old.erase("sea")
	old.navigation="auto"
	old.monsters=old.monsters.filter(func(m):return not m.id.begins_with("reef_"))
	ok(g.vault.write(old),"write legacy")
	var h=load("res://expedition.gd").new(g.vault.folder)
	ok(h.s.world==s.world and h.s.sea.stage==0 and h.s.p.pos==s.p.pos,"migrate legacy fields")
	app.queue_free()
	await process_frame
	print("SEA50 failures=",errors)
	quit(int(errors>0))
