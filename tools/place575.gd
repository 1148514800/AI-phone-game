extends SceneTree
# Replay actual accepted model text with a copy of the world which generated
# its facts. No transport, no model, no alternate dialogue substituted.
const AI=preload("res://ai.gd")
const World=preload("res://expedition.gd")
var failures=0

func check(ok,line):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",line)

func _initialize(): run.call_deferred()
func run():
	var args=OS.get_cmdline_user_args()
	var g=World.new(args[0])
	var ai=AI.new()
	var rec=JSON.parse_string(FileAccess.get_file_as_string(args[1]))
	for row in rec.turns:
		var k=row.actor
		var scene=ai.scene_facts(g,k,row.question)
		var focus=scene.get("本次只问此地",{})
		check(focus.get("地名")=="溪谷" and focus.get("亲眼所见")==["鱼骨刻痕","逆泉眼"],k+" only witnessed local marks")
		check(focus.get("与旅人共研")==("逆游的银鱼" if k=="xia" else "无记录"),k+" shared receipt")
		check(not ai.scene_changed(g,k,scene),k+" scoped supplement does not invalidate identical state")
		check(ai.wrong_place(g,row.question,row.reply),k+" replay recorded mistaken reply")
		check(not ai.wrong_place(g,row.question,"鱼骨刻痕和逆泉眼，我都见过。"),k+" true observation allowed")
		check(not ai.wrong_place(g,row.question,"见过逆泉眼。白帆渡那边还见过沉船肋骨。"),k+" separately located answer")
		check(not ai.wrong_place(g,row.question,"沉船肋骨不在这里。"),k+" negation allowed")
		check(not ai.wrong_place(g,row.question,"下一趟我想去看哑铃树。"),k+" future allowed")
		check(not ai.wrong_place(g,"溪谷和鸣铃林各发现什么？","逆泉眼、哑铃树。"),k+" multi-region question")
		check(not ai.wrong_place(g,"溪谷缺什么？","我想买银鱼。"),k+" unrelated request")
		var old=g.s.wild.notes[k].rill
		g.s.wild.notes[k].rill=1
		check(ai.scene_changed(g,k,scene) and ai.scene_facts(g,k,row.question)["本次只问此地"]["亲眼所见"]==["鱼骨刻痕"],k+" missing imprint never leaked")
		g.s.wild.notes[k].rill=old
	check(ai.wrong_place(g,"你在鸣铃林见过什么？","鱼骨刻痕"),"forest")
	check(ai.wrong_place(g,"还记得白帆渡吗？","我见过哑铃树。"),"pier")
	check(ai.scene_facts(g,"xia","刚到驿站吗？").get("本次只问此地")==null,"other requests unchanged")
	ai.free()
	print("PLACE575 failures=",failures)
	quit(int(failures>0))
