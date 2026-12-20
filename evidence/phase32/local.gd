extends SceneTree
# Recreate the same no-input worlds. First run 60 Hz, then the same .04 s catch-up.
func _initialize(): call_deferred("play")

func play():
	var cases=[71,819957,72]
	var out=[]
	for i in cases.size():
		var app=load("res://main.tscn").instantiate()
		app.snapshot_path="user://field32-"+Crypto.new().generate_random_bytes(10).hex_encode()
		root.add_child(app)
		app.action("begin")
		var g=app.g
		g.s.reach.seed=cases[i]
		var epoch=[28.53,30.60,28.53][i]
		var s=g.s
		var initial=s.p.pos
		var checkpoint=false
		while s.clock<180 and not s.saga.completed:
			var dt=1.0/60 if s.clock<epoch else .04
			g.tick(dt,Vector2.ZERO,false)
			if s.saga.dialog.get("step","")=="reply" and not checkpoint:
				assert(g.save())
				checkpoint=g.vault.restore().saga.dialog==s.saga.dialog
		var q=s.saga
		var ok=g.save() and g.vault.restore().saga==q and s.p.pos==initial and q.completed==1 and checkpoint
		print("LOCAL ",JSON.stringify({"seed":cases[i],"clock":s.clock,"result":q.chronicle,"events":q.log,"links":q.links,"saved":ok}))
		if not ok or app.ai.mode!="":
			app.free()
			quit(1)
			return
		app.free()
	print("PASS offline APK assets, three idle worlds")
	quit()
