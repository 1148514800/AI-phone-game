extends "res://tests/agent53.gd"

func run():
	var g=fixture()
	var s=g.s
	check(g.save(),"old world roundtrip")
	var bad=s.duplicate(true)
	bad.p.cd=NAN
	check(not g.vault.write(bad),"invalid player cooldown blocked")
	bad=s.duplicate(true)
	bad.monsters[0].aim=Vector2(INF,1)
	check(not g.vault.write(bad),"invalid rush vector blocked")
	bad=s.duplicate(true)
	bad.wild.trails.chime.wet=true
	check(not g.vault.write(bad),"wrong trail water rejected")
	var file=FileAccess.open(g.vault.folder.path_join("manual.sav"),FileAccess.WRITE)
	file.store_string("unrelated")
	file.close()
	for i in 7: g.save()
	check(FileAccess.file_exists(g.vault.folder.path_join("manual.sav")) and not "manual.sav" in g.vault.versions(),"never rotate unrelated saves")
	var m=g.make_enemy("wild_chime",s.p.pos,true,465)
	m.merge({"wild":"chime","mark":m.pos,"next_wave":s.clock,"pulse":0.0,"surge":false})
	s.monsters.append(m)
	s.wild.trails.chime.step=3
	g.wild.wave(g,m,.016)
	check(m.pulse>0,"telegraph before damage")
	var before=s.p.hp
	g.combat.harm(g,m,340,true,"gale")
	g.combat.harm(g,m,150,true,"finish")
	check(m.hp>0 and m.hp*2>=m.max_hp and m.hp<m.max_hp,"burst cannot skip phases")
	check(s.p.hp==before,"no instant pulse damage")
	check(g.save(),"save mid encounter")
	var loaded=W.new(g.vault.folder)
	check(loaded.by_id(m.id)!=null and loaded.by_id(m.id).hp==m.hp,"encounter restored")
	var topic=[{"旅人":"为什么？"},{"旅人":"最近怎么样？"}]
	s.wild.notes.xiu={"foam":1}
	var reply=g.wild.recollect(g,"xiu","你见过蓝沙脚印，有什么发现？")
	check(not "沉船肋骨" in reply and not "退潮术" in reply,"first clue cannot reveal later solution")
	print("RC57 failures=",errors)
	quit(int(errors>0))
