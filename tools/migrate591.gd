extends SceneTree
# Read only the named snapshots. Never open their original folders as game slots.
const World=preload("res://expedition.gd")
const Facts=preload("res://facts58.gd")
var failures=0

func check(ok,message):
	if not ok:
		print("FAIL ",message)
		failures+=1

func _initialize(): call_deferred("run")

func run():
	var args=OS.get_cmdline_user_args()
	check(not args.is_empty(),"need a source snapshot")
	for source in args:
		var path="user://migration591-"+Crypto.new().generate_random_bytes(8).hex_encode()
		var dir=ProjectSettings.globalize_path(path)
		DirAccess.make_dir_recursive_absolute(dir)
		var sha=FileAccess.get_sha256(source)
		check(DirAccess.copy_absolute(source,dir.path_join(source.get_file()))==OK,"copy")
		var g=World.new(path)
		check(g.vault.seq==int(source.get_file().get_basename()) and not g.vault.damaged and not g.vault.recovered,"load original")
		var before=g.s.duplicate(true)
		if g.vault.seq==6182:
			var q="What did we discover together in this forest?"
			var facts=Facts.topics(g,"xia",q,[])
			print("RETRIEVAL ",JSON.stringify(facts))
			check(facts["与旅人"]["共研"]==[g.wild.TITLE.chime],"one research partner and location")
			check(facts["与旅人"]["同读"]==[g.study.Margins.TITLE.chime],"one shared reading")
			var shi=Facts.topics(g,"xia","What did you discover with Shi Yao in this forest?",[])
			check("与石遥" in shi and not shi.has("与旅人") and not shi["本次只问此地"].has("与旅人共研"),"exclude unrelated player history")
			check(Facts.false_history(g,"xia",q,"我和你一起发现了银鱼和浮灯归巢。",[]),"reject historical off-topic combination")
		check(g.s==before and g.save(),"migrate")
		var again=World.new(path)
		check(again.s==before and FileAccess.get_sha256(source)==sha,"equal after cold boot")
		print("MIGRATED ",source.get_file()," ",sha," actors=",before.folk.size()," book=",before.currents.book.size()," lab=",before.currents.lab.size())
	print("failures=",failures)
	quit(int(failures!=0))
