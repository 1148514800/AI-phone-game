extends SceneTree
const G=preload("res://expedition.gd")
var errors=0
func check(ok,line):
	if not ok: errors+=1
	print("PASS " if ok else "FAIL ",line)
func _initialize(): call_deferred("run")
func run():
	var args=OS.get_cmdline_user_args()
	var dir="user://verify-"+Crypto.new().generate_random_bytes(10).hex_encode()
	DirAccess.make_dir_recursive_absolute(dir)
	var raw=FileAccess.get_file_as_bytes(args[0])
	var f=FileAccess.open(dir+"/000000000001.sav",FileAccess.WRITE)
	f.store_buffer(raw)
	f.close()
	var g=G.new(dir)
	var s=g.s
	var rules=g.Actions
	var b=g.guild
	var wallet=g.society.wealth(g)
	var id="lian"
	var a=g.People.snapshot(g,id)
	if "upgrade" in args:
		check(s.sea.stage==7 and a.memory.has("港口的孩子让我带一封家书") and a.relations.player==2,"5.0 crew identity, history, relationship")
		check(g.study.equipped(g,"shi","lens") and "bolt" in g.study.skills(g,"shi") and s.folk.shi.mem.back().key=="arrival","old traveller's gear, skill and memory")
		check(g.study.equip(g,id,"lens") and g.study.learn(g,id,"gale"),"2D fixture prepares travel gear and learned skill")
		check(g.save(),"2D expedition snapshot")
		var file=FileAccess.open(args[1],FileAccess.WRITE)
		file.store_buffer(FileAccess.get_file_as_bytes(dir+"/"+g.vault.versions()[0]))
		file.close()
		quit(errors)
		return
	check(a.gear.charm=="lens" and a.skills.has("gale") and a.memory.has("港口的孩子让我带一封家书"),"imported companion")
	check(not rules.execute(g,"read").ok and not rules.execute(g,"mail").ok and not rules.execute(g,"sell").ok,"reject remote or premature settlement")
	check(g.council.local_chat(g,id,"你准备去哪？"),"talk")
	check(rules.execute(g,"join",id).ok and not rules.execute(g,"join",id).ok,"join exactly once")
	var m=g.by_id("reef_eel")
	var ally_hit=false
	var cast=false
	for frame in 480:
		var dist=m.pos.distance_to(s.p.pos)
		if dist<6 and not cast: cast=rules.execute(g,"fire").ok
		if dist<2 and m.hp>0: rules.execute(g,"sword")
		g.tick(1.0/30,Vector2.RIGHT if s.p.pos.x<185.5 else Vector2.ZERO,false)
		if s.folk[id].actor.cast>0 or s.folk[id].actor.swing>0: ally_hit=true
		if m.hp<=0 and g.in_reach(Vector2(186,115),1.0) and g.party.together(g,4): break
	check(m.hp<=0 and cast and ally_hit,"both fighters acted")
	check(rules.execute(g,"read").ok and not rules.execute(g,"read").ok,"single letter and food reward")
	for frame in 240:
		g.tick(1.0/30,Vector2.LEFT,false)
		if s.p.pos.x<170: break
	var price=g.sea.price(g)
	var coins=s.reach.credit
	var salt=s.sea.salt
	var old=g.vault.damaged
	g.vault.damaged=true
	check(not rules.execute(g,"mail").ok and g.s.reach.credit==coins and g.s.sea.salt==salt and not g.s.done.has("sea_mail"),"failed save rolls back payment")
	g.vault.damaged=old
	var sale=rules.execute(g,"mail")
	check(sale.ok and sale.paid==price and not rules.execute(g,"mail").ok,"mail delivery cannot pay twice")
	var r=G.new(dir)
	var st=rules.status(r,id)
	check(st.world==s.world and st.closed and st.credit==coins+price and st.balance==wallet and st.salt==salt-1 and st.ally==id,"reload party, escrow and reward")
	check(st.person.xp>a.xp and st.person.relations.player>a.relations.player and st.person.gear==a.gear,"real progression and equipment")
	print("PROOF world=",st.world," credit=",st.credit," salt=",st.salt," balance=",st.balance," food=",st.food," xp=",st.person.xp," trust=",st.person.relations.player," archive=",st.archive," closed=",st.closed," ally=",st.ally)
	check(FileAccess.get_file_as_bytes(args[0])==raw,"input unchanged")
	print("BRIDGE51 errors=",errors)
	quit(errors)
