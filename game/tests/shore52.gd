extends SceneTree
const W=preload("res://expedition.gd")
const Plan=preload("res://intentions.gd")
var errors=0
func check(ok,line):
	if not ok: errors+=1
	print("PASS " if ok else "FAIL ",line)

func _initialize(): call_deferred("run")
func run():
	var dir="user://shore52-"+Crypto.new().generate_random_bytes(10).hex_encode()
	DirAccess.make_dir_recursive_absolute(dir)
	var old=FileAccess.get_file_as_bytes(OS.get_cmdline_user_args()[0])
	var file=FileAccess.open(dir+"/000000000001.sav",FileAccess.WRITE)
	file.store_buffer(old)
	file.close()
	var g=W.new(dir)
	var s=g.s
	var c=s.sea
	var f=s.folk.lian
	var snap=g.People.snapshot(g,"lian")
	check(c.crew==Plan.R.ISLAND and not f.shore.has("pos") and not f.shore.has("skill"),"IDs only, one actor and spell list")
	check(snap.memory.has("港口的孩子让我带一封家书") and snap.relations.player==2 and snap.gear.charm=="lens" and "tide" in snap.skills,"5.1 identity, memories, trust, equipment and tide")
	check(g.save() and W.new(dir).s.folk.lian==f,"idempotent second load")
	var bad=s.duplicate(true)
	bad.folk.lian.shells+=1
	check(not g.vault.write(bad),"reject minted shells")
	bad=s.duplicate(true)
	bad.folk.yan.shore.steps=["bad"]
	check(not g.vault.write(bad),"reject unknown waypoint")
	f.jobs=["survey","report","sleep"]
	c.club=[1,2]
	var previous=f.duplicate(true)
	for i in 12:
		g.sea.folk.shift(g)
		g.sea.folk.meet(g,"yan","lian")
		g.sea.folk.tick(g)
	check(f==previous and not Plan.chat(g,"lian"),"island events cannot mutate a commissioned traveller")
	g=W.new(dir)
	s=g.s
	f=s.folk.xiu
	var a=f.shore
	Plan.set_route(g,"xiu","lamps","test")
	a.effort=-1
	a.wait=0.0
	g.tick(.2,Vector2.ZERO,false)
	check(a.fails==1 and a.aim=="recover" and "改道" in a.past.back(),"exhaustion causes a recorded replanning")
	for i in 200: g.tick(.1,Vector2.ZERO,false)
	check(a.effort>0 and a.visits>=2,"physically resupplied")
	g=W.new(dir+"-autonomy")
	s=g.s
	s.begun=true
	s.reach.seed=71
	var events={}
	for i in 1900:
		g.tick(.1,Vector2.ZERO,false)
		if i%10!=0: continue
		for id in s.sea.crew:
			for e in s.folk[id].mem:
				if e.key in ["offer","pact","joint","pass","teach","lesson","review","replan"] and not events.has(e.key):
					events[e.key]=id
					print(int(s.clock)," ",id," ",e.key," ",e.result)
	check(events.has("offer") and events.has("pact") and events.has("joint"),"self-initiated cooperation without player")
	check(s.sea.lessons>0 and events.has("teach") and events.has("lesson"),"shared skill taught in person")
	check(g.save() and W.new(dir+"-autonomy").s.folk==s.folk,"plans, relationships and memory survive reload")
	print("SHORE52 failures=",errors)
	quit(errors)
