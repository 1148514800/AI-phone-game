extends "res://tests/touch_run.gd"
# One fresh offline journey at --fixed-fps 10. Headless fast runs skip scenery and PNGs.
# The controls, their timing and the simulation are identical in movie mode.
const FPS = 10
const GOAL = 1800.0
var acts = {}
var picked = {}
var next_mark = 0
var initial_wealth = 0
var last_at = Vector2.ZERO
var distance = 0.0
var casts = {}
var captures = {}
var chapter = ""
var stationary=0.0
var longest_stop=0.0
var watching=0.0
var last_clock=0.0

func tick(n=1):
	for i in n:
		frames+=1
		await process_frame
		var moved=last_at.distance_to(g.s.p.pos)
		if moved<1.0: distance+=moved
		last_at=g.s.p.pos
		var elapsed=g.s.clock-last_clock
		last_clock=g.s.clock
		if g.guild.watch!="": watching+=elapsed
		if moved<0.001 and g.guild.watch=="" and not attacking and elapsed>0.0:
			stationary+=elapsed
			longest_stop=maxf(stationary,longest_stop)
		else: stationary=0.0
		if g.s.clock>=next_mark:
			print("CHECKPOINT t=",snappedf(g.s.clock,0.1)," frame=",frames," chapter=",chapter," pos=",last_at," distance=",roundi(distance)," hp=",g.s.p.hp," skills=",g.s.skills," credit=",g.s.reach.credit," freight=",g.s.society.trips.player," saga=",g.s.saga.completed)
			next_mark+=60
		if g.s.clock>GOAL+300 or frames>41000 or g.vault.failed or app.page=="lost" or app.paused:
			fail("interruption, save error or timeout")
			await process_frame

func has(id):
	return app.hud.hits.any(func(h):return h[1]==id)

func fail(reason):
	print("DIAGNOSTIC frame=",frames," clock=",g.s.clock," notice=",app.message," hp=",g.s.p.hp," food=",g.s.food," energy=",g.s.energy," buttons=",app.hud.hits.map(func(h): return h[1])," sites=",g.nearby())
	super.fail(reason)

func tap(id):
	if not has(id):
		fail("missing button "+id)
		await tick()
		return
	acts[id]=acts.get(id,0)+1
	await super.tap(id)

func picture(label):
	if captures.has(label): return
	captures[label]=frames
	print("scene ",label," t=",snappedf(g.s.clock,0.1)," frame=",frames," p=",g.s.p.pos," page=",app.page," hp=",g.s.p.hp)
	if not fast:
		var img=root.get_texture().get_image()
		if img.save_png(ProjectSettings.globalize_path(capture_dir)+label+".png")!=OK: fail("capture "+label)
		snaps+=1

func view(label,seconds=2.0):
	await tick(ceili(seconds*FPS*0.55))
	picture(label)
	await tick(ceili(seconds*FPS*0.45))

func open(id,label="",seconds=1.8):
	await tap(id)
	if label!="": await view(label,seconds)
	elif app.page!="": await tick(10)

func play():
	capture_dir="res://../tmp/journey41/screens/"
	if not fast: DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(capture_dir))
	app=load("res://main.tscn").instantiate()
	app.snapshot_path=ProjectSettings.globalize_path("res://../tmp/journey41/save-"+script_id)
	root.add_child(app)
	g=app.g
	if fast:
		root.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_KEEP
		if DisplayServer.get_name()=="headless": app.land.visible=false
	if g.s.get("begun",false) or app.page!="title" or app.ai.mode!="": return fail("expected fresh offline title")
	g.s.reach.seed=71
	initial_wealth=g.society.wealth(g)
	print("START engine=",Engine.get_version_info().string," seed=",g.s.reach.seed," viewport=",app.get_viewport_rect().size," fast=",fast)
	await view("00-title",2.5)
	await tap("begin")
	await view("01-inn",1.4)
	await journey()
	print("CHECK END ",g.s.clock," frames=",frames," elapsed=",last_clock," watching=",watching," longest_stop=",longest_stop," ore=",picked.size()," taps=",acts.values().reduce(func(a,b): return a+b,0))
	app.queue_free()
	await process_frame
	quit()

