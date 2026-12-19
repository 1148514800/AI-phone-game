extends SceneTree
const Game=preload("res://expedition.gd")

func _init():
	var args=OS.get_cmdline_user_args()
	var game=Game.new("user://power-test-"+args[0])
	if args[1]=="save":
		game.s.p.pos=game.CAMP
		assert(game.meet(true,35))
		game.s.p.pos=game.DESK
		game.s.x.pos=game.DESK
		game.s.pack.append("frost")
		game.s.sample=true
		assert(game.finish(true))
		print("READY_TO_INTERRUPT")
		# Deliberately leave later uncheckpointed data in memory only.
		game.s.p.pos=Vector2.ZERO
		game.s.xia_pack.clear()
	else:
		var ok=game.s.p.pos==game.DESK and game.s.paid and game.s.xia_pack==["frost"] and not game.finish(true)
		print("PASS restart after forced termination" if ok else "FAIL restart")
		quit(0 if ok else 1)
