extends SceneTree
const World=preload("res://expedition.gd")
var errors=0

func check(ok,label):
	if not ok: errors+=1
	print("PASS " if ok else "FAIL ",label)

func _initialize(): call_deferred("run")

func run():
	var dir="user://roster51-"+Crypto.new().generate_random_bytes(12).hex_encode()
	var args=OS.get_cmdline_user_args()
	var g=World.new(dir)
	var s=g.s
	var ids=g.guild.IDS
	check(s.folk.size()==ids.size() and ids.all(func(id):return g.People.snapshot(g,id).name==g.guild.tag(id)),"registry size "+str(ids.size()))
	if "added" in args:
		var person=ids.back()
		check(person=="rei" and g.society.wealth(g)==2622,"extra traveller without new currency")
		s.folk[person].at=0.0
		check(g.People.act(g,person,"plan","survey","我要去北门。"),"extra traveller accepts validated plan")
		for i in 1500:
			g.tick(0.1,Vector2.ZERO,false)
			if "survey" in s.folk[person].known: break
		check("survey" in s.folk[person].known and g.save() and World.new(dir).s.folk[person].mem==s.folk[person].mem,"extra traveller walked, surveyed and reloaded")
		quit(errors)
		return
	check(not g.People.act(g,"home00","plan","survey") and not g.People.act(g,"nobody","plan","forage"),"residents and unknown IDs cannot request plans")
	g.sea.folk.shift(g)
	check(g.People.snapshot(g,"home00").memory.size()==1 and not g.People.act(g,"home00","work"),"household work deduplicated")
	var bad=s.duplicate(true)
	bad.folk.erase("wan")
	check(not g.vault.write(bad),"incomplete registered save rejected")
	var ai=preload("res://ai.gd").new()
	root.add_child(ai)
	ai.start_pool()
	if not ai.configure("http://127.0.0.1:18152","mountain-local"): quit(2);return
	while ai.source=="checking": await process_frame
	check(ai.roster.size()==ids.size() and ai.mode=="mock","loopback Mock roster")
	for who in g.People.R.ISLAND:
		print("ask ",who," ",ai.pool.ask(ai,g,who,"你准备去哪？"))
	check(ai.flights().size()==2 and ai.pool.queue.size()==2,"two in flight, two queued")
	var until=Time.get_ticks_msec()+9000
	while (ai.flights() or ai.pool.queue) and Time.get_ticks_msec()<until:
		ai.pool.poll(ai,g)
		await process_frame
	check(g.People.R.ISLAND.all(func(who):return s.folk[who].dialog.size()==1),"one response per islander")
	var h=World.new(dir)
	check(h.s.world==s.world and h.s.folk.lian.dialog==s.folk.lian.dialog,"dialogue committed")
	check(ai.pool.ask(ai,g,"lian","还记得吗？")=="sent","new request")
	await create_timer(.55).timeout
	ai.pool.poll(ai,h)
	check(not ai.flights() and h.s.folk.lian.dialog.size()==1,"late reply rejected after reload")
	ai.invalidate()
	ai.queue_free()
	print("ROSTER tests failures=",errors)
	quit(errors)