func journey():
	await departure()
	await waterworks()
	await garden()
	await bounty(1)
	await company()
	await trade_route()
	await forest()
	await deep()
	await open("study_next","95-page")
	await bounty(2)
	await march()
	if g.s.clock<1550: await merchants()
	if g.s.clock<1570: await march()
	pace=clampf(58.0/maxf(60,1795-g.s.clock),0.33,0.74)
	await bounty(3)
	await epilogue()


var pace=0.48
var rotation=0
var elite_seen={}

func defend():
	var s=g.s
	var foe=g.enemy(s.p.pos,6.3)
	fight(foe!=null and g.near(foe.pos,1.95))
	if s.p.hp<57 and s.meal_cd<=0 and s.food: await tap("eat")
	if not foe: return
	if foe.elite and not elite_seen.has(foe.id):
		elite_seen[foe.id]=true
		picture("duel-"+foe.id)
	if s.spell_cd>0 or s.p.cast>0 or s.roll>0: return
	var bar=g.study.bar(g)
	var key=bar[rotation%bar.size()]
	if foe.id=="gate": key="fire"
	if foe.id=="briar" and "fire" in bar: key="fire"
	if s.energy>=g.combat.cost(g,key) and has(key):
		await tap(key)
		if s.spell_cd>0:
			rotation+=1
			casts[key]=casts.get(key,0)+1
			if casts[key]==1: picture("magic-"+key)

func go(dest,speed=0.0):
	var start=g.s.clock
	while not g.in_reach(dest,0.69):
		if g.s.clock>start+120 or app.page!="" or not g.map.open(dest):
			fail("path to "+str(dest))
			await tick()
			return
		var d=g.map.step_to(g.s.p.pos,dest)
		steer(d*(speed if speed>0 else pace))
		await defend()
		await tick()
	stop()
	await tick(3)

func clear_path(radius=6.2):
	var start=g.s.clock
	while g.enemy(g.s.p.pos,radius)!=null:
		if g.s.clock>start+32:
			fail("encounter timed out")
			await tick()
			return
		var foe=g.enemy(g.s.p.pos,radius)
		steer(g.map.step_to(g.s.p.pos,foe.pos)*0.85 if not g.near(foe.pos,1.3) else Vector2.ZERO)
		await defend()
		await tick()
	stop()
	await tick(2)

func visit(key,label="",seconds=2.0):
	var p=g.Valley.POINTS[key][0]
	await go(p)
	await clear_path()
	await go(p)
	await use_site(key)
	if label!="": await view(label,seconds)
	elif app.page!="": await tick(14)

func inspect(key,label=""):
	await visit(key,label)
	if app.page!="": await tap("close")

func loot():
	var keys=g.s.loot.keys()
	for id in keys:
		if g.near(g.s.loot[id],7):
			await go(g.s.loot[id])
			await use_site(id)
			picked[id]=g.s.clock
			await tick(7)

func freeze(label):
	for i in 120:
		if g.s.energy>=30 and g.s.p.cast<=0: break
		await tick()
	await tap("water")
	await tick(8)
	await tap("ice")
	await view(label,0.8)

