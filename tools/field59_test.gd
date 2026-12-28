extends SceneTree
# Controlled combat fixtures; cast, missile travel, saves and outcomes use production code.
const W=preload("res://expedition.gd")
var failed=0
var checks=0
func check(ok,label):
	checks+=1
	if not ok:
		print("FAIL ",label)
		failed+=1

func _initialize(): call_deferred("run")

func step(g,duration):
	for n in roundi(duration*60):
		g.s.clock+=1.0/60
		g.s.p.cast=maxf(0,g.s.p.cast-1.0/60)
		g.combat.tick(g,1.0/60)

func run():
	var path=OS.get_cmdline_user_args()[0]
	var dir="user://test59-"+Crypto.new().generate_random_bytes(6).hex_encode()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	check(DirAccess.copy_absolute(path,ProjectSettings.globalize_path(dir.path_join(path.get_file())))==OK,"copy")
	var g=W.new(dir)
	var lab=g.currents.lab
	var s=g.s
	var origin=s.duplicate(true)
	for k in lab.KEYS:
		s=g.s
		s.p.pos=Vector2(36,119)
		s.monsters=[g.make_enemy("dummy",Vector2(37,119),false,5000)]
		for magic in lab.PAIR[k]:
			g.study.learn(g,"player",magic)
		var a=lab.note(s,"player",k)
		for r in 7:
			# Reset only the arena between attempts.
			s.monsters[0].pos=Vector2(37,119)
			s.energy=100
			for i in 2:
				var magic=lab.PAIR[k][i]
				var hp=s.monsters[0].hp
				if k=="echo" and i==1 and r==6: s.shots=[{"pos":s.p.pos-Vector2(4,0)},{"pos":s.p.pos+Vector2(9,0)}]
				check(g.combat.cast(g,magic),"cast "+magic)
				step(g,6 if r==0 and i==0 else 1.7)
				check(s.monsters[0].hp<hp,"impact "+magic)
			if r==0: check(a.miss==1 and a.proof==0,"overdue "+k)
			if r==1: check(a.seen==1 and not lab.level(a),"hypothesis "+k)
			if r==3:
				check(lab.level(a)==1,"first mastery "+k)
				check(lab.share(g,"player","shi",k) and not lab.share(g,"player","shi",k),"one lesson")
				check(lab.level(lab.note(s,"shi",k))==0,"no free mastery")
				lab.observe(g,"player",k,"controlled second observation")
		check(lab.level(a)==2 and a.used==4,"advanced "+k)
		if k=="wake": print("PROOF energy ",s.energy)
		if k=="wake": check(s.energy==116+8*int(s.reach.book)-g.combat.cost(g,"fire")-g.combat.cost(g,"bolt"),"energy")
		if k=="echo": check(s.shots.size()==1,"intercept")
		if k=="dew": check(s.p.get("protected_until",0)>s.clock,"protection")
		print("PROOF ",k," ",JSON.stringify(a))
		s.shots.clear()
		s.monsters=origin.monsters.duplicate(true)
		check(g.save() and g.vault.restore()==s,"save "+k)
		g=W.new(dir)
		lab=g.currents.lab
		check(g.s==s,"reopen "+k)
	for k in lab.KEYS:
		var bad=g.s.duplicate(true)
		bad.currents.lab.player[k].proof=-1
		check(not g.vault.write(bad) and g.vault.restore()==g.s,"corrupt "+k)
	var f=g.s.folk.shi
	var actor=g.guild.actor(g.s,"shi")
	f.bag.append("tide")
	actor.hp=35
	actor.hurt=0
	var count=f.bag.count("tide")
	lab.tick(g)
	lab.tick(g)
	check(actor.hp==47 and f.bag.count("tide")==count-1,"real ore, no double use")
	print("RESULT ",checks," failed=",failed)
	quit(int(failed!=0))
