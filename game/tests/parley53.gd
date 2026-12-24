extends SceneTree
# Same sailor considers two callers with different relationships and cargo.
const W=preload("res://expedition.gd")
const P=preload("res://intentions.gd")
var raw
func _initialize(): call_deferred("run")
func fixture(n):
	var path="user://parley53-"+Crypto.new().generate_random_bytes(9).hex_encode()
	DirAccess.make_dir_recursive_absolute(path)
	var file=FileAccess.open(path+"/000000000001.sav",FileAccess.WRITE)
	file.store_buffer(raw)
	file.close()
	var g=W.new(path)
	var s=g.s
	var who="xiu" if n<4 else "yan"
	s.folk[who].trust.lian=8
	var f=s.folk.lian
	f.at=200.0
	f.shore.effort=4
	f.shore.salt=n%2
	f.trust[who]=4 if n%4<2 else -3
	g.guild.remember(g,"lian","pact" if n%4<2 else "pass",P.R.CAST[who]+("在浓雾中救了我和盐船" if n%4<2 else "上次失约，害我误了交货"),who)
	if not P.change(g,who,"tandem","想和涟青核灯") or f.shore.offer!=who:
		push_error("failed fixture")
		quit(2)
	return g

func run():
	var args=OS.get_cmdline_user_args()
	raw=FileAccess.get_file_as_bytes(args[0])
	var prepare=args.size()==2
	var rows=[] if prepare else JSON.parse_string(FileAccess.get_file_as_string(args[2]))
	var report=[]
	for n in 8:
		var g=fixture(n)
		var ctx=g.plan_context("lian","field")
		ctx.erase("revision")
		ctx.merge({"kind":"field","protocol":2,"trigger":"journey","allowed":ctx.options.keys()+["decline"]})
		if prepare:
			var start=Time.get_ticks_usec()
			var k=P.favorite(P.rank(g,"lian"))
			report.append({"case":n,"id":"lian","input":ctx,"offline":{"action":k,"say":P.reason(g,"lian",k)},"local_us":Time.get_ticks_usec()-start})
			continue
		for row in rows:
			if row["case"]!=n: continue
			g=fixture(n)
			var f=g.s.folk.lian
			var peer=f.shore.offer
			var action=row.get("action","")
			var ok=action in ctx.allowed and g.accept_plan("lian",action,row.say,"本地","field")
			row.applied=ok
			row.spoken=f.dialog.back().text if ok else ""
			row.pact=f.shore.partner==peer and g.s.folk[peer].shore.partner=="lian"
			row.consistent=ok and row.pact==(action=="agree") and f.shore.offer=="" and g.save() and W.new(g.vault.folder).s.folk==g.s.folk
			report.append(row)
	var fp=FileAccess.open(args[1],FileAccess.WRITE)
	fp.store_string(JSON.stringify(report,"  ",false)+"\n")
	fp.close()
	print("parley ",report.size()," prepare=",prepare)
	quit(int(not report))
