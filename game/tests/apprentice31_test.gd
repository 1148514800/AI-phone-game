extends SceneTree
# All decisions here are offline. Simulated choices pass the same current-world
# checks as a model response. The long run has no injected choices or inputs.
const Game=preload("res://expedition.gd")
const Board=preload("res://guild_ui.gd")
var passed=0
var failed=0

func check(ok,what):
	if ok: passed+=1
	else: failed+=1
	print("PASS " if ok else "FAIL ",what)

func fresh(seed_number=71):
	var g=Game.new("user://apprentice31-"+Crypto.new().generate_random_bytes(10).hex_encode())
	# Hold the island's separate work shifts fixed for this legacy calendar.
	for who in g.People.R.ISLAND: g.s.folk[who].at=600.0
	g.s.reach.seed=seed_number
	return g

func proposals():
	var g=fresh()
	var s=g.s
	var b=g.guild
	s.clock=29.0
	for id in g.People.R.LEGACY:
		var c=g.plan_context(id)
		var opts=c.options
		var books=opts.keys().filter(func(k):return k in b.apprentice.BOOKS)
		var known=s.folk[id].study.skills
		var all=opts.keys().filter(func(k):return k in b.apprentice.ACTIONS)
		check(books.size()==1 and all.size()>=2 and opts.has("invite_"+books[0]) and opts.size()<=10,"Choices include a solo and shared book plus a second activity for "+id)
		check(c.status.growth["灯铢"]==3 and g.study.NAMES[known[0]] in c.status.growth["法术"] and not b.apprentice.ACTIONS[books[0]] in known,"Readable facts and a new subject for "+id)
	var f=s.folk.shi
	var lesson="study_gale"
	check(lesson in g.plan_context("shi").options,"An affordable lesson is an actual choice")
	f.study.credit=2
	check(not g.accept_plan("shi",lesson,"去学风刃","模拟") and not f.jobs,"A stale decision cannot overdraw tuition")
	f.study.credit=4
	var before=b.options(g,"shi")
	b.remember(g,"shi","lost","受伤撤回")
	var after=b.options(g,"shi")
	check("equip_guard" in after and "equip_guard" in before and before.equip_guard!=after.equip_guard,"A remembered injury changes the reason to buy protection")
	f.study.credit=0
	check(not b.options(g,"shi").keys().any(func(k):return k.begins_with("study_") or k=="equip_guard"),"Empty purse rules out paid training and purchases")
	check(not g.accept_plan("shi","invite_equip_guard","邀请购物","模拟"),"A shared option cannot be manufactured")

func lesson_and_combat():
	var g=fresh()
	var s=g.s
	s.clock=2.1
	var f=s.folk.shi
	var old=f.study.duplicate(true)
	check(g.accept_plan("shi","study_gale","想向铃禾学风刃。","模拟"),"Choose a real lesson")
	check(f.study==old and not g.guild.can_join(g,"shi"),"No instant reward or escort for tuition")
	var snapshot=false
	for frame in 25*130:
		g.tick(0.04,Vector2.ZERO,false)
		if not snapshot and f.actor.pos.x>69:
			var copy=f.duplicate(true)
			check(g.save(),"Save en route to the tutor")
			g=Game.new(g.vault.folder)
			s=g.s
			f=s.folk.shi
			check(f==copy and f.study==old,"No charge or spell before arrival, including reload")
			snapshot=true
		if "gale" in f.study.skills: break
	check(snapshot and f.actor.pos.distance_to(g.reach.SITES.tutor[0])<1 and f.study.credit==0 and "gale" in f.study.skills,"Walk to the tutor and pay from Shi's own purse")
	check(f.mem.back().get("swap",{}).get("对方")=="铃禾" and not "gale" in s.skills and s.reach.credit==3,"The receipt and spell have the right owner")
	for frame in 25*90:
		g.tick(0.04,Vector2.ZERO,false)
		if not f.jobs: break
	check(not f.jobs and not g.guild.apprentice.available(g,"shi","study_gale"),"Return to base without duplicate lessons")
	# Controlled encounter at the patch. No spell command is sent.
	f.actor.pos=g.guild.PLOT
	var m=g.make_enemy("patch31",g.guild.PLOT+Vector2.UP,false,170)
	s.monsters.append(m)
	f.actor.cd=0.0
	f.actor.cast=0.0
	f.actor.focus31=100.0
	f.actor.spell_ready31=0.0
	var before=s.energy
	var hp=m.hp
	g.guild.battle(g,"shi",0.04)
	check(f.actor.focus31==100-g.combat.cost(g,"gale","shi") and s.energy==before and s.missiles.any(func(x):return x.kind=="gale" and x.who=="shi"),"Shi chooses his new spell, using personal energy")
	check(not g.guild.apprentice.cast(g,"shi",m) and g.save(),"Cannot cast again during recovery, even with remaining energy")
	g=Game.new(g.vault.folder)
	for i in 15: g.combat.tick(g,0.04)
	f=g.s.folk.shi
	check(g.by_id("patch31").hp<hp and f.study.xp.get("gale",0)==1 and not g.s.study.xp.has("gale"),"Real projectile hits after reload and grants only the caster practice")

