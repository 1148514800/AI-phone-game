extends SceneTree
# Offline component/engine counterfactuals. Action inputs, positions and clock
# are controlled; these are neither fresh playthroughs nor provider decisions.
class W extends "res://expedition.gd":
	func fresh():
		var state=super()
		state.world="575057505750575057505750"
		return state

const Road=preload("res://waystones.gd")
const Craft=Road.Craft
var n=0
var failures=[]
var dir="user://expert511-"+Crypto.new().generate_random_bytes(7).hex_encode()
var g
var page="post_guide"

func check(ok,text):
	n+=1
	if not ok: failures.append(text)
	print("PASS " if ok else "FAIL ",text)

func _initialize(): call_deferred("run")

func next_round(who,key,task):
	g.s.clock+=Craft.GAP
	Road.record(g,who,key,task)

func teach(teacher,pupil,key):
	if g.study.learn(g,pupil,key): g.tales.taught(g,teacher,pupil,key)

func study(who,key):
	g.study.learn(g,who,key)
	g.study.study_hint(g,who,key)
	for i in 3: g.study.practice(g,who,key)

func hit_pair(who,gap):
	g.currents.lab.hit(g,who,"fire")
	g.s.clock+=gap
	g.currents.lab.hit(g,who,"spike")

func ledger(id):
	var s=g.s
	print("CASE ",JSON.stringify({"who":id,"seed":s.world,"evidence":s.currents.expertise[id],
		"proof":Road.proof(s,id),"habit":Road.habit(s,id),"skills":g.study.skills(g,id),"notes":g.study.profile(g,id).notes}))

func find_line(spot):
	for dirn in [Vector2.DOWN,Vector2.UP,Vector2.RIGHT,Vector2.LEFT,Vector2(.7,.7),Vector2(-.7,.7)]:
		var foot=spot+dirn*4
		if g.map.open(foot) and g.clear(spot,foot): return foot
	return spot

func migration(path):
	var copy_dir=dir+"-legacy"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(copy_dir))
	check(DirAccess.copy_absolute(path,ProjectSettings.globalize_path(copy_dir.path_join(path.get_file())))==OK,"copy public 5.10 slot")
	var legacy=W.new(copy_dir)
	var s=legacy.s
	var vault=legacy.vault
	var old=vault.restore()
	check(legacy.vault.seq==int(path.get_file().left(12)) and not vault.recovered and not vault.damaged,"5.10 cold read without migration write")
	check(s.world==old.world and s.folk==old.folk and s.annals==old.annals and s.econ==old.econ,"retained actual residents, memories and economy")
	check(not s.currents.has("expertise") and s.currents.habits==old.currents.habits and old.currents.habits.size()>0,"5.10 habits survive without invented deeds")
	for who in Road.R.IDS:
		if Road.habit(s,who)!=Road.style(s,who):
			check(false,"5.10 changed habit "+who)
	legacy.study.equip(legacy,"player","shell")
	legacy.combat.harm(legacy,s.p,23,false,"shot")
	check(s.currents.expertise.player.skills.guard.deeds==["parry"] and legacy.save(),"first verifiable action publishes new evidence")
	var reload=W.new(copy_dir)
	check(reload.s.currents==s.currents and reload.s.folk==old.folk,"5.11 slot retains 5.10 social facts after restart")

