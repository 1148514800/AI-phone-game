extends SceneTree
# Post-fix offline simulation. Decisions originate in the earlier cloud log.
# No provider requests, no credentials, no forged receipts or cloud labels.
const Game=preload("res://expedition.gd")
var errors=0
var applied=0

func fresh():
	return Game.new("user://offline22-"+Crypto.new().generate_random_bytes(9).hex_encode())

func check(ok,what):
	print("PASS " if ok else "FAIL ",what)
	if not ok: errors+=1

func walk(g,seconds):
	for i in roundi(seconds*50):
		g.tick(0.02,Vector2.ZERO,false)

func _init():
	var events=JSON.parse_string(FileAccess.get_file_as_string("res://events.json"))
	var g=fresh()
	var control=fresh()
	# Replay accepted chat replies (two per speaker except Xia), only in a test save.
	# Reproduce the three actual types of field / travel decision in isolation.
	var actors={}
	for e in events:
		if e.kind!="accepted": continue
		var id=e.actor
		if e.choice=="talk":
			var ok=g.accept_plan(id,e.choice,e.say,"模拟",e.mode)
			check(ok and g.radio.card.line==g.s.folk[id].dialog.back().text and g.radio.card.source=="模拟","recorded utterance enters test card for "+id)
			actors[id]=true
			applied+=int(ok)
			continue
		var branch=fresh()
		var f=branch.s.folk[id]
		var b=branch.guild
		var s=branch.s
		var a=b.actor(s,id)
		if e.choice=="cautious":
			f.jobs=["garden","report","sleep"] if e.game_s<100 else ["report","sleep"]
			f.mission="garden" if e.game_s<100 else "forage"
			a.pos=Vector2(23,99)
		elif e.choice=="watch":
			s.market.herbs=0
		elif e.choice=="note":
			f.trips=1
		f.at=0.0
		var start=a.pos
		var prior=b.speed(s,id)
		var ok=branch.accept_plan(id,e.choice,e.say,"模拟",e.mode)
		check(ok,"eligible in isolated test conditions "+id+" "+e.choice)
		if not ok: continue
		applied+=1
		check(branch.radio.card.id==id and branch.radio.card.source=="模拟","field message after commit "+id)
		if e.choice=="cautious":
			check(b.speed(s,id)<prior,"lower movement speed after decision")
		else:
			print("planned steps ",f.jobs)
			check(f.jobs.slice(0,2)==["buy",e.choice] if f.jobs[0]=="buy" else f.jobs[0]==e.choice,"selected destination follows any necessary supply stop")
		walk(branch,1.5)
		print("actor ",id," start ",start," after ",a.pos," action ",e.choice)
		check(a.pos.distance_to(start)>0.5,"traveller really moved "+id)
		if e.choice=="watch":
			walk(branch,11)
			check(f.mem.any(func(m):return m.key=="watch"),"Tao reached the patrol point")
		if e.choice=="note":
			walk(branch,54)
			check(f.mem.any(func(m):return m.key=="note"),"Xia investigated the maintenance book")
		check(branch.save() and branch.vault.restore().folk[id].dialog.size()==1,"record persisted "+id)
	check(actors.size()==5 and applied==13 and control.s.dispatch_log.is_empty(),"full set of previously accepted decisions, independent save")
	quit(0 if errors==0 else 1)
