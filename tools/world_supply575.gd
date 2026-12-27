extends SceneTree
# Focused, offline regression. The synthetic case runs with no arguments.
# Optional args: NEW_OUTPUT_DIR SLOT_BEFORE_FAILURE_10HZ SLOT_BEFORE_FAILURE_60HZ
# Slots must include the candidate's pending file and its preceding .sav.
const World=preload("res://expedition.gd")
const Vault=preload("res://vault.gd")
var errors=[]
var tests=0

func check(ok,name):
	tests+=1
	if not ok:
		errors.append(name)
		print("FAIL ",name)

func synthetic():
	var g=World.new("")
	var f=g.s.folk.shi
	g.s.camp_stock=1
	f.rations=1
	f.delivery=-1
	var opts=g.guild.options(g,"shi")
	var keys=opts.keys().filter(func(k):return k=="supply")
	check(keys.size()==1 and keys[0] is String,"canonical route key")
	g.guild.remember(g,"shi",&"supply",&"送粮",&"mi",0,&"亲历")
	var row=f.mem.back()
	for field in ["key","peer","result","source"]:
		check(row[field] is String,"canonical "+field)
	check(f.last is String and f.last=="supply","canonical latest event")
	row.key=&"supply"
	var old=g.vault._decode(var_to_bytes(g.s))
	check(not old.is_empty() and old.folk.shi.mem.back().key is String and old.folk.shi.mem.back().key=="supply","interned legacy key")
	for bad in [7,null,{"bad":"supply"},false]:
		row.key=bad
		check(g.vault._decode(var_to_bytes(g.s)).is_empty(),"reject nontext "+type_string(typeof(bad)))

func replay(folder,slot,hz):
	var before=Vault.new(slot)
	var files=before.versions()
	var payload=before._read_payload(slot.path_join("pending"))
	var raw=bytes_to_var(payload)
	var snapshot=before._decode(payload)
	var keys=[]
	for id in raw.folk:
		for e in raw.folk[id].mem:
			if e.key is StringName: keys.append([id,e.time,e.key])
	print("RECEIPT hz=",hz," original=",keys," payload_sha256=",before.digest(payload).hex_encode())
	check(keys.size()>0 and not snapshot.is_empty(),"failed candidate payload decodes")
	for k in keys:
		if not snapshot: break
		var rows=snapshot.folk[k[0]].mem.filter(func(e):return e.time==k[1] and e.key==k[2])
		check(not rows.is_empty() and rows[0].key is String,"read old event as String")
	var output=folder.path_join("hz"+str(hz))
	DirAccess.make_dir_recursive_absolute(output)
	check(not FileAccess.file_exists(output.path_join(files[0])) and DirAccess.copy_absolute(slot.path_join(files[0]),output.path_join(files[0]))==OK,"isolated input")
	var g=World.new(output)
	var start=g.s.clock
	var seq=g.vault.seq
	var observed=false
	var failure=0
	for frame in 120*hz:
		g.tick(1.0/hz,Vector2.ZERO,false)
		if g.vault.failed or g.vault.damaged or g.vault.recovered:
			failure+=1
			break
		if not observed:
			for k in keys:
				for e in g.s.folk[k[0]].mem:
					if e.key==k[2] and e.key is String and e.time==k[1]: observed=true
	check(observed,"actual supply delivery repeats")
	check(failure==0 and g.vault.seq>seq and g.save(),"actual writes healthy")
	var boot=World.new(output)
	check(boot.s==g.s and not boot.vault.damaged and not boot.vault.recovered,"cold read after replay")
	print("REPLAY hz=",hz," from=",start," to=",boot.s.clock," prior_seq=",seq," last_seq=",boot.vault.seq," delivered=",observed," write_failures=",failure)

func _initialize():
	synthetic()
	var args=OS.get_cmdline_user_args()
	if args.size()==3:
		for i in 2:
			replay(args[0].replace("\\","/"),args[i+1].replace("\\","/"),[10,60][i])
	print("SUPPLY575 checks=",tests," failures=",errors.size())
	quit(int(not errors.is_empty()))