func departure():
	chapter="双人寻泉"
	await open("guild","02-guild")
	await open("ledger","03-contracts")
	await open("ledger_groups")
	await open("ledger_found")
	await open("ledger_invite_shi","04-found")
	if not "shi" in g.society.org(g,"player").members: return fail("charter")
	await tap("close")
	await go(g.CAMP,0.9)
	await use_site("xia")
	await open("study_peer_xia","05-peer")
	await open("teach_xia_player_learn_spike","06-spike")
	await open("study_exchange")
	await open("teach_player_xia_learn_fire","07-share")
	await tap("close")
	await use_site("xia")
	await open("pact","08-pact")
	await open("invite")
	await tap("join")
	if not g.s.joined: return fail("pact")
	await open("guild")
	await open("quests","09-herbs")
	await tap("quest_herb")
	await echo_site("lamp")
	await go(Vector2(39,114))
	await clear_path()
	await loot()
	await inspect("sign","10-sign")
	await go(Vector2(39,107))
	await freeze("11-ford")
	await inspect("storm","12-storm")
	await go(Vector2(33,91))
	await clear_path()
	await loot()
	await go(g.guild.PLOT)
	await clear_path()
	await go(g.guild.PLOT)
	await use_site("guild_herb")
	await view("13-herbs")
	await inspect("cache","14-cache")
	await inspect("wind","15-wind")
	await open("study_magic")
	await open("focus_gale","16-loadout")
	await open("slot_1")
	await tap("close")
	await echo_site("mirror")
	await go(Vector2(22,100))
	await view("17-west-bridge",1.2)
	await visit("desk","18-delivery")
	await tap("deliver")
	if not g.s.market.elixir: return fail("herb")
	await visit("desk")
	if has("forge"): await open("forge","19-engrave")
	else: await tap("close")
	await open("guild")
	await open("quests")
	await tap("quest_map")

func waterworks():
	chapter="铜管与绞盘"
	await inspect("well")
	await go(Vector2(39,107))
	await freeze("20-cross")
	await go(Vector2(48,92))
	await clear_path()
	await loot()
	await go(Vector2(54,88))
	await view("21-scout",1.8)
	await inspect("pipe","22-clue")
	await loot()
	await go(Vector2(56,79))
	await clear_path()
	await loot()
	if not g.s.done.has("valve") and g.s.lever=="":
		await visit("valve","23-valve")
		await tap("assist" if has("assist") else "handle")
	for i in 105:
		if g.s.done.has("valve"): break
		await tick()
	if not g.s.done.has("valve"): return fail("bridge")
	await go(Vector2(54,69))
	await view("24-bridge",1.1)
	await inspect("camp","25-camp")
	await go(Vector2(35,61))
	await inspect("note","26-log")
	await go(Vector2(13,68))
	await clear_path()
	await go(Vector2(13,78))
	await inspect("spring")
	await inspect("sign2","27-roads")
	await go(Vector2(39,100))
	await freeze("28-homeward")
	await visit("desk","29-evidence")
	await tap("deliver")
	await visit("desk")
	if has("forge"): await tap("forge")
	else: await tap("close")
	await visit("desk")
	await tap("rest")
	if not g.s.done.has_all(["quest_map","quest_herb","pipe","valve","note"]): return fail("evidence")


func echo_site(key):
	await open("rumors","trail-"+key,2.4)
	await tap("trail_"+key)
	var p=g.echo.at(g,key)
	await go(p)
	await clear_path()
	await go(p)
	for n in 2:
		await use_site("echo_"+key)
		await view("echo-"+key+"-"+str(n),2.8)
		await tap("song_"+key)
		if app.page!="":
			await view("echo-"+key+"-result")
			await tap("close")
		if key in g.s.echo.solved: break
		await tick(10)
		if key=="mirror":
			picture("echo-nightglass")
			steer(Vector2.UP)
			await tap("dash")
			stop()
			await tick(4)
			await duel("nightglass")
		await clear_path(8)
		await go(p)
	if key not in g.s.echo.solved: return fail("echo "+key)
	await view("echo-"+key+"-solved",1.3)
	if key=="lamp" and has("echo_cast"):
		await tap("echo_cast")
		await go(Vector2(45,120),0.75)
		picture("echo-leave")
		await tap("echo_cast")
		picture("echo-cast")
		if g.echo.trace_until<=g.s.clock: return fail("moon return")
		await tick(12)
	if key=="choir":
		await open("rumors","echo-ending",3.0)
		await tap("letter_song")
		await view("echo-letter")

