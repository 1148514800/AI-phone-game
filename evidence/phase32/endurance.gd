extends SceneTree
# Isolated saves and no player or model commands. Let multiple cycles elapse.
const Game=preload("res://expedition.gd")
var errors=0

func _initialize():
	call_deferred("run")

func error(msg):
	print("FAIL ",msg)
	errors+=1

func journey(seed_number):
	var folder="user://endurance32-"+Crypto.new().generate_random_bytes(8).hex_encode()
	var g=Game.new(folder)
	g.s.reach.seed=seed_number
	var previous=0
	var largest=0
	var reloads=0
	var high_water=0
	var agreed={}
	for frame in 25*900:
		g.tick(.04,Vector2.ZERO,false)
		var q=g.s.saga
		if q.team:
			largest=maxi(largest,q.team.ids.size())
			if not q.serial in agreed:
				agreed[q.serial]=q.team.ids.duplicate()
				print("LAUNCH ",seed_number," #",q.serial," ",int(g.s.clock),"s ",q.event.title," ",q.team.ids," ",q.team.split)
		if q.completed!=previous:
			var r=q.chronicle[0]
			if r.serial<=high_water or q.completed!=previous+1: error("duplicate settlement")
			var n=0
			for amt in r.awards.values(): n+=amt
			if n not in [0,6,8] or r.awards.has("player"): error("purse")
			print("SETTLED ",seed_number," ",JSON.stringify(r))
			previous=q.completed
			high_water=r.serial
		if frame%1375==1024:
			var s=g.s
			if not g.save():
				error("save failed at "+str(s.clock))
				break
			g=Game.new(folder)
			if g.s.saga!=q or g.s.folk!=s.folk: error("state changed on reload at "+str(s.clock))
			reloads+=1
		if frame%250==0:
			var ids={}
			for mob in g.s.monsters:
				if mob.id in ids: error("duplicate "+str(mob.id))
				ids[mob.id]=true
			var coins=0
			for id in g.guild.IDS:
				var f=g.s.folk[id]
				coins+=f.coin
				if min(f.rations,f.study.credit)<0 or not g.map.open(g.guild.actor(g.s,id).pos): error("invalid stock or location "+id)
			if coins!=28: error("copper total "+str(coins))
			if g.s.reach.credit!=3 or g.s.p.pos!=g.HOME: error("idle avatar altered")
	var summary={"seed":seed_number,"seconds":int(round(g.s.clock)),"completed":previous,"posted":g.s.saga.serial,
		"max_npcs":largest,"reloads":reloads,"links":g.s.saga.links,"latest":g.s.saga.log.slice(0,3),"counters":{}}
	for id in g.guild.IDS:
		var f=g.s.folk[id]
		summary.counters[id]={"trips":f.trips,"skills":f.study.skills,"food":f.rations,"gear":f.study.gear,"credit":f.study.credit}
	print("WORLD ",JSON.stringify(summary))
	if previous<2 or reloads!=16: error("insufficient subsequent contracts or incomplete reload series")

func run():
	for n in [71,72,819957]: journey(n)
	print("PASS endurance" if errors==0 else "FAIL endurance ",errors)
	quit(int(errors>0))
