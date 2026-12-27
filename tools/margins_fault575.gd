extends "res://tests/agent53.gd"
# Controlled test only. Work on a disposable copy of the mature desktop capture.
const M=preload("res://margins575.gd")

func run():
	var src=OS.get_cmdline_user_args()[0]
	var path="user://margin-failure-"+Crypto.new().generate_random_bytes(9).hex_encode()
	DirAccess.make_dir_recursive_absolute(path)
	var file=FileAccess.open(path+"/"+src.get_file(),FileAccess.WRITE)
	file.store_buffer(FileAccess.get_file_as_bytes(src))
	file.close()
	var app=load("res://main.tscn").instantiate()
	app.snapshot_path=path
	root.add_child(app)
	var g=app.g
	check(g.vault.seq==2804 and g.party.id(g)=="xia","load mature journey")
	for k in ["foam","rill","chime"]:
		var site=M.BOOK[k]
		var at=g.study.SITES[site][0]
		g.s.p.pos=at
		g.guild.actor(g.s,"xia").pos=at
		g.s.wild.worn=k
		for foe in g.s.monsters:
			if foe.pos.distance_to(at)<7: foe.hp=0
		app.show_page("rune_"+site)
		if not site in g.s.study.reads: app.action("read_"+site)
		check(site in g.s.study.reads and M.partner(g)=="xia","joint reader available "+k)
		check(g.save(),"before failure "+k)
		var original=g.s.duplicate(true)
		var seq=g.vault.seq
		g.vault.damaged=true
		app.action("margin_pair_xia")
		check(g.vault.failed and g.vault.seq==seq and g.s==original,"publication denied rolls back world "+k)
		check(not M.active(W.new(path).s,k),"no effect after failed save "+k)
		g.vault.damaged=false
		app.action("margin_pair_xia")
		check(g.vault.seq==seq+1 and M.active(g.s,k),"retry succeeds once "+k)
		var loaded=W.new(path)
		check(loaded.s.study.get("margins",{}).get(k)=="xia" and loaded.s.folk.xia.mem==g.s.folk.xia.mem,"reload joint reading "+k)
		app.show_page("rune_"+site)
		app.action("margin_pair_xia")
		check(g.vault.seq==seq+1 and loaded.s.folk.xia.mem==g.s.folk.xia.mem,"replay rejected "+k)
	app.free()
	print("MARGINS_FAULT failures=",errors)
	quit(int(errors>0))
