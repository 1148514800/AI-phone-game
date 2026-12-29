extends SceneTree
# Controlled scene placements, actual admissible player inputs, engine movement,
# inventory, combat and save/reload. No provider, never count as blind play.
const Game=preload("res://expedition.gd")
const Voice=preload("res://voice511.gd")
var root_path="user://voyages-"+Crypto.new().generate_random_bytes(8).hex_encode()
# Synthetic transport only. Keep all actual request composition and response checks.
class Channel extends "res://ai.gd":
	func dispatch(game,id,plan,version,context):
		pending={"world_id":game.s.world,"actor_id":id,"request_id":"synthetic","plan_id":plan,"save_epoch":epoch,"version":version,"ttl":8,"context":context.duplicate(true)}
		deadline=Time.get_ticks_msec()+8000
		return true
var page=""
var g
var count=0
var failed=[]

func expect(ok,label):
	count+=1
	if not ok: failed.append(label)
	print("PASS " if ok else "FAIL ",label)

func show_page(value): page=value

func _initialize(): run.call_deferred()

func at(k,i,op):
	var p=g.voyages.points[k][i]
	g.s.p.pos=p
	var name_="voyage_"+k+str(i)
	expect(g.map.open(p) and g.nearby().any(func(row):return row[0]==name_),name_+" in reach")
	g.interact(name_)
	expect(page==name_ and g.voyages.story(g,page)[2].any(func(row):return row[1]=="v_"+op),op+" available")
	g.voyages.action(self,"v_"+op)

func test_player(second):
	g=Game.new(root_path+str(second))
	g.panel.connect(show_page)
	var v=g.voyages
	var s=g.s
	var before=s.water
	page="voyage_kiln1"
	v.action(self,"v_pool")
	expect(s.water==before and not s.voyages.reports,"remote and out of order cannot open spring")
	at("kiln",0,"begin")
	expect(g.target()[1]==v.points.kiln[1] and s.navigation=="voyage","follow the clue, new destination")
	if second:
		at("kiln",1,"pool")
		expect(s.water==before-1 and v.done(s,"kiln")=="pool","spent exactly one water")
		at("kiln",1,"fill")
		expect(s.water==3,"restored spring refills canteen")
	else:
		at("kiln",1,"west")
		expect(not s.voyages.dial and not v.done(s,"kiln"),"wrong dial resets without reward")
		at("kiln",1,"east")
		expect(Game.new(g.vault.folder).s.voyages.dial==1,"save after first gate")
		at("kiln",1,"north")
		expect(v.boost(s) and v.done(s,"kiln")=="flue","warm vent has travel effect")
	var n=s.food
	at("den",0,"begin" if second else "feed")
	if second:
		at("den",1,"fight")
		var mob=g.by_id(v.FOE)
		expect(mob!=null and mob.hp>0,"guard alive, no credit for fight start")
		page="voyage_den1"
		v.action(self,"v_snare")
		expect(not v.done(s,"den"),"cannot claim guard while alive")
		for i in 180:
			if mob.hp<=0: break
			s.p.look=s.p.pos.direction_to(mob.pos)
			g.tick(1.0/30,s.p.look if s.p.pos.distance_to(mob.pos)>1.25 else Vector2.ZERO,true)
		expect(mob.hp<=0 and not s.loot.has(mob.id),"real melee defeat, no invented ore")
		at("den",1,"snare")
		expect(v.done(s,"den")=="snare" and s.food==n,"no food cost to break trap")
	else:
		g.dodge(Vector2.RIGHT)
		g.tick(.04,Vector2.ZERO,false)
		expect(s.voyages.scared and g.target()[1]==v.points.den[0],"dash scares cub; find it at trap")
		for i in 10: g.tick(.04,Vector2.ZERO,false)
		at("den",0,"soothe")
		expect(s.food==n-1 and not s.voyages.scared,"comfort costs no second meal")
		at("den",1,"home")
		expect(v.done(s,"den")=="feed" and not s.voyages.bait,"migration trail reopened without a kill")
	at("post",0,"begin")
	at("post",1,"read")
	if second:
		s.clock=13
		at("post",2,"chart")
		expect(not v.done(s,"post"),"high water hides route from an untrained traveller")
		s.clock=20
		at("post",2,"chart")
	else:
		at("post",2,"dot")
		expect(not v.done(s,"post"),"ship does not acknowledge wrong signal")
		at("post",2,"beacon")
	var price=g.combat.cost(g,"bolt")
	s.p.pos=g.HOME
	expect(price==g.combat.cost(g,"bolt")-(0 if second else 4),"coastal signal affects actual spell price only at sea")
	var result=s.voyages.duplicate(true)
	var again=Game.new(g.vault.folder)
	expect(result.reports.player.size()==3 and again.s.voyages==result and not again.vault.recovered,"three endings survive fresh load")
	var snapshot=g.vault.seq
	page="voyage_post2"
	v.action(self,"v_beacon")
	expect(g.vault.seq==snapshot and result==s.voyages,"duplicate action rejected")
	result.reports.player.den="beacon"
	var bad=s.duplicate(true)
	bad.voyages=result
	expect(not v.valid(bad),"wrong region outcome rejected")