func rune(site):
	var p=g.study.SITES[site][0]
	await go(p)
	await clear_path()
	await go(p)
	await use_site("rune_"+site)
	await view("rune-"+site,2.2)
	await tap("read_"+site)
	if site not in g.s.study.reads: return fail("reading "+site)
	await tick(16)

func duel(id):
	var m=g.by_id(id)
	if m==null: return fail("missing boss "+id)
	var start=g.s.clock
	while m.hp>0:
		if g.s.clock>start+52: return fail("boss "+id)
		var d=g.s.p.pos.distance_to(m.pos)
		var dir=g.map.step_to(g.s.p.pos,m.pos) if d>1.4 else Vector2.ZERO
		if (m.warn>0 and m.warn<0.29) or (m.get("root_warn",0)>0 and m.root_warn<0.43 and g.near(m.patch,2.1)):
			var side=g.s.p.pos.direction_to(m.pos).orthogonal()
			if not g.clear(g.s.p.pos,g.s.p.pos+side*3): side=-side
			steer(side)
			if g.s.dodge<=0 and g.s.energy>=16: await tap("dash")
		else: steer(dir*0.72)
		await defend()
		await tick()
	stop()
	await view("victory-"+id,1.2)
	await loot()

func garden():
	chapter="盛夏雪园"
	await open("map","30-atlas")
	await tap("close")
	await go(Vector2(39,107))
	await freeze("31-ice")
	await go(Vector2(36,76))
	await freeze("32-ice")
	await go(Vector2(36,68))
	await go(Vector2(39,63))
	await clear_path()
	await inspect("camp")
	await inspect("berry","33-berry")
	await go(Vector2(51,39))
	await inspect("leak","34-spring")
	await go(Vector2(30,36))
	await freeze("35-glacier")
	await go(Vector2(30,30))
	await inspect("vent","36-pressure")
	await freeze("37-vent")
	await visit("frost","38-sample")
	await tap("take")
	await view("39-sample")
	await tap("close")
	await visit("garden_gate","40-split")
	await open("garden_split","41-repair")
	await tap("garden_track")
	await go(Vector2(30,19))
	await duel("briar")
	await visit("garden_shop","42-mirror")
	await tap("garden_craft")
	await visit("garden_nut","43-clamp")
	await tap("garden_fix")
	await view("44-fix",3.2)
	await rune("frost")
	await visit("garden_gate")
	await open("garden_split","45-restore")
	await open("garden_confirm","46-results")
	await tap("close")
	await visit("garden_bed")
	await open("garden_collect","47-flowers")
	await visit("garden_roof")
	await open("garden_read","48-summit",2.8)
	await tap("close")
	await duel("watcher")
	await inspect("view","49-snow")
	await rune("moon")
	await inspect("plume","50-plume")
	await open("study_magic")
	await open("study_gear")
	await open("focus_arc","51-arc")
	await tap("close")
	await go(Vector2(51,34))
	await go(Vector2(54,67))
	await go(Vector2(54,78))
	await go(Vector2(39,100))
	await freeze("52-thaw")
	await go(g.DESK)
	await view("53-return",1.4)
	await visit("desk")
	await open("joint","54-settlement",3.0)
	await tap("learn_ice")
	await visit("desk")
	if has("forge"): await tap("forge")
	else: await tap("close")
	await open("journal","55-journal")
	await tap("close")
	var s=g.s
	if not (s.paid and s.share and s.field_kit and s.garden.charted and s.garden.mended and s.garden.seed=="full"): return fail("snow garden")

