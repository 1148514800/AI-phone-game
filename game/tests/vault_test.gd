extends SceneTree
const Travel = preload("res://travel.gd")
func _init():
	var path = "user://test-"+str(Time.get_ticks_usec())
	var a = Travel.new(path)
	a.s.p.pos=Travel.CAMP
	assert(a.meet(true,35))
	a.s.pack.append("frost")
	a.s.sample=true
	assert(not a.finish(true))
	a.s.p.pos=Travel.DESK
	a.s.x.pos=Travel.DESK
	var dir=a.vault.folder
	a.vault.folder=dir+"/missing/dir"
	assert(not a.finish(true))
	assert(a.s.pack==["frost"] and a.s.xia_pack.is_empty() and not a.s.paid)
	a.vault.folder=dir
	assert(a.finish(true) and not a.finish(false))
	var file=FileAccess.open(path+"/"+a.vault.versions()[0],FileAccess.WRITE)
	file.store_string("broken")
	file.close()
	var b=Travel.new(path)
	assert(b.vault.recovered and b.s.xia_pack==["frost"] and b.s.pack.is_empty())
	assert(b.s.food==5 and b.s.trust==2 and not b.finish(true))
	print("PASS recovery, write rollback, proximity, exchange and replay")
	quit()
