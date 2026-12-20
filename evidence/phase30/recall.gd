extends SceneTree
# Load a copy of the automated run's final snapshot. Never edit its inventory or memory.
func _init():
	var folder=OS.get_environment("MT_REPLAY_FOLDER")
	var g=load("res://expedition.gd").new(folder)
	if not g.s.has("reach") or g.s.clock<269:
		quit(2)
		return
	for id in ["tao","xia","mi","shi","wu"]:
		var messages=["这趟远行拿什么和岚铎换了东西？","你现在有几份口粮，带了什么工具？"]
		var f=g.s.folk[id]
		for message in messages:
			var data=g.plan_context(id,"chat",message)
			var context={"name":data.name,"traits":data.traits,"goal":data.goal,"status":data.status,
				"memories":data.memories.slice(0,8),"options":data.options,"allowed":data.options.keys()+["decline"],
				"trigger":"journey","protocol":2,"kind":"chat","message":message}
			var trades=f.mem.filter(func(e):return e.key=="east_market")
			var fact=trades.back().result if trades else ""
			print("DATA ",JSON.stringify({"actor":id,"fact":fact,"seed":g.s.reach.seed,"version":data.revision,"context":context}))
	quit()