func research_and_shop():
	var g=fresh()
	var b=g.guild
	var s=g.s
	s.clock=28.1
	var f=s.folk.xia
	f.rations=3
	for i in g.study.NEED: g.study.practice(g,"xia","spike")
	check(not g.study.advanced(g,"xia","spike") and g.accept_plan("xia","research_spike","要去雪园看看。","模拟"),"Practice alone does not replace research")
	var bad=s.duplicate(true)
	bad.folk.xia.jobs.push_front("study_fire")
	check(not g.vault.write(bad),"Reject mixed or forged errands")
	b.run_job(g,"xia",0.04)
	check(not f.study.notes and not g.study.advanced(g,"xia","spike"),"No knowledge while travelling")
	s.x.pos=g.study.SITES.frost[0]
	b.run_job(g,"xia",1.5)
	check(g.study.advanced(g,"xia","spike") and "frost" not in s.study.reads,"Personal field research unlocks the practised spell only for Xia")
	f=s.folk.shi
	f.study.credit=4
	s.reach.credit-=1
	f.rations=2
	check(g.accept_plan("shi","equip_guard","换件轻甲。","模拟") and not f.study.gear,"Equipment is proposed before it is acquired")
	f.actor.pos=g.reach.SITES.smith[0]
	f.study.credit=3
	s.reach.credit+=1
	b.run_job(g,"shi",1.5)
	check(f.lost and not f.study.gear and f.study.credit==3,"Arrival checks the current balance again")
	f=s.folk.tao
	f.study.credit=4
	s.reach.credit-=1
	check(g.accept_plan("tao","equip_guard","铁铺见。","模拟"),"A second traveller makes her own purchase")
	f.actor.pos=g.reach.SITES.smith[0]
	b.run_job(g,"tao",1.5)
	check(f.study.credit==0 and g.study.equipped(g,"tao","guard") and not g.study.equipped(g,"player","guard"),"Equip paid armour in the personal slot")
	var hp=f.actor.hp
	g.combat.harm(g,f.actor,14)
	check(f.actor.hp==hp-10,"The same armour rule reduces real damage")
	check(f.mem.back().get("swap",{}).get("换回")==g.study.GEAR.guard and g.save() and Game.new(g.vault.folder).s.folk==s.folk,"Receipts, advancements and equipment persist")

func shared_book():
	var g=fresh(3)
	var s=g.s
	var b=g.guild
	var f=s.folk.shi
	s.clock=2.1
	check(g.accept_plan("shi","invite_book_reed","一起读月潭风卷？","模拟"),"Choose a book invitation")
	for i in 100:
		g.tick(0.04,Vector2.ZERO,false)
		if b.offered(g,"shi"): break
	var board=Board.new().copy(g,"folk_shi")
	check(b.offered(g,"shi") and b.LABEL.book_reed in board[1][1] and b.join(g,"shi",f.invite_until),"Accept in person with a named destination")
	check(not "reed" in s.study.reads and not g.study.witness(g,"shi","reed"),"No reading remotely or at the invitation")
	var met=false
	for frame in 25*210:
		var a=f.actor
		var dir=Vector2.ZERO if g.in_reach(a.pos,1.3) else g.map.step_to(s.p.pos,a.pos)
		g.tick(0.04,dir,true)
		if "reed" in s.study.reads:
			met=g.in_reach(g.study.SITES.reed[0],4.5) and a.pos.distance_to(g.study.SITES.reed[0])<1
			break
	check(met and "gale" in s.skills and "gale" in f.study.skills and "gale" in f.study.notes and "gale" in s.study.notes,"Both reach the same volume and learn on site")
	check(not g.study.witness(g,"shi","reed") and g.save() and Game.new(g.vault.folder).s.study.reads==s.study.reads,"Reload keeps the reading unique")