func bounty(n):
	chapter="悬赏"+str(n)
	await visit("desk")
	await tap("rest")
	await visit("desk","bounty-"+str(n))
	await tap("bounty")
	if g.s.hunt!=n or g.s.hunt_state!="active": return fail("new bounty")
	if n==1:
		await go(Vector2(22,110))
		await go(Vector2(22,97))
	elif n==2:
		await go(Vector2(39,107))
		await freeze("ford-bounty")
		await go(Vector2(54,76))
		await go(Vector2(54,65))
	else:
		await go(Vector2(39,107))
		await freeze("ford-final")
		await go(Vector2(36,76))
		await freeze("bridge-final")
		await inspect("camp")
		await go(Vector2(51,35))
	await duel(g.s.hunt_target)
	if g.s.hunt_state!="won": return fail("bounty win")
	if n==3 and g.s.clock<1690:
		await inspect("garden_gate","summit-gate")
		await inspect("garden_bed","summit-life")
		await inspect("garden_roof","summit-scroll")
		await go(Vector2(51,35))
	if n>1: await go(Vector2(54,76))
	await go(Vector2(39,100))
	await freeze("home-"+str(n))
	await visit("desk","reward-"+str(n))
	await tap("bounty")
	if g.s.hunt_state!="": return fail("reward")
	if g.s.power<3 and g.ore()>=2:
		await visit("desk")
		await tap("forge")

func company():
	await open("team","56-partner")
	await open("roles")
	await tap("leave")
	if g.s.joined: return fail("still joined")
	await open("guild")
	await open("ledger")
	await open("ledger_market","57-market")
	await open("ledger_groups","58-group")
	await open("ledger_invest","59-invest")
	await open("ledger_books")
	await open("ledger_clubs","60-clubs")
	await tap("close")
	print("STOCK ",g.s.econ.orders," saga ",g.s.saga.event)


var cargo=[]
func freight(goods,label):
	var job={}
	for good in goods:
		for order in g.s.econ.orders:
			if order.stage=="open" and order.good==good:
				job=order
				break
		if job: break
	if not job:
		print("No open order for ",goods," at ",g.s.clock)
		return false
	var num=str(job.id)
	await open("guild")
	await open("ledger")
	await open("ledger_row_"+num,label+"-order")
	await tap("ledger_take_"+num)
	await go(g.supply.SITES[job.src])
	await use_site("freight")
	if job.stage!="carry": return fail("loading")
	await view(label+"-load",1.2)
	var count=g.s.society.trips.player
	if job.src=="home":
		await open("map",label+"-route")
		await open("atlas_zoom",label+"-world")
		await tap("close")
		await go(g.reach.SITES.post[0])
		if "far_caravan" not in g.s.done:
			await east("caravan","61-caravan")
			await tap("close")
		else:
			await east("post",label+"-ride")
			await tap("ride_pier")
		await go(g.reach.SITES.pier[0])
		await view(label+"-town",1.2)
	elif job.dst=="home":
		await east("pier",label+"-return")
		await tap("ride_post")
	await go(g.supply.SITES[job.dst])
	await use_site("freight")
	if g.s.society.trips.player!=count+1 or g.society.assignment(g,"player"): return fail("no freight payout")
	cargo.append(job.good)
	print("DELIVERED ",g.s.society.contracts.front())
	await view(label+"-payout")
	return true

func east(key,label=""):
	var p=g.reach.SITES[key][0]
	await go(p)
	await clear_path()
	await go(p)
	await use_site("far_"+key)
	if app.page!="way_"+key: return fail("visit "+key)
	if label!="": await view(label,2.3)
	else: await tick(11)

