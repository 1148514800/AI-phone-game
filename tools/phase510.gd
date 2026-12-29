extends SceneTree
# Controlled branches of an isolated copy. No provider and no user slot.
const W=preload("res://expedition.gd")
const Road=preload("res://waystones.gd")
var failed=0
var n=0
var page=""
var g
func _initialize(): call_deferred("run")
func play(_s): pass
func check(ok,label):
	n+=1
	if not ok: failed+=1
	print("PASS " if ok else "FAIL ",label)

func run():
	var path=OS.get_cmdline_user_args()[0]
	var dir="user://test510-"+Crypto.new().generate_random_bytes(6).hex_encode()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	check(DirAccess.copy_absolute(path,ProjectSettings.globalize_path(dir.path_join(path.get_file())))==OK,"copy")
	g=W.new(dir)
	var s=g.s
	var road=g.currents.road
	var order={"dew":1,"echo":1,"wake":0}
	for k in Road.POST:
		page="post_"+k
		var at=Road.POST[k]
		s.p.pos=at+Vector2(5,0)
		road.action(self,"stone_"+str(order[k]))
		check(not s.currents.stones.has(k),"remote denied "+k)
		s.p.pos=at
		check(g.map.open(at) and g.nearby().any(func(row):return row[0]==page),"walkable "+k)
		check(road.page(g,k)[2].size()==3,"unlocked puzzle "+k)
		for i in 3:
			if i==order[k]: continue
			road.action(self,"stone_"+str(i))
			check(not s.currents.stones.has(k),"no reward for wrong pin "+k+str(i))
		check(road.page(g,k)[1].size()==4,"progressive clue "+k)
		road.action(self,"stone_"+str(order[k]))
		check(s.currents.stones.get(k)=="local","local first "+k)
		road.action(self,"stone_swap")
		check(Road.style(s,"player")==Road.GIFT[k] and s.currents.stones.values().count("carry")==1,"switch "+k)
		road.action(self,"stone_swap")
		check(s.currents.stones[k]=="local","return "+k)
	check(g.save() and W.new(dir).s.currents.stones==s.currents.stones,"three posts survive cold load")
	for bad in [{"stones":{"dew":"carry","echo":"carry"}},{"stones":{"void":"local"}},{"habits":{"xia":["weave","fake"]}},{"habits":{"ghost":["aid"]}},{"habits":{"shi":["guard","guard","guard","guard","guard","guard","guard"]}}]:
		var snapshot=s.duplicate(true)
		snapshot.currents.merge(bad,true)
		check(not g.vault.write(snapshot) and g.vault.restore()==s,"reject invalid state "+str(bad))
	s.p.pos=Vector2(36,119)
	s.shots=[{"pos":s.p.pos+Vector2.RIGHT},{"pos":s.p.pos+Vector2.UP*6}]
	Road.sweep(g,"player",s.p)
	check(s.shots.size()==2,"one hit not a style")
	Road.sweep(g,"player",s.p)
	check(s.shots.size()==1 and s.shots[0].pos.y==113,"sweep limited to vicinity")
	s.spell_cd=1
	for i in 2: Road.resonance(g,"player",s.p)
	check(s.spell_cd==.5 and Road.style(s,"player")=="weave","recent tie, actual timer")
	s.joined=true
	s.x.hp=50
	s.x.pos=s.p.pos+Vector2.RIGHT
	s.currents.stones.wake="carry"
	Road.sweep(g,"player",s.p)
	check(s.x.get("protected_until",0)>s.clock,"shared guard")
	s.x.pos+=Vector2.RIGHT*6
	s.x.protected_until=0
	Road.sweep(g,"player",s.p)
	check(s.x.protected_until==0,"no remote guard")
	var m=g.make_enemy("wild_moth",s.p.pos+Vector2.RIGHT,true,80)
	m.warn=.6
	m.breed="moth"
	g.combat.harm(g,m,2,true,"gale")
	check(m.warn==0 and m.stagger>0,"moth wing interrupt")
	var chief=g.make_enemy("chief0",s.p.pos+Vector2.LEFT,false,500,true)
	chief.echo=.01
	g.combat.boss.update(g,chief,.02)
	check(chief.opening>2,"safe eye counter window")
	check(chief.opening==2.7,"inner counter has extra 0.7s")
	# Independent branch: an existing opening cannot be shortened.
	chief=g.make_enemy("chief0",s.p.pos+Vector2.LEFT*7,false,500,true)
	chief.echo=.01
	g.combat.boss.update(g,chief,.02)
	check(chief.opening==2,"ordinary counter outside")
	var c=s.currents
	c.strain.dew=1
	s.market.patch=3
	c.after.dew={"audit":s.clock,"won":true,"strength":1,"serial":9999,"until":s.clock+100}
	var f=c.after.dew
	g.currents.lab.tick(g)
	check(f.strength==2 and f.won and c.strain.dew==0,"local intervention turns failed audit")
	g.currents.lab.tick(g)
	check(f.strength==2,"no second grant")
	c.stones={"dew":"carry"}
	c.strain.dew=1
	f.audit=s.clock
	f.strength=1
	g.currents.lab.tick(g)
	check(not f.won and c.strain.dew==2,"carried seal leaves real risk")
	var ai=preload("res://ai.gd").new()
	var voices=[]
	for who in g.guild.IDS:
		var scene=ai.scene_facts(g,who)
		voices.append(scene["表达习惯"])
		check(voices.count(voices.back())==1,"different voice cue "+who)
	ai.free()
	print("RESULT ",n," failed=",failed)
	quit(int(failed>0))

