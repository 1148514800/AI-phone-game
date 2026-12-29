extends SceneTree
# Read disposable copies only. Export completed facts separately from model text.
func _initialize():
	var args=OS.get_cmdline_user_args()
	var game=preload("res://expedition.gd").new(args[0])
	var s=game.s
	if game.vault.damaged or game.vault.seq<=3289: quit(1); return
	var row={"generation":game.vault.seq,"clock":s.clock,"chronicle":s.saga.chronicle,"history":s.saga.log,"expeditions":s.voyages,"people":{}}
	for id in game.guild.IDS:
		var f=s.folk[id]
		row.people[id]={"experience":f.mem,"trips":f.trips,"food":f.rations,"trust":f.trust,"notes":f.study.notes,"heard":f.dialog}
	var file=FileAccess.open(args[1],FileAccess.WRITE)
	file.store_string(JSON.stringify(row,"  "))
	file.close()
	quit()
