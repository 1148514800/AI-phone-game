extends SceneTree
const World=preload("res://expedition.gd")
const Codex=preload("res://codex.gd")
var page=""
var passed=0
var failed=0
var g
var t
var c
var hud={"route_time":0.0}

func check(ok,what):
	print("PASS " if ok else "FAIL ",what)
	if ok: passed+=1
	else: failed+=1

func fresh():
	g=World.new("user://school-check-"+Crypto.new().generate_random_bytes(12).hex_encode())
	t=g.study
	c=Codex.new()
	page=""
	g.panel.connect(show_page)

func show_page(id):
	page=id

func toast(_message,_type):
	pass

func action(id): return c.action(self,id)

func learning():
	fresh()
	var s=g.s
	check(t.bar(g)==["fire"] and not g.spell("spike"),"New hero has only fire")
	action("study_magic")
	action("focus_spike")
	action("slot_0")
	check(t.bar(g)==["fire"],"No unlearned shortcut")
	action("find_frost")
	check(g.target()[1]==Vector2(26,14) and g.vault.restore().navigation=="study","Pin persisted to snow garden")
	g.interact("rune_frost")
	action("read_frost")
	check(not "spike" in s.skills,"Reading at a distance rejected")
	s.p.pos=t.SITES.frost[0]
	check(g.nearby()[0][0]=="rune_frost","Pinned page wins stacked prompt")
	g.interact("rune_frost")
	action("read_frost")
	check("spike" in s.skills and "spike" in s.study.notes and s.navigation=="auto","First discovery teaches technique and knowledge")
	var snapshot=s.duplicate(true)
	g.interact("rune_frost")
	action("read_frost")
	check(snapshot==s,"No duplicate study")
	var ctx=t.new_profile()
	check(ctx.xp.is_empty() and not t.advanced(g,"player","spike"),"Reading alone cannot advance")
	for k in t.NAMES:
		t.learn(g,"player",k)
		check(s.skills.count(k)==1,"Unique "+k)
	action("study_magic")
	action("focus_quake")
	action("slot_1")
	var before=s.study.quick.duplicate()
	check(before[1]=="quake" and before.size()==5,"Assign active slot")
	s.spell_cd=0.55
	page=""
	var known={}
	for k in t.bar(g): known[k]=true
	action("study_next")
	for k in t.bar(g): known[k]=true
	action("study_next")
	check(t.bar(g)==before.slice(0,3) and known.size()==5 and s.spell_cd==0.55,"Two taps restore order, all five accessible, no cooldown reset")
	var restored=World.new(g.vault.folder)
	check(restored.s.study.quick==before,"Saved toolbar reload")
	var original=s.study.xp.get("spike",0)
	s.p.pos=g.HOME
	s.spell_cd=0.0
	check(not g.spell("spike") and original==s.study.xp.get("spike",0),"Empty cast earns nothing")
	for i in 5: t.practice(g,"player","spike")
	check(t.advanced(g,"player","spike") and s.study.xp.spike==3 and s.events.filter(func(e):return e.id=="master_spike").size()==1,"Mastery unlock once at threshold")
	for i in 4: t.practice(g,"player","fire")
	check(not t.advanced(g,"player","fire"),"Practice alone cannot grant knowledge")
	t.study_hint(g,"player","fire")
	check(t.advanced(g,"player","fire"),"Learning after practice also works")
	for key in t.SITES:
		var dest=t.SITES[key][0]
		check(g.map.nav.get_id_path(Vector2i(g.HOME),Vector2i(dest)).size()>0,"Readable and reachable "+key)

func lessons():
	fresh()
	var s=g.s
	action("study_peer_xia")
	check(page=="","Teacher must be close")
	s.p.pos=s.x.pos
	action("study_peer_xia")
	check(page=="study_lessons","Meet in person")
	action("teach_xia_player__fire")
	check("fire" not in s.study.notes and s.folk.xia.trust.get("player",0)==0,"Malformed lesson cannot grant research or trust")
	action("teach_xia_player_learn_quake")
	check(not "quake" in s.skills,"Cannot teach an unknown skill")
	s.x.pos=g.DESK
	action("teach_xia_player_learn_spike")
	check(not "spike" in s.skills,"Recheck proximity at commit")
	s.x.pos=s.p.pos
	action("teach_xia_player_learn_spike")
	action("teach_xia_player_learn_spike")
	check("spike" in s.skills and s.folk.xia.trust.player==1,"Teacher transfers once")
	action("study_exchange")
	action("teach_player_xia_learn_fire")
	check("fire" in t.skills(g,"xia") and s.folk.xia.focus_skill=="fire","Reciprocal student can cast")
	t.study_hint(g,"player","fire")
	action("teach_player_xia_note_fire")
	check("fire" in s.folk.xia.study.notes and not t.advanced(g,"xia","fire"),"Notes cannot transfer practice")
	var h=World.new(g.vault.folder)
	check(h.s.folk.xia.study==s.folk.xia.study and h.s.folk.xia.trust.player==3,"Learning and relationship reloaded")
	var old=g.s.duplicate(true)
	g.vault.damaged=true
	t.learn(g,"player","bolt")
	old=g.s.duplicate(true)
	action("teach_player_xia_learn_bolt")
	check(g.s==old,"Failed transaction rolls back both learners and bond")

