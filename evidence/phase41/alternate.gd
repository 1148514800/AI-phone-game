extends SceneTree
# Targeted alternate-ending fixture. The test positions the player at
# each object. There are no movement, AI, or natural journey claims here.
var checks=0
var failed=0
var app

func check(b,label):
	checks+=1
	if not b: failed+=1
	print("PASS " if b else "FAIL ",label)

func _initialize():
	call_deferred("run")

func run():
	app=load("res://main.tscn").instantiate()
	app.snapshot_path="user://ending41-"+Crypto.new().generate_random_bytes(8).hex_encode()
	root.add_child(app)
	app.action("begin")
	var g=app.g
	var s=g.s
	var total=g.society.wealth(g)
	for item in [["tree","hire"],["mirror","wash"],["choir","song"],["lamp","song"]]:
		var key=item[0]
		s.p.pos=g.echo.at(g,key)
		g.interact("echo_"+key)
		check(app.page=="echo_"+key,"Available "+key)
		app.action(item[1]+"_"+key)
		check(app.page=="" and key in s.echo.solved,"Alternate "+key)
	check(not g.by_id("nightglass") and s.water==2 and s.reach.credit==1 and total==g.society.wealth(g),"No enemy, actual payments")
	app.action("rumors")
	app.action("letter_road")
	check(s.echo.ending=="road" and g.save(),"Entrust letter to merchants")
	app.action("rumors")
	app.action("letter_song")
	check(s.echo.ending=="road","Choice is final")
	app.action("close")
	for key in g.echo.pos:
		s.water=1
		s.p.pos=g.echo.at(g,key)
		g.interact("echo_"+key)
		app.action("refill_"+key)
		check(s.water==3 and s.reach.credit==1,"Water restored at "+key)
	var copy=g.vault.restore()
	check(copy.echo==s.echo and copy.society==s.society and copy.water==3,"Letter and trade effects restored")
	app.queue_free()
	await process_frame
	print("ALTERNATE checks=",checks," failed=",failed)
	quit(int(failed>0))
