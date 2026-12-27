extends SceneTree
func _initialize():
	var folder=OS.get_cmdline_user_args()[0]
	var g=preload("res://expedition.gd").new(folder)
	print("world ",g.s.clock," seq ",g.vault.seq," navigation ",g.s.navigation," party ",g.party.id(g)," food ",g.s.food)
	for item in g.s.currents.book: print(JSON.stringify(item))
	print("OPEN ",JSON.stringify(g.s.currents.open))
	print("LORE ",g.s.currents.lore)
	for who in g.guild.IDS:
		var f=g.s.folk[who]
		print(who," at ",g.guild.actor(g.s,who).pos," ",f.mem.filter(func(v):return v.key in ["venture58","field58"]).map(func(v):return v.result))
	quit()
