extends SceneTree
# Offline 16-hour paired diagnostic. Save only at half-hour checkpoints.
# Observe actual stock and issuing conditions without changing any offers.
class Shop extends "res://supply.gd":
	var scans={}
	func increment(k):
		scans[k]=scans.get(k,0)+1
	func intake(g,reporter=""):
		var ok=super(g,reporter)
		if reporter!="": return ok
		increment("checks")
		var e=g.s.econ
		var smith=e.shops.smith.stock
		if smith.ore==0:
			increment("empty")
			if _room(e,"smith","type")>0:
				increment("output_space")
			else:
				increment("blocked")
				if e.orders.any(func(o):return o.good=="type" and o.stage!="open"):
					increment("committed_type")
				if has_method("_seller") and call("_seller",g,SITES.smith)!="":
					increment("supplier_present")
					if e.orders.any(func(o):return o.good=="type" and o.stage!="open"):
						increment("supplier_committed_type")
		if has_method("_seller") and _room(e,"home","ore")>0 and call("_seller",g,SITES.home)!="":
			increment("station_with_room")
		return ok

class World extends "res://expedition.gd":
	func _init(folder):
		supply=Shop.new()
		super(folder)
	func fresh():
		var state=super()
		state.world="512051205120512051205120"
		return state
	func _write_snapshot():
		save_next=false
		world_dirty=false
		checkpoint=0.0
		retry_in=0.0
		return true

func _initialize(): call_deferred("run")
func run():
	var folder=OS.get_cmdline_user_args()[0].replace("\\","/")
	assert(folder.is_absolute_path() and not DirAccess.dir_exists_absolute(folder))
	for seg in 32:
		var g=World.new(folder)
		if seg==0: g.s.begun=true
		assert(absf(g.s.clock-1800*seg)<.01)
		for step in 18000: g.tick(.1,Vector2.ZERO,false)
		var s=g.s
		var stock={}
		for id in g.guild.IDS: stock[id]=s.folk[id].bag.count("tide")
		var saved=g.vault.write(s)
		assert(saved and g.vault.restore()==s)
		print("ORE ",JSON.stringify({"to":roundi(s.clock),"seed":s.world,"stock":stock,"used":s.currents.used59,
			"forge":s.econ.get("tide512",{}),"freight":s.econ.sent,"scans":g.supply.scans,
			"digest":g.vault.digest(var_to_bytes(s)).hex_encode()}))
	quit()
