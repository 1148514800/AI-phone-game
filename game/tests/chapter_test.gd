extends SceneTree
# Use live travel and combat for the solo repair. Isolated snapshots below
# compare all outcomes and their persistence without replaying a whole chapter.
const Game=preload("res://expedition.gd")
const POS=preload("res://valley.gd").POINTS
var nonce=Crypto.new().generate_random_bytes(8).hex_encode()
var path
var g
var host
var passed=0
var failed=0

class Pages:
	var g
	var page=""
	var ai
	func show_page(id):
		page=id
	func tap(id):
		g.chapter.action(self,id)

func check(ok,task):
	if ok: passed+=1
	else: failed+=1
	print("PASS " if ok else "FAIL ",task)

func open_game():
	g=Game.new(path)
	host=Pages.new()
	host.g=g
	g.panel.connect(host.show_page)

func begin(key):
	path="user://chapter/"+nonce+key
	open_game()

func summit(key,quiet=true):
	begin(key)
	var s=g.s
	if quiet:
		for m in s.monsters:
			if m.id!="briar": m.hp=0
	s.p.pos=POS.frost[0]
	s.done.pipe=true
	s.done.note=true
	g.sample()
	host.show_page("")

func use(site):
	g.interact("garden_"+site)
	check(host.page=="garden_"+site,"at "+site+" opens local controls")

func choose(mode):
	use("gate")
	host.tap("garden_"+mode)
	check(host.page=="garden_"+mode and g.s.garden.mode!=mode,"confirm separately "+mode)
	host.tap("garden_confirm")
	check(g.s.garden.mode==mode and host.page=="garden_after","confirmed "+mode)
	host.show_page("")

func walk(key):
	var dest=POS["garden_"+key][0]
	var steps=0
	while dest.distance_to(g.s.p.pos)>0.68 and steps<700:
		var dir=g.map.step_to(g.s.p.pos,dest)
		if g.enemy(g.s.p.pos,7.2)!=null and g.s.spell_cd<=0: g.spell("fire")
		g.tick(0.04,dir,g.enemy(g.s.p.pos,1.95)!=null)
		if g.s.p.hp<53: g.eat()
		steps+=1
	check(dest.distance_to(g.s.p.pos)<=0.68,"walk "+key+" steps="+str(steps))

func stand(n,hit=false):
	for i in n: g.tick(0.02,Vector2.ZERO,hit)

func compare():
	summit("dry")
	g.s.p.pos=POS.garden_gate[0]
	use("gate")
	host.tap("garden_flow")
	host.tap("garden_confirm")
	check(g.s.garden.lost and g.chapter.rations(g)==5,"flow restores water and disables crops")
	check(g.s.folk.mi.trust.get("player",0)<0 and g.s.folk.xia.trust.get("player",0)>0,"gardener and apprentice react differently")
	g.s.p.pos=POS.garden_bed[0]
	use("bed")
	host.tap("garden_collect")
	check(g.s.garden.seed=="","lost plants cannot be sampled")
	g.s.p.pos=POS.garden_gate[0]
	var rank=g.s.rank
	choose("keep")
	check(g.s.garden.lost and g.s.garden.switches==2 and g.s.rank==rank,"reopen cooling cannot undo loss")
	var trust=g.s.folk.mi.trust.get("player",0)
	choose("flow")
	choose("keep")
	check(g.s.folk.mi.trust.get("player",0)==trust and g.s.folk.xia.trust.get("player",0)==1,"mode cycling cannot farm trust")
	check(g.s.folk.mi.mem.filter(func(e):return e.key=="water").size()==2,"distinct water experiences not duplicated")
	g.s.p.pos=POS.garden_roof[0]
	use("roof")
	host.tap("garden_read")
	host.tap("garden_read")
	open_game()
	check(g.s.garden.charted and g.s.garden.lost and g.s.rank==rank+1,"engraving once after reload")
	check(g.s.folk.mi.trust.get("player",0)==trust and g.s.folk.mi.mem.any(func(e):return e.key=="water" and e.place==POS.garden_gate[0]),"water memory, place and reputation survive reload")
	summit("seed")
	g.s.p.pos=POS.garden_gate[0]
	use("gate")
	host.tap("garden_flow")
	host.tap("garden_seek")
	check(g.target()[1]==POS.garden_bed[0] and g.s.garden.mode=="","take a cutting before deciding")
	g.s.p.pos=POS.garden_bed[0]
	use("bed")
	host.tap("garden_collect")
	g.s.p.pos=POS.garden_gate[0]
	choose("flow")
	open_game()
	check(g.s.garden.seed=="cut" and g.s.garden.lost,"saved cutting survives heat")
	summit("garden")
	g.s.p.pos=POS.garden_gate[0]
	choose("keep")
	check(not g.s.garden.lost and g.chapter.rations(g)==4,"keep preserves plants and returns partial supplies")
	g.s.p.pos=POS.garden_bed[0]
	use("bed")
	host.tap("garden_collect")
	open_game()
	check(g.s.garden.seed=="full" and not g.chapter._grow(g),"full plant sample grants permanent technique once")
	var foe=g.s.monsters[0]
	foe.hp=70
	foe.pos=Vector2(49,15)
	foe.home=foe.pos
	foe.wet=5
	g.dodge(Vector2.LEFT)
	stand(15)
	check(foe.frozen>0,"wet target freezes at end of dodge")
	g.s.p.pos=POS.well[0]
	g.s.food=0
	g.interact("well")
	check(g.s.food==4,"well supplies use current water mode")
	g.s.p.pos=POS.garden_gate[0]
	choose("flow")
	check(g.s.garden.lost and g.s.garden.seed=="full","later loss preserves full technique")