func trade_route():
	chapter="灯河行商"
	await convoy()
	await freight(["ore","meal"],"outward")
	if g.s.p.pos.x<55 and not cargo:
		await east("caravan","61-caravan")
		await tap("close")
	await freight(["type"],"type")
	await freight(["book"],"book")
	await open("guild")
	await open("ledger")
	await open("ledger_books")
	await open("ledger_paid","62-paid")
	await open("ledger_clubs","63-dividend")
	await open("ledger_careers")
	for key in ["shi","tao"]:
		await open("ledger_person_"+key,"career-"+key)
	await tap("close")
	await go(g.DESK)
	await visit("desk")
	await tap("rest")
	if not await freight(["meal","ore"],"second"):
		await east("post","64-station")
		await tap("ride_pier")
	await east("hall","65-hall")
	await tap("take_pump")
	await east("tutor","66-tutor")
	await tap("learn_quake30")
	if "quake" not in g.s.skills: return fail("tuition")
	await open("study_magic")
	await open("focus_quake")
	await open("slot_0","67-quake")
	await tap("close")
	await east("smith","68-smith")
	if g.s.reach.credit>=4: await tap("buy_guard")
	else: await tap("close")
	await east("inn","69-inn")
	if g.s.reach.credit>=1: await tap("far_rest")
	else: await tap("close")

func gather(i):
	var pos=g.reach.HERBS[i]
	if pos not in g.reach.gather_spots(g): return
	await go(pos)
	await clear_path()
	await go(pos)
	await use_site("herb_"+str(i))
	await tick(11)

func forest():
	chapter="鸣铃林"
	await east("gate","70-road")
	await tap("pin_campfire")
	await east("campfire","71-flame")
	await tap("far_rest")
	await east("reed","72-reeds")
	await tap("close")
	await gather(0)
	await echo_site("tree")
	await go(Vector2(100,80))
	await clear_path()
	await loot()
	await east("hive","73-hive")
	await tap("pin_mill")
	await east("mill","74-pump")
	await tap("flow_wood")
	await view("75-flow")
	await rune("ember")
	await open("study_magic")
	await open("focus_fire","76-mastery")
	await open("focus_gale")
	await tap("find_reed")
	await gather(3)
	await east("pond","77-manuscript")
	await tap("pin_glade")
	await rune("reed")
	await gather(2)
	await east("glade","78-lens")
	await tap("close")
	await open("study_magic")
	await open("study_gear")
	await open("focus_lens","79-kit")
	await tap("close")
	await gather(1)
	await east("campfire")
	await tap("ride_pier")
	await east("hall","80-pay")
	await tap("far_pay")
	await east("hall")
	await tap("take_bell")
	await east("smith")
	if g.ore()>=1 and g.s.reach.herbs>=2: await tap("make_blade")
	else: await tap("buy_blade")
	await east("inn","81-sale")
	await tap("far_sell")
	await east("inn")
	await tap("far_rest")
	await east("pier","82-wagon")
	await tap("ride_campfire")

func deep():
	chapter="沉钟地宫"
	await east("steps","83-stairs")
	await tap("pin_mouth")
	await east("mouth","84-lift")
	await tap("close")
	await east("rift","85-rift")
	await tap("pin_"+g.reach.order(g.s.reach)[0])
	await rune("spark")
	await echo_site("choir")
	for id in g.reach.order(g.s.reach):
		await east(id,"86-"+id)
		if has("far_tune"): await tap("far_tune")
		else: await tap("close")
		if id=="east":
			await rune("basalt")
			await go(g.study.SITES.sun[0])
			await duel("spectrum")
			await rune("sun")
	await east("bell","87-bell")
	await tap("far_ring")
	await view("88-resonance")
	await east("vault","89-vault")
	await tap("close")
	await open("study_magic")
	await open("focus_bolt","90-advanced")
	await open("study_gear")
	await open("focus_shell","91-armor")
	await tap("close")
	await east("mouth")
	await tap("ride_pier")
	await east("hall","92-commission")
	await tap("far_pay")
	await open("journal")
	await open("way_index","93-world")
	await open("way_pack","94-souvenirs")
	await tap("close")
	if not await freight(["book"],"return"):
		await east("pier")
		await tap("ride_post")
	await go(g.DESK)
	if not g.s.reach.book or not g.s.done.has_all(["paid_pump","paid_bell"]) or g.s.study.reads.size()!=7: return fail("eastern findings")
	print("EASTERN ",g.s.clock," gear=",g.s.study," freight=",cargo," orders=",g.s.econ.orders," spells=",casts)