func loadouts():
	fresh()
	var s=g.s
	t.equip(g,"player","blade")
	t.equip(g,"player","guard")
	t.equip(g,"player","trail")
	check(s.study.slots=={"weapon":"blade","armor":"guard","charm":"trail"},"Independent equipment slots")
	s.p.pos=g.reach.gather_spots(g).front()
	g.interact("herb_"+str(g.reach.HERBS.find(s.p.pos)))
	check(s.reach.herbs==2,"Exploration bell doubles harvest")
	s.p.pos=t.SITES.moon[0]
	g.interact("rune_moon")
	action("read_moon")
	check(s.study.slots.weapon=="arc" and "blade" in s.reach.gear and t.equipped(g,"player","guard"),"Sword hunt replaces weapon only")
	s.p.pos=t.SITES.sun[0]
	t.tick(g)
	g.interact("rune_sun")
	action("read_sun")
	check(g.by_id("spectrum").hp>0 and "shell" not in s.reach.gear,"Seal cannot be bypassed")
	s.p.pos=g.HOME
	t.equip(g,"player","lens")
	action("study_gear")
	action("focus_trail")
	action("equip_trail")
	check(g.combat.cost(g,"fire")==26 and s.study.slots.charm=="trail","Changing charm removes old effect")
	check(g.save() and World.new(g.vault.folder).s.study==s.study,"Reload all equipment")
	s.study.slots.armor="arc"
	check(not g.save(),"Wrong item category rejected")

func legacy():
	fresh()
	var s=g.s
	for key in ["econ","society","careers","study"]: s.erase(key)
	for f in s.folk.values(): f.erase("study")
	s.reach.gear=["guard","blade","lens"]
	s.reach.worn="guard"
	s.skills=["fire","bolt","gale"]
	check(g.save(),"Legacy snapshot writes")
	var h=World.new(g.vault.folder)
	check(h.s.skills==s.skills and h.s.reach==s.reach and h.s.world==s.world,"Preserve old hero and seed")
	check(h.s.study.slots.armor=="guard" and h.s.study.slots.weapon=="" and h.s.study.slots.charm=="","Only formerly active item auto-equipped")
	check(h.save() and h.s.study==World.new(h.vault.folder).s.study,"No repeat migration")
	h.s.clock=72.0
	h.reach.pulse(h)
	h.s.clock=150.0
	h.reach.pulse(h)
	check(h.s.reach.regions.size()==1 and h.s.reach.alarm==2 and h.by_id("tide")!=null,"Night tide arrives before player enters the east")
	var first=h.study.current_site(h)
	h.s.market.season+=1
	check(h.study.current_site(h)!=first,"Starlight moves by season")
	var mob=h.make_enemy("stand",h.HOME+Vector2.RIGHT*3,false)
	h.s.monsters.append(mob)
	h.study.learn(h,"player","spike")
	h.spell("spike")
	check(h.save() and h.vault.restore().missiles[0].rays.size()==1,"In-flight ice save")
	h.s.missiles[0].rays=[{"pos":Vector2.ZERO}]
	check(not h.save() and h.vault.restore().missiles[0].rays[0].has("dir"),"Corrupt ray rejected without losing previous checkpoint")

func late_hit():
	fresh()
	var s=g.s
	for m in s.monsters: m.hp=0
	for id in ["shi","tao"]: s.folk[id].actor.pos=s.p.pos
	var mob=g.make_enemy("ash",Vector2(41,120),true,53)
	s.monsters.append(mob)
	check(g.guild.join(g,"tao") and g.guild.battle(g,"tao",.01),"Tao attacks before changing team")
	for i in 24: g.combat.tick(g,.02)
	check(mob.hp==5 and g.guild.disband(g) and g.guild.join(g,"shi"),"Switch before burn damage")
	g=World.new(g.vault.folder)
	mob=g.by_id("ash")
	g.combat.hostile(g,mob,.56)
	check(mob.hp==0 and g.s.folk.tao.mem.back().key=="battle" and g.s.folk.shi.mem.back().key!="battle","Delayed spell belongs to original caster after reload")
	g.s.p.pos=g.study.SITES.reed[0]
	check(not g.study.witness(g,"shi","reed"),"Distant partner cannot claim joint reading")

func _init():
	late_hit()
	learning()
	lessons()
	loadouts()
	legacy()
	print("STUDY31 pass=",passed," fail=",failed)
	quit(int(failed>0))