func test_people():
	for id in g.guild.IDS:
		var game=Game.new(root_path+id)
		var s=game.s
		var f=s.folk[id]
		s.clock=710
		s.market.season=4
		f.trips=3
		f.rations=6
		f.at=707
		f.trust.player=2
		var v=game.voyages
		var c=v.proposal(game,id)
		expect(not c.is_empty(),id+" can consider personal route when free")
		if not c: continue
		var job=c.options.keys()[0]
		var m=c.status.inquiry["方法"][job]
		print("PREFERENCE ",id," ",job," ",m," ",c.options.keys())
		expect(v.depart(game,id,job,"本地",c.options[job]),id+" elects feasible route")
		expect(game.save() and Game.new(game.vault.folder).s.folk[id].jobs==f.jobs,id+" route survives cold load")
		var old=s.voyages.duplicate(true)
		f.work=3
		v.arrive(game,id,job)
		expect(not s.voyages.reports.has(id) and f.lost and not s.voyages.methods.has(id),id+" cannot work from afar")
		expect(game.save(),id+" failed trip remains readable")
		old.methods[id]="beacon" if job!="voy_post" else "pool"
		s.voyages=old
		expect(not v.valid(s),id+" settlement mismatch rejected")

func invitation(join,gift=""):
	g=Game.new(root_path+"party"+str(join)+gift)
	var s=g.s
	var b=g.guild
	var f=s.folk.shi
	f.trips=3
	f.rations=4
	s.clock=800
	s.market.season=5
	s.p.pos=f.actor.pos
	f.trust.player=1
	var c=g.voyages.proposal(g,"shi")
	var choice="invite_"+c.options.keys()[0]
	var ai=Channel.new()
	ai.mode="mock"
	ai.supports_agents=true
	ai.supports_goals=true
	ai.supports_dialog=true
	ai.supports_plans=true
	expect(ai.request_plan("shi",g,"","field"),"synthetic request, actual field planner accepts options")
	if ai.pending:
		var r=ai.pending.duplicate(true)
		r.erase("context")
		r.merge({"action":choice,"say":"愿意和我去吗？","source":"mock"})
		expect(ai.invalid_reason(g,r)=="","valid invitation accepted")
		f.rations-=1
		expect(ai.invalid_reason(g,r)!="","stale provision check rejected")
		f.rations+=1
	ai.free()
	expect(choice in c.options and g.council.apply(g,"shi",choice,"愿意和我去吗？","本地","field"),"available invitation, goes through engine")
	b.run_job(g,"shi",.1)
	var until=f.invite_until
	expect(until>s.clock and b.offered(g,"shi"),"encountered traveller")
	if join:
		expect(b.join(g,"shi",until),"accepted real invitation")
	else:
		var food=s.food
		var rations=f.rations
		expect(b.pass_offer(g,"shi",until,gift) and not b.pass_offer(g,"shi",until,gift),"can decline once only")
		if gift=="feed": expect(s.voyages.methods.shi=="feed","alternative accepted on trust and actual food")
		if gift=="food": expect(s.food==food-1 and f.rations==rations+1,"transferred one meal")
	var k=f.mission.trim_prefix("voy_")
	for i in 3600:
		if join: s.p.pos=f.actor.pos
		g.tick(.04,Vector2.ZERO,false)
		if g.voyages.done(s,k,"shi")!="" or f.lost: break
	print("AFTERMATH ",join," ",s.voyages," ",f.jobs," ",f.actor.pos)
	expect(g.voyages.done(s,k,"shi")!="","adventurer completes by movement, without forcing player success")
	expect(s.voyages.links.has("shi")==join and g.voyages.done(s,k)=="","only actual companion gains shared memory, player free to choose")
	expect(g.save() and Game.new(g.vault.folder).s.voyages==s.voyages,"traveller record persisted")

func revisit():
	g=Game.new(root_path+"revisit")
	g.panel.connect(show_page)
	g.s.p.pos=g.reach.SITES.glade[0]
	g.interact("far_glade")
	var gear=g.s.reach.gear.duplicate()
	var book=preload("res://waybook.gd").new()
	expect("far_glade" in g.s.done and "lens" in gear,"first tree visit equips lens")
	expect(["隐树洞 ✓","pin_glade"] in book.copy(g,"way_wood")[2] and book.copy(g,"way_pond")[2][0][1]=="way_pack","no stale clue after discovery")
	g.reach.set_east(g,"glade")
	page=""
	expect(g.nearby().any(func(row):return row[0]=="far_glade" and "已探" in row[1]),"can revisit completed hollow")
	g.interact("far_glade")
	expect(page=="way_glade" and g.s.reach.mark=="" and g.s.reach.gear==gear,"revisit clears pin without reward")

func pending_lamps(expired):
	g=Game.new(root_path+"lamps"+str(expired))
	var s=g.s
	var p=g.council.Intents
	var a=s.folk.xiu.shore
	var peer=p.peer(g,"xiu")
	expect(peer!="" and p.change(g,"xiu","tandem","想核对两处潮灯"),"lamp invitation")
	if peer=="": return
	g.guild.pending[peer]=true
	s.clock+=25 if expired else 1.3
	g.sea.folk.tick(g)
	expect((a.partner==peer)==(not expired),"wait for pending recipient within actual offer TTL "+str(expired))
	expect(p.change(g,peer,"agree","同行")!=expired,"can answer live offer only "+str(expired))

func run():
	pending_lamps(false)
	pending_lamps(true)
	revisit()
	for text in ["我不去，但我保证明天送两份粮。","先缓缓，回头替你带灯油。","我走不开，交给我。","不接，药我会送到。"]:
		expect(Voice.reason(text)=="","decline cannot contract: "+text)
	expect(Voice.reason("我不去，风太大，船会翻。")!="","retain genuine objection")
	test_player(false)
	test_player(true)
	test_people()
	invitation(false)
	invitation(true)
	invitation(false,"food")
	invitation(false,"feed")
	print("VOYAGES512 total=",count," failures=",failed.size())
	quit(int(failed.size()>0))
