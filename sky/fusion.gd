extends RefCounted
const World=preload("res://expedition.gd")
const WHO="lian"
const HOME=Vector2(169,117)
const LETTER=Vector2(186,115)
var g
var folder
var spoke=false
var phase=0
var last_phase=-1
var actor_hits=0
var seen_cast=false

func open(path):
	folder=path
	var vault=preload("res://vault.gd").new(folder)
	if vault.versions().is_empty():
		var data=FileAccess.get_file_as_bytes("res://shore51.sav")
		if data.is_empty(): return false
		var f=FileAccess.open(folder+"/000000000001.sav",FileAccess.WRITE)
		if not f: return false
		f.store_buffer(data)
		f.close()
	return reload()

func reload():
	var loaded=World.new(folder)
	if loaded.vault.damaged or not loaded.s.sea.spawn or loaded.by_id("reef_eel")==null: return false
	g=loaded
	spoke=g.party.id(g)==WHO
	refresh()
	return true

func refresh():
	var s=g.s
	phase=4 if s.done.has("sea_mail") else 3 if s.sea.archive else 0 if g.party.id(g)!=WHO else 1 if g.by_id("reef_eel").hp>0 else 2
	if phase!=last_phase:
		last_phase=phase
		print("SHORE phase=",phase," clock=",snapped(s.clock,.01)," ally=",g.party.id(g)," hp=",s.p.hp," eel=",g.by_id("reef_eel").hp)

func proof():
	var st=g.Actions.status(g,WHO)
	print("PROOF world=",st.world," credit=",st.credit," salt=",st.salt," balance=",st.balance," food=",st.food," xp=",st.person.xp," trust=",st.person.relations.player," archive=",st.archive," closed=",st.closed," ally=",st.ally)
	print("COMPANION skills=",st.person.skills," gear=",st.person.gear," memory=",st.person.memory.slice(-5)," acted=",actor_hits)

func project(v):
	return Vector3((v.y-115)*1.65,0,15.6-(v.x-168)*1.67)

func ready_to_use():
	match phase:
		0: return g.in_reach(g.s.folk[WHO].actor.pos,3.2)
		2: return g.in_reach(LETTER,2.4)
		3: return g.in_reach(HOME,2.4)
		4: return true
	return false

func use():
	var response
	match phase:
		0:
			if not g.in_reach(g.s.folk[WHO].actor.pos,3.2): return "走近戴红围巾的涟青"
			if not spoke:
				if not g.council.local_chat(g,WHO,"还记得上次的信吗？"): return "暂时无法交谈"
				spoke=true
				return "涟青　我记得，"+g.s.folk[WHO].dialog.back().text.split(" · ")[-1].left(20)
			response=g.Actions.execute(g,"join",WHO)
			if response.ok:
				refresh()
				return "涟青　我用连雷掩护，你去书房取信！"
		1: return "我来牵制刺鳗！靠近后用火球或剑。"
		2: response=g.Actions.execute(g,"read")
		3: response=g.Actions.execute(g,"mail")
		4:
			if not reload(): return "未找到可读的旅程"
			proof()
			return "读档成功 · 涟青还记得我们一起救了船员"
	refresh()
	if response.ok and phase==4: proof()
	return response.message if response.message!="" else "暂时无法同行"

func advance(dt,dir,attack):
	var s=g.s
	if phase==4: return
	# Until the meeting the world is paused at the copied checkpoint.
	if phase==0:
		var delta=dir*dt*3.65
		if (s.p.pos+delta).distance_to(s.folk[WHO].actor.pos)<4.0:
			g.move(s.p,dir,dt*3.65)
		return
	if attack: g.Actions.execute(g,"sword")
	g.tick(dt,dir,false)
	var actor=s.folk[WHO].actor
	var active=actor.cast>0 or actor.swing>0
	if active and not seen_cast:
		actor_hits+=1
		print("ALLY act ",actor.pos," cast=",actor.cast," sword=",actor.swing)
	seen_cast=active
	refresh()

func save():
	if g!=null and phase>0: g.save()
