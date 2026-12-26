extends SceneTree
# Run with Godot 4.5.1 --headless --path game --script <absolute path to this file>.
# No UI or network. Timings include every synchronous save in the simulated ticks.
class World extends "res://expedition.gd":
	func fresh():
		var state=super()
		state.world="573057305730573057305730"
		return state

var errors=0
var prefix="user://simulation573-"+Crypto.new().generate_random_bytes(8).hex_encode()

func check(ok,label):
	if not ok:
		errors+=1
		print("FAIL ",label)

func stats(label,values):
	var total=0
	for x in values: total+=x
	values.sort()
	var n=values.size()
	print("%s n=%d mean_us=%.1f p50=%d p95=%d p99=%d max=%d"%[label,n,float(total)/n,values[ceili(n*0.50)-1],values[ceili(n*0.95)-1],values[ceili(n*0.99)-1],values[-1]])

func run(id,count,dt):
	var g=World.new(prefix+"-"+id)
	var s=g.s
	s.begun=true
	var wealth=g.society.wealth(g)
	var shells=g.People.shell_total(s)
	if id=="battle":
		s.p.pos=g.CAMP
		check(g.meet(true,35),"live pact")
		s.skills=["fire","gale","bolt"]
		s.p.pos=Vector2(56,78)
		s.x.pos=Vector2(57,79)
		for i in 6:
			s.monsters.append(g.make_enemy("bench"+str(i),Vector2(51+i*2,78+(2 if i%2 else -2)),i%2==1,10000,i==0))
	var ticks=[]
	var saves=[]
	var normal=[]
	var spells=0
	var t0=Time.get_ticks_usec()
	for i in count:
		var seq=g.vault.seq
		var t=Time.get_ticks_usec()
		if id=="battle":
			s.p.hp=100
			s.x.hp=82
			s.energy=100
			if i%30==0 and g.spell(s.skills[spells%3]): spells+=1
		g.tick(dt,Vector2.ZERO,id=="battle")
		var duration=Time.get_ticks_usec()-t
		ticks.append(duration)
		if g.vault.seq!=seq: saves.append(duration)
		else: normal.append(duration)
		check(not g.vault.failed,"automatic write")
		if i%60==0:
			for who in g.guild.IDS:
				check(g.map.open(g.guild.actor(s,who).pos),"resident "+who)
	var wall=Time.get_ticks_usec()-t0
	if id=="battle": check(spells>0,"spells active")
	if id=="world": check(s.econ.shifts>0 and s.sea.visits>0,"economy and world active")
	check(wealth==g.society.wealth(g) and shells==g.People.shell_total(s),"ledgers")
	check(g.save(),"save "+id)
	var back=g.vault.restore()
	check(back==s,"roundtrip "+id)
	var bytes=var_to_bytes(s)
	print("%s sim_s=%.2f wall_ms=%.2f shifts=%d visits=%d spells=%d mobs=%d bytes=%d hash=%s"%[id,s.clock,wall/1000.,s.econ.shifts,s.sea.visits,spells,s.monsters.size(),bytes.size(),g.vault.digest(bytes).hex_encode()])
	stats(id+" ticks",ticks)
	stats(id+" exclude_save",normal)
	if saves: stats(id+" with_save",saves)
	return g

func probes(g):
	var backup=[]
	var nearby=[]
	var route=[]
	var visible=[]
	var p=Vector2(39,120)
	var dest=Vector2(108,20)
	for i in 50:
		var then=Time.get_ticks_usec()
		check(g.save(),"write")
		backup.append(Time.get_ticks_usec()-then)
		then=Time.get_ticks_usec()
		for j in 100: g.nearby()
		nearby.append(Time.get_ticks_usec()-then)
		then=Time.get_ticks_usec()
		for j in 1000: g.map.step_to(p,dest)
		route.append(Time.get_ticks_usec()-then)
		then=Time.get_ticks_usec()
		for j in 1000: g.map.visible(Vector2(99,111),Vector2(100,101))
		visible.append(Time.get_ticks_usec()-then)
	stats("save",backup)
	stats("nearby_x100",nearby)
	stats("step_cached_x1000",route)
	stats("visible_x1000",visible)
	check(g.vault.versions().size()==5 and g.vault.restore()==g.s,"five generations")
	var invalid=g.s.duplicate(true)
	invalid.food=NAN
	check(not g.vault.write(invalid) and g.vault.restore()==g.s,"bad save rejected")
	var old=g.s.food
	g.s.p.pos=g.DESK
	g.s.pack.append("frost")
	g.s.sample=true
	var folder=g.vault.folder
	g.vault.folder=folder+"/missing"
	check(not g.finish(false) and g.s.pack.count("frost")==1 and g.s.food==old,"storage rollback")
	g.vault.folder=folder
	check(g.finish(false) and not g.finish(false) and g.s.food==old+2,"unique reward")
	var latest=folder.path_join(g.vault.versions()[0])
	var damaged=FileAccess.get_file_as_bytes(latest)
	damaged[damaged.size()-1]^=1
	var file=FileAccess.open(latest,FileAccess.WRITE)
	file.store_buffer(damaged)
	file.close()
	var recovered=World.new(folder)
	check(recovered.vault.recovered and recovered.s.desk.count("frost")==1 and recovered.s.food==old+2 and not recovered.finish(false),"recover, no replay")

func crossings(g):
	var m=g.map
	var a=Vector2(39,107)
	var b=Vector2(39,100)
	var detour=m.step_to(a,b)
	check(not m.visible(a,b) and detour!=Vector2.ZERO,"permanent detour")
	g.s.ice[0]=1.0
	m.refresh(g.s)
	check(m.visible(a,b) and m.step_to(a,b)==Vector2.UP,"path after bridge opens")
	g.s.ice.erase(0)
	m.refresh(g.s)
	check(not m.visible(a,b) and m.step_to(a,b)==detour,"path after bridge closes")
	print("terrain_hash=",g.vault.digest(var_to_bytes([m.roads,m.walls,m.water,m.grove,m.props])).hex_encode())
	for q in m.walls:
		if m.open(Vector2(q)) or not m.open(Vector2(q+Vector2i.LEFT)) or not m.open(Vector2(q+Vector2i.RIGHT)): continue
		var start=Vector2(q)-Vector2(.66,0)
		var actor=g.body(start,100)
		g.move(actor,Vector2.RIGHT,1.20)
		print("wall=",q," start=",start," end=",actor.pos)
		check(actor.pos==start,"single-cell wall stops a 1.2-tile dash")
		return
	check(false,"single-cell wall fixture")

func _initialize():
	var maps=[]
	for i in 6:
		var t=Time.get_ticks_usec()
		var m=World.Valley.new()
		maps.append(Time.get_ticks_usec()-t)
		check(m.open(World.HOME),"home")
	stats("terrain",maps)
	run("idle",1800,1./60.)
	run("battle",1800,1./60.)
	var g=run("world",3000,.10)
	probes(g)
	crossings(g)
	print("SIM573 errors=",errors)
	quit(int(errors>0))