func convoy():
	for job in g.s.econ.orders:
		if not job.crew or "player" in job.crew: continue
		var num=str(job.id)
		await open("guild")
		await open("ledger")
		await open("ledger_row_"+num,"caravan-"+num)
		await tap("ledger_watch_"+num)
		var start=g.s.clock
		while g.supply.order(g,job.id) and g.s.clock<start+42:
			if job.stage=="carry" and g.s.clock>start+2: picture("watch-"+num)
			await tick()
		print("CONVOY #",num," time=",g.s.clock-start," complete=",not g.supply.order(g,job.id))
		await tap("watch_end")
		return


func march():
	chapter="公会讨伐"
	var q=g.s.saga
	var start=g.s.clock
	var before=q.completed
	var watched={}
	await visit("desk")
	await tap("rest")
	# Look for a newly posted job while shadowing people out on expeditions.
	while (not q.event or g.tales.all_fallen(g)) and g.s.clock<start+90:
		var candidates=g.guild.IDS.filter(func(id): return id not in watched and (g.s.folk[id].jobs or g.society.busy(g,id) or g.tales.member(g,id)))
		if not candidates:
			await inspect("well")
			break
		var id=candidates.front()
		watched[id]=true
		await open("guild")
		await open("folk_"+id,"life-"+str(before)+"-"+id)
		if not has("observe"):
			await tap("close")
			continue
		await tap("observe")
		var limit=g.s.clock+31
		var anchor=g.guild.actor(g.s,id).pos
		var moved=g.s.clock
		while g.s.clock<limit and (not q.event or g.tales.all_fallen(g)):
			var now=g.guild.actor(g.s,id).pos
			if anchor.distance_to(now)>0.9:
				moved=g.s.clock
				anchor=now
			if g.s.clock>moved+3: break
			if g.s.clock>limit-28: picture("observe-"+str(before)+"-"+id)
			await tick()
		await tap("watch_end")
	await go(g.DESK)
	if not q.event or g.tales.all_fallen(g): return
	var e=q.event
	var label="saga-"+str(e.serial)
	await open("guild")
	await open("saga",label+"-offer")
	for id in g.guild.IDS:
		if has("saga_lead_"+id): await open("saga_lead_"+id)
	if has("saga_depart"):
		await view(label+"-roster")
		await tap("saga_depart")
	elif has("saga_join"):
		await tap("saga_join")
	else: await tap("saga_track")
	print("MARCH ",e," ",q.team)
	var phase=""
	var since=g.s.clock
	while q.event==e and g.s.clock<since+125:
		var t=q.team
		var stage=t.get("phase","solo")
		if stage!=phase:
			phase=stage
			picture(label+"-"+phase)
		var goal=e.at
		if stage=="return": goal=g.DESK
		elif stage=="prep" and t.get("player",false): goal=g.DESK
		else:
			for key in e.foes:
				var m=g.by_id(key)
				if m and m.hp>0:
					goal=m.pos
					break
		if not g.in_reach(goal,1.4):
			steer(g.map.step_to(g.s.p.pos,goal)*0.76)
		else: stop()
		await defend()
		await tick()
	stop()
	await tick(4)
	await go(g.DESK)
	await open("guild")
	await open("saga")
	await open("saga_story",label+"-history",2.6)
	if has("saga_next"): await open("saga_next",label+"-terms")
	await tap("close")
	print("AWARDS ",q.chronicle.front())

