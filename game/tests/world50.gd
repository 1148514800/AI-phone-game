extends SceneTree
const G=preload("res://expedition.gd")
var errors=0
func verify(value,label):
	if not value:
		print("FAIL ",label)
		errors+=1

func _initialize(): call_deferred("run")

func run():
	for seed_ in [71,488,9301]:
		var path="user://sea50-"+Crypto.new().generate_random_bytes(8).hex_encode()
		var g=G.new(path)
		g.s.reach.seed=seed_
		g.s.begun=true
		var zero=g.society.wealth(g)
		var t=Time.get_ticks_msec()
		var duration=36000 if "long" in OS.get_cmdline_user_args() else 12000
		for i in duration:
			g.tick(0.1,Vector2.ZERO,false)
			if i%3000==2999:
				var s=g.s
				var c=s.sea
				print("seed=",seed_," sec=",int(round(s.clock))," visits=",c.visits," fights=",c.fights," local sales=",c.ships," relics=",c.known," taught=",c.lessons," crew=",c.name,"/",c.club," season=",g.sea.Folk.WEATHER[g.sea.Folk.weather(s)]," jobs=",c.crew.map(func(id):return s.folk[id].shore.job)," core commissions=",s.saga.completed," economy shifts=",s.econ.shifts," stock=",s.camp_stock," wealth=",g.society.wealth(g))
				verify(g.save(),"write")
				g=G.new(path)
				verify(g.s.sea==c and g.s.clock==s.clock,"reload")
				verify(zero==g.society.wealth(g),"closed ledger")
				verify(g.People.shell_total(g.s)==c.shell_total,"shell ledger")
				for id in c.crew: verify(g.map.open(g.s.folk[id].actor.pos),"navigable resident")
		var c=g.s.sea
		verify(c.visits>100 and c.ships>0 and c.known.size()>=2 and c.club.size()>1,"social results")
		verify(c.journal.size()<=32 and c.crew.all(func(id):return g.s.folk[id].mem.size()<=32 and g.s.folk[id].shore.visits>5),"bounded memory")
		for id in g.People.R.ISLAND:
			var f=g.s.folk[id]
			print("actor=",id," trips=",f.trips," skills=",f.study.skills," gear=",f.study.gear," guild=",g.society.org(g,id).get("name","")," deliveries=",g.s.society.trips[id]," xp=",f.xp," pos=",f.actor.pos," jobs=",f.jobs)
		print("seed=",seed_," elapsed_ms=",Time.get_ticks_msec()-t," careers ",c.crew.map(func(id):var f=g.s.folk[id];return [f.shore.job,f.shore.plans,f.shore.uses,f.shore.fails,f.shells,f.shore.offers])," homes ",c.homes.map(func(h):return h.work))
	print("WORLD50 failures=",errors)
	quit(int(errors>0))