func repair():
	summit("iron",false)
	check(not g.s.joined and g.s.sample and not g.s.garden.clamp,"start solo at frost gauge with live enemies")
	walk("gate")
	use("gate")
	host.tap("garden_split")
	host.tap("garden_confirm")
	check(g.s.garden.mode=="","cannot repair without clamp")
	host.tap("garden_track")
	check(g.target()[1]==POS.garden_shop[0],"maker location pinned")
	walk("shop")
	var boss=g.by_id("briar")
	for j in 1200:
		if boss.hp<=0: break
		if g.s.p.hp<50: g.eat()
		g.spell("fire")
		g.tick(0.04,g.map.step_to(g.s.p.pos,boss.pos),true)
	check(boss.hp==0 and g.s.p.hp>0 and g.s.p.pos.y<35,"defeat frost briar with player attacks")
	walk("shop")
	use("shop")
	host.tap("garden_craft")
	check(g.s.garden.clamp and g.s.garden.relic and not g.chapter._craft(g),"crafted once at workbench")
	walk("nut")
	use("nut")
	host.tap("garden_fix")
	stand(10)
	g.tick(0.02,Vector2.RIGHT,false)
	check(g.chapter.work<0 and not g.s.garden.seal and g.s.garden.clamp,"moving cancels work without cost")
	use("nut")
	host.tap("garden_fix")
	stand(150)
	check(g.s.garden.seal and g.s.garden.clamp,"solo hold complete, clamp not spent yet")
	open_game()
	check(g.s.garden.seal and g.s.garden.clamp,"latch persists")
	walk("gate")
	use("gate")
	host.tap("garden_split")
	g.vault.damaged=true
	host.tap("garden_confirm")
	g.vault.damaged=false
	check(g.s.garden.mode=="" and g.s.garden.clamp and not g.s.garden.mended,"failed write rolls back entire repair")
	check(not g.s.folk.mi.mem.any(func(e):return e.key=="water"),"social memory rolls back too")
	choose("split")
	check(not g.s.garden.clamp and not g.s.garden.lost and g.s.garden.mended and g.chapter.rations(g)==5,"split preserves spring and seed")
	walk("roof")
	use("roof")
	host.tap("garden_read")
	host.tap("garden_depart")
	check(g.s.p.pos==g.HOME and g.s.garden.charted and g.s.pack.has("frost"),"maintenance route preserves sample")
	open_game()
	check(g.s.garden.mode=="split" and g.s.garden.charted and g.s.garden.relic and not g.s.garden.clamp,"chapter ending persists")
	g.s.shots.append({"pos":g.s.p.pos+Vector2.RIGHT,"life":1.0,"v":Vector2.ZERO})
	g.dodge(Vector2.RIGHT)
	stand(1)
	check(g.s.shots.is_empty(),"copper mirror clears incoming thorns on dodge")
	g.s.p.pos=POS.garden_gate[0]
	choose("keep")
	choose("split")
	check(g.s.garden.mended and not g.s.garden.clamp and not g.chapter._craft(g),"repaired junction can be reused but never duplicated")

func security():
	begin("security")
	check(g.map.open(Vector2(52,11)) and not g.map.nav.get_id_path(Vector2i(g.HOME),Vector2i(52,11)).is_empty(),"rival seed reachable without temporary shortcuts")
	g.s.p.pos=POS.garden_gate[0]
	use("gate")
	host.tap("garden_flow")
	check(host.page=="garden_gate" and not g.chapter._water(g,"flow"),"sample required")
	summit("stale")
	g.s.p.pos=POS.garden_gate[0]
	use("gate")
	host.tap("garden_flow")
	g.s.p.pos=g.HOME
	host.tap("garden_confirm")
	check(g.s.garden.mode=="" and not g.chapter._craft(g) and not g.chapter._grow(g),"remote actions rejected")
	g.s.p.pos=POS.garden_shop[0]
	check(not g.chapter._craft(g),"no stealing guarded material")
	stand(108)
	var boss=g.by_id("briar")
	check(boss.root_warn>0 and boss.patch==g.s.p.pos,"briar marks current ground before impact")
	g.save()
	open_game()
	boss=g.by_id("briar")
	check(boss.root_warn>0 and boss.patch==g.s.p.pos,"hazard survives reload")
	boss.frozen=2.0
	stand(1)
	check(boss.root_warn<=0,"freezing cancels root blast")

func _init():
	security()
	compare()
	repair()
	print("CHAPTER pass=",passed," fail=",failed)
	quit(0 if failed==0 else 1)