func merchants():
	chapter="书坊和客栈"
	await convoy()
	if not await freight(["ore","meal"],"furnace"):
		await east("post")
		await tap("ride_pier")
	await freight(["type"],"press")
	await east("smith","96-bell")
	await tap("buy_trail")
	await open("study_magic")
	await open("study_gear")
	await open("focus_trail","97-trail")
	await tap("close")
	await east("pier")
	await tap("ride_campfire")
	await go(g.reach.SITES.reed[0])
	await gather(0)
	await gather(3)
	await east("mill","98-wheel")
	await tap("pin_hall")
	await gather(2)
	await gather(1)
	await east("hall","99-supply")
	if has("offer_medicine"): await tap("offer_medicine")
	elif has("offer_supply") and g.s.food>=2: await tap("offer_supply")
	else: await tap("close")
	await east("inn","100-harvest")
	if g.s.reach.herbs>0 and g.s.society.inn.cash>=2: await tap("far_sell")
	else: await tap("close")
	await east("smith")
	if "guard" not in g.s.reach.gear and g.ore()>0 and g.s.reach.herbs>=2: await tap("make_guard")
	else: await tap("close")
	await open("study_magic")
	await open("study_gear")
	await open("focus_lens")
	await open("equip_lens","101-focus")
	await tap("close")
	if not await freight(["book"],"workshop"): await go(g.DESK)
	await open("guild")
	await open("ledger")
	await open("ledger_market","102-market")
	await open("ledger_books","103-books")
	await tap("close")

func epilogue():
	pace=0.56
	if g.s.clock<1720: await march()
	chapter="行会归档"
	if g.s.clock<1760: await convoy()
	if g.s.clock<1760:
		if not await freight(["meal","ore"],"supplies"):
			await east("post")
			await tap("ride_pier")
		if not await freight(["book"],"lessons"): await go(g.DESK)
	if g.s.clock<1798:
		await go(g.echo.at(g,"lamp"))
		await use_site("echo_lamp")
		await open("rumors","104-letter")
		await tap("close")
		await inspect("well")
		await go(g.CAMP)
		await go(g.DESK)
	if g.s.clock<GOAL:
		await go(g.reach.SITES.post[0],0.4)
		await go(g.DESK,0.4)
	if g.s.clock<GOAL:
		await convoy()
	if g.s.clock<GOAL:
		await go(g.guild.PLOT)
		if g.s.market.patch>0 and "herb" not in g.s.market.pocket: await use_site("guild_herb")
		await go(g.DESK)
	await open("guild")
	await open("ledger")
	await open("ledger_books")
	await open("ledger_paid","105-payments")
	await open("ledger_careers")
	for who in ["wu","mi","xia"]:
		await open("ledger_person_"+who,"career-"+who)
	await open("ledger_groups")
	await open("ledger_invest","106-charter")
	var s=g.s
	var replay=g.vault.restore()
	print("SCENES ",captures.size()," idle=",longest_stop," watch=",watching," secret=",s.echo.solved.size())
	print("SUMMARY elapsed=",s.clock," cargo=",cargo," casts=",casts," readings=",s.study.reads," growth=",s.study.xp," charter=",g.society.org(g,"player")," echo=",s.echo," economy=",g.society.wealth(g)," start=",initial_wealth," life=",s.society.life," ledger=",s.society.trips," distance=",distance)
	if not replay or replay.clock!=s.clock or replay.echo!=s.echo or replay.study!=s.study or replay.society!=s.society: return fail("restore")
	await tap("close")
	await open("journal","107-journal")
	await tap("close")
	await open("pause","108-finale",3.2)
	if s.clock<GOAL or s.echo.ending!="song" or s.hunt!=3 or s.hunt_state!="" or casts.size()!=5 or not cargo or g.society.wealth(g)!=initial_wealth or s.events.any(func(e):return e.id=="return") or app.ai.mode!="": return fail("journey incomplete")
	print("PASS journey41 one fresh offline touch journey. game_s=",s.clock," frames=",frames," shots=",snaps," contracts=",cargo.size()," notices=",s.saga.completed)

