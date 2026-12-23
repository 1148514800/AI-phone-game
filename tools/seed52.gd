extends SceneTree
# Run against a clean 5.1 checkout to make an island test journey.
func _initialize():
	var args=OS.get_cmdline_user_args()
	var folder="user://harbor-"+Crypto.new().generate_random_bytes(8).hex_encode()
	var g=preload("res://expedition.gd").new(folder)
	var s=g.s
	s.reach.seed=71
	s.begun=true
	s.p.pos=Vector2(151,118)
	g.sea.tick(g)
	s.sea.stage=7
	s.sea.cape=true
	s.sea.ending="school"
	s.sea.wear=true
	s.sea.salt=1
	for k in ["sea_promise","sea_spell","sea_verdict","sea_cloak"]: s.done[k]=true
	for i in 4:
		var id=["xiu","lian","yan","wan"][i]
		var f=s.folk[id]
		f.actor.pos=[Vector2(150,116),Vector2(153,118),Vector2(156,114),Vector2(154,120)][i]
		f.rations=2
		f.at=175.0+45.0*i
		var row=s.sea.crew[i]
		row.pos=f.actor.pos
		row.wait=10.0+i*2 if id!="lian" else 38.0
		if id in ["lian","yan"]: row.skill=true
		if id=="lian":
			g.guild.remember(g,id,"letter","港口的孩子让我带一封家书","player",2)
			g.study.equip(g,id,"lens")
			g.study.learn(g,id,"gale")
	g.study.equip(g,"player","blade")
	if not g.save(): quit(1);return
	var out=FileAccess.open(args[0],FileAccess.WRITE)
	out.store_buffer(FileAccess.get_file_as_bytes(folder+"/"+g.vault.versions()[0]))
	out.close()
	print("5.1 export ",s.world)
	quit()