func wardrobe():
	var g=fresh()
	var b=g.guild
	var s=g.s
	s.clock=29.0
	var f=s.folk.shi
	s.reach.credit+=f.study.credit
	f.study.credit=0
	g.study.equip(g,"shi","trail")
	g.study.equip(g,"shi","lens")
	var pace=b.speed(s,"shi")
	check(g.accept_plan("shi","wear_trail","这趟带上寻迹铃。","模拟") and g.save(),"A traveller can choose a spare item for the next route")
	f.actor.pos=g.DESK
	b.run_job(g,"shi",1.5)
	check(g.study.equipped(g,"shi","trail") and f.study.credit==0 and f.study.gear.size()==2 and f.trips==0 and f.xp==0 and b.speed(s,"shi")>pace,"Switching changes speed without paying twice or earning a trip")
	check(not b.apprentice.available(g,"wu","equip_shell"),"An undiscovered seal cannot grant armour")
	s.p.pos=g.study.SITES.sun[0]
	g.study.tick(g)
	var sentinel=g.by_id("spectrum")
	check(sentinel!=null and not b.apprentice.available(g,"wu","equip_shell"),"A live sentinel still guards the armour")
	if sentinel==null: return
	g.combat.harm(g,sentinel,500)
	f=s.folk.wu
	f.rations=2
	f.xp=5
	b.remember(g,"wu","lost","遇袭撤回")
	check(g.accept_plan("wu","equip_shell","去找晴岩甲。","模拟") and not f.study.gear,"Defeat opens an option, with no automatic reward")
	f.actor.pos=s.p.pos
	b.run_job(g,"wu",1.5)
	check(g.study.equipped(g,"wu","shell") and not "sun" in s.study.reads and not "shell" in s.reach.gear,"Personal find leaves the player's chest available")

func autonomous():
	var g=fresh()
	# Compare the five solo learning routes with the 3.1 calendar and purses.
	g.s.saga.next=531.0
	# Keep this legacy individual-learning calendar free of freight bids and career reviews.
	for who in g.guild.IDS:
		g.s.society.next[who]=531.0
		g.s.careers[who].due=531.0
	var s=g.s
	var b=g.guild
	var seen={}
	var kinds={}
	var used=false
	for frame in 25*530:
		g.tick(0.04,Vector2.ZERO,false)
		for id in g.People.R.LEGACY:
			var f=s.folk[id]
			if not f.mem: continue
			var e=f.mem.back()
			if e.key in b.apprentice.ACTIONS and not e.key in seen.get(id,[]):
				if id not in seen: seen[id]=[]
				seen[id].append(e.key)
				kinds[e.key.get_slice("_",0)]=true
				print("FIELD ",e.time," ",id," ",e.place," ",e.result," balance=",f.study.credit)
			if e.key.begins_with("cast_") and e.key!="cast_"+g.study.START[id] and not used:
				used=true
				print("FIELD ",e.time," ",id," ",e.place," ",e.result)
		if seen.size()==5 and kinds.size()==4 and used: break
	check(seen.size()==5 and kinds.size()==4,"All five grow independently, including paid lessons, purchases, reading and research")
	check(used and s.p.pos==g.HOME and not s.study.reads and s.skills==["fire"],"An autonomous traveller uses a new spell without giving the player credit")
	check(g.save() and Game.new(g.vault.folder).s.folk==s.folk,"Five independent histories and ongoing decisions survive reload")

func _init():
	proposals()
	lesson_and_combat()
	research_and_shop()
	wardrobe()
	shared_book()
	autonomous()
	print("APPRENTICE31 pass=",passed," fail=",failed)
	quit(1 if failed else 0)
