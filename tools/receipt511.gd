extends SceneTree
# Read-only cross-check on a previously completed direct/local session. No AI client.
func _initialize():
	var args=OS.get_cmdline_user_args()
	var store=preload("res://vault.gd").new(args[0].replace("\\","/"))
	var s=store.restore()
	if not s or store.damaged:
		quit(1)
		return
	var proof={"generation":store.seq,"clock":s.clock,"adventures":s.saga.chronicle,"journal":s.saga.log,"links":s.saga.links,"active_team":s.saga.team,"field":s.currents.book,"folk":{}}
	for id in s.folk:
		var f=s.folk[id]
		proof.folk[id]={"xp":f.xp,"trips":f.trips,"trust":f.trust,"goal":f.arc.title,"stage":f.arc.state,"food":f.rations,"clouds":f.clouds}
	var fd=FileAccess.open(args[1].replace("\\","/"),FileAccess.WRITE)
	fd.store_string(JSON.stringify(proof,"  "))
	fd.close()
	quit(0)