func run():
	var args=OS.get_cmdline_user_args()
	if args: migration(args[0])
	g=W.new(dir)
	g.s.currents.habits.mi=["aid","guard","guard"]
	check(g.save(),"pre-511 habits saved without invented evidence")
	var state=g.s.duplicate(true)
	g=W.new(dir)
	check(g.vault.seq==1 and not g.s.currents.has("expertise") and Road.style(g.s,"mi")=="guard" and Road.proof(g.s,"mi")=="","lazy migration preserves old six, no extra save")
	# Same person and baseline slot. Compare a physical block against an
	# interrupted attack, then check a third strike near a real projectile.
	var s=g.s
	var mi=g.guild.actor(s,"mi")
	g.study.equip(g,"mi","shell")
	check(g.combat.harm(g,mi,22,false,"shot")=="shell","equipped armor intercepts")
	var moth=g.make_enemy("moth_test",mi.pos+Vector2.RIGHT,true,60)
	moth.warn=.45
	moth.breed="moth"
	g.study.learn(g,"mi","gale")
	s.clock+=Craft.GAP
	g.combat.harm(g,moth,22,false,"gale","mi")
	check(moth.warn==0 and Road.specialty(s,"mi")=="guard","same actor trained by parry and interrupt")
	s.shots=[{"pos":mi.pos+Vector2(.1,0)}]
	Road.sweep(g,"mi",mi)
	check(not s.shots and mi.get("protected_until",0)>s.clock,"counter removes projectile, grants short protection")
	ledger("mi")
	for i in 300: next_round("mi","aid","medicine")
	check(Road.specialty(s,"mi")=="guard" and Road.habit(s,"mi")=="aid" and not Road.trained(s,"mi","aid"),"three hundred identical craft batches cannot replace combat")
	check(s.currents.expertise.mi.skills.aid.drills==Craft.LIMIT and s.currents.habits.mi.size()==6,"repetition stays bounded")
	# Later evidence must be able to change a job, with a margin.
	for key in ["teach","pair_dew","teach_dew"]: next_round("mi","aid",key)
	check(Road.specialty(s,"mi")=="aid" and s.currents.expertise.mi.changes==1 and Road.trained(s,"mi","guard"),"sustained varied teaching can overtake; guard skill retained")
	# Field work increases actual visible reach, never through a wall.
	g=W.new(dir)
	s=g.s
	mi=g.guild.actor(s,"mi")
	var spot=g.wild.pos.foam[0]
	var pos=find_line(spot)
	check(pos.distance_to(spot)>3.2,"field fixture unobstructed")
	mi.pos=pos
	g.wild.tick(g)
	check(not s.wild.notes.get("mi",{}).has("foam"),"ordinary scout cannot read a distant trace")
	for key in ["chime","rill"]:
		mi.pos=g.wild.pos[key][0]
		s.clock+=Craft.GAP
		g.wild.tick(g)
	check(Road.specialty(s,"mi")=="scout","two distinct relic sites in person")
	mi.pos=pos
	s.clock+=1.0
	g.wild.tick(g)
	check(s.wild.notes.get("mi",{}).get("foam",0)==1,"same position now within reading range")
	ledger("mi")
	g=W.new(dir)
	s=g.s
	g.study.learn(g,"mi","fire")
	hit_pair("mi",5.5)
	var record=g.currents.lab.note(s,"mi","dew")
	check(record.miss==1 and not record.proof,"untrained 5.5s misses")
	study("mi","fire")
	s.clock+=Craft.GAP
	study("mi","spike")
	check(Road.specialty(s,"mi")=="weave","two mastered forms")
	hit_pair("mi",5.5)
	hit_pair("mi",5.5)
	check(record.seen==1 and record.proof==1 and record.miss==1,"same timing now observes then proves")
	hit_pair("mi",6.5)
	check(record.miss==2 and record.proof==1,"past 6s still misses")
	ledger("mi")
	g=W.new(dir)
	s=g.s
	study("mi","spike")
	teach("mi","wu","spike")
	check("spike" not in g.study.profile(g,"wu").notes,"ordinary teacher does not copy mastery")
	next_round("mi","aid","pair_dew")
	teach("mi","shi","spike")
	var book=g.study.profile(g,"shi")
	check(Road.specialty(s,"mi")=="aid" and "spike" in book.notes and not g.study.advanced(g,"shi","spike"),"teaching with joint work copies a mastered note, not proficiency")
	Road.tutor(g,"mi","lian","spike")
	check("spike" not in g.study.profile(g,"lian").notes,"no transfer to untrained pupil")
	ledger("mi")
	# Control the event inputs explicitly to test hysteresis, player choices
	# and invalid snapshots. Old fields must remain intact.
	for item in ["duel","interrupt","evade"]: Road.record(g,"player","guard",item)
	check(not Road.trained(s,"player","guard"),"one fight never graduates")
	next_round("player","guard","duel")
	next_round("player","weave","test_echo")
	next_round("player","weave","duo_echo")
	check(Road.specialty(s,"player")=="guard" and Road.trained(s,"player","weave"),"secondary retained without rapid flip")
	check(Craft.next_style(s)=="weave","guide offers an actual alternative")
	check(g.save(),"save earned primary and secondary")
	var road=g.currents.road
	g.vault.damaged=true
	road.action(self,"stone_practice")
	g.vault.damaged=false
	check(Road.style(s,"player")=="guard","failed save rolls back manual switch")
	road.action(self,"stone_practice")
	check(Road.style(s,"player")=="weave" and Road.specialty(s,"player")=="guard","player selects learned alternative")
	check(W.new(dir).s.currents.expertise==s.currents.expertise,"cold restore maintains training and chosen activation")
	s.currents.stones.wake="carry"
	road.action(self,"stone_practice")
	check(Road.style(s,"player")=="aid" and not Road.trained(s,"player","aid") and s.currents.expertise.player.pick=="weave","loan overrides, never earns or erases a choice")
	s.currents.stones.clear()
	for what in ["owner","fabricated","repeat","unearned","pick","role","counter","amount","shape","clock","future","empty"]:
		var tmp=s.duplicate(true)
		var c=tmp.currents.expertise
		match what:
			"owner": c.ghost=c.mi
			"fabricated": c.mi.skills.aid.deeds=["invented","pair_dew"]
			"repeat": c.mi.skills.aid.deeds=["pair_dew","pair_dew"]
			"unearned": c.player.pick="aid"
			"pick": c.mi.pick="aid"
			"role": c.mi.best="guard"
			"counter": c.mi.changes=-1
			"amount": c.mi.skills.aid.drills=Craft.LIMIT+1
			"shape": c.mi.skills.aid.deeds={}
			"clock": c.mi.skills.aid.at=0.0
			"future": c.player.since=s.clock+1
			"empty": c.player.skills={}
		check(not g.vault.write(tmp) and g.vault.restore().currents.expertise==s.currents.expertise,"reject corrupt "+what)
	check(s.world==state.world,"same initial world in all four branches")
	print("RESULT ",JSON.stringify({"checks":n,"failures":failures}))
	quit(0 if failures.is_empty() else 1)
