extends SceneTree
# Actual 5.7.4 automated slot after another 7h26m on the first 5.8 freeze.
# Never open it in place. The refused write is evidence, not a playable save.
const World=preload("res://expedition.gd")
const Vault=preload("res://vault.gd")
var root_dir="user://late58-"+Crypto.new().generate_random_bytes(8).hex_encode()
var checks=0
var errors=0

func check(ok,line):
	checks+=1
	if not ok:
		errors+=1
		print("FAIL ",line)
	return ok

func health(g):
	var f=g.s.folk.wu
	var a=f.actor
	return {"time":snappedf(g.s.clock,.1),"hp":a.hp,"type":type_string(typeof(a.hp)),"rations":f.rations,
		"meal":a.get("meal32",0),"seq":g.vault.seq,"write_failed":g.vault.failed,"x":a.pos.x,"y":a.pos.y}

func sample(g):
	var s=g.s
	var herbs=0
	for id in g.guild.IDS:
		if id!="tao": herbs+=s.folk[id].bag.count("herb")
	return {"state":health(g),"herbs":herbs,"shelf":s.market.herbs,"clinic":s.econ.clinic,"tao_income":s.folk.tao.study.credit,
		"purse":g.society.wealth(g),"shells":g.People.shell_total(s),"events":s.currents.n}

func run(path,original):
	var v=Vault.new("")
	var success=path.path_join("000000024243.sav")
	var refused=path.path_join("refused_24244.bin")
	var previous=v.read(success)
	var damaged=v._read_payload(refused)
	if not check(not previous.is_empty() and not damaged.is_empty() and v.read(refused).is_empty(),"committed valid, pending rejected despite intact payload"): return
	var bad=bytes_to_var(damaged)
	if not check(bad is Dictionary and not v.validate_people(bad) and bad.folk.wu.actor.hp is float and bad.folk.wu.actor.hp==64.0,"failure isolated to Wu's HP"): return
	check(previous.currents.open.lead=="wu" and previous.currents.open.k=="echo","same real expedition")
	var probe=bad.duplicate(true)
	# Counterfactual only. No invalid or manually amended data is published.
	probe.folk.wu.actor.hp=int(probe.folk.wu.actor.hp)
	check(not v._checked(probe).is_empty(),"only one type change makes the snapshot structurally valid")
	print("SOURCE ",JSON.stringify({"prior":FileAccess.get_sha256(success),"refused":FileAccess.get_sha256(refused),"failure_time":bad.clock,
		"hp_type":type_string(typeof(bad.folk.wu.actor.hp)),"lead":bad.currents.open.lead,"phase":bad.currents.open.phase,"prior_time":previous.clock}))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(root_dir))
	check(DirAccess.copy_absolute(success,ProjectSettings.globalize_path(root_dir.path_join(success.get_file())))==OK,"copy committed")
	check(DirAccess.copy_absolute(refused,ProjectSettings.globalize_path(root_dir.path_join("pending")))==OK,"copy interrupted")
	var g=World.new(root_dir)
	# The disk image must match exactly. Only the documented empty fields
	# from newer engines may appear on the freshly loaded in-memory copy.
	var expected=previous.duplicate(true)
	if ResourceLoader.exists("res://field59.gd"):
		expected.currents.merge({"lab":{},"strain":{"dew":0,"echo":0,"wake":0},"used59":0,"checks59":0,"repairs59":0})
	if ResourceLoader.exists("res://waystones.gd"):
		expected.currents.merge({"stones":{},"habits":{}})
	if ResourceLoader.exists("res://voyages512.gd"):
		expected.merge({"voyages":{"pin":"","clue":{},"methods":{},"reports":{},"links":{},"dial":0,"bait":false,"scared":false}})
	if not check(g.s==expected and g.vault.seq==24243 and not g.vault.recovered and not g.vault.damaged,"ignore unpublished pending on boot"): return
	if not check(g.vault.restore()==previous,"migration never edits original committed generation"): return
	print("BOOT ",JSON.stringify(sample(g)))
	var eaten=false
	var prior=health(g)
	var received=false
	var event=g.s.currents.n
	for i in 20243:
		g.tick(.1,Vector2.ZERO,false)
		var mark=health(g) if not eaten else {}
		if not eaten and mark.meal>prior.meal:
			eaten=true
			print("ATE ",JSON.stringify({"from":prior,"to":mark}))
			check(prior.rations-mark.rations==1 and prior.hp+28==mark.hp,"physical meal consumed once")
			if original:
				check(mark.type=="float" and g.vault.failed and not g.save(),"original release reproduces refusal")
				check(g.vault.seq==24243 and g.vault.restore()==previous,"old good save still readable")
				return
			if not check(mark.type=="int" and not g.vault.failed and g.save(),"meal writes a valid generation"): return
			var saved=g.s
			g=World.new(root_dir)
			check(saved==g.s and not g.vault.recovered and g.s.folk.wu.rations==mark.rations,"immediate reboot no repeated healing or deduction")
		elif not eaten: prior=mark
		if g.vault.failed or g.vault.recovered:
			check(false,"continuation recovery "+str(g.s.clock))
			return
		if not received and g.s.currents.book and g.s.currents.book.back().n==event:
			var row=g.s.currents.book.back()
			print("FINISH ",JSON.stringify(row))
			check(row.k=="echo" and row.method!="lost" and "wu" in row.actors,"original expedition completed")
			received=true
		if i%50==0:
			var s=g.s
			check(g.society.wealth(g)==s.society.base and g.society.valid(s) and g.supply.valid(s) and g.Social.valid(s) and g.People.shell_total(s)==s.sea.shell_total,"balances and social state")
	check(eaten and received and not original,"both original meal and resolution encountered")
	check(g.save() and g.s==g.vault.restore(),"end state identity")
	var resumed=World.new(root_dir)
	check(g.s==resumed.s and not resumed.vault.recovered and absf(resumed.s.clock-57600.)<.002,"reach previous slot plus eight hours")
	print("END ",JSON.stringify(sample(resumed)))

func _initialize():
	var args=OS.get_cmdline_user_args()
	if args.size()<2 or args[1] not in ["before","after"]: quit(2); return
	run(args[0].replace("\\","/"),args[1]=="before")
	print("RECOVERY ",args[1]," checks=",checks," errors=",errors)
	quit(int(errors>0))
