extends SceneTree
# State/rollback fixtures only. journey41_run is the separate input-only test.
const World=preload("res://expedition.gd")
var failures=0
var checks=0

func ok(value,label):
	checks+=1
	if not value: failures+=1
	print("PASS " if value else "FAIL ",label)

func fresh():
	return World.new("user://echo41-"+Crypto.new().generate_random_bytes(10).hex_encode())

func _initialize():
	call_deferred("run")

func run():
	var g=fresh()
	var e=g.echo
	var s=g.s
	ok(s.echo.solved.is_empty() and not e.cast(g),"Unknown spell stays locked")
	for k in e.pos:
		var p=e.pos[k]
		print("SITE ",k," ",p)
		ok(g.map.open(p) and p.distance_to(e.SITES[k][0])<=3,"Reachable "+k)
	ok(not e.solve(g,"lamp","song"),"Distance enforced")
	s.p.pos=e.pos.lamp
	ok(not e.solve(g,"lamp","pair"),"Need living ally")
	s.energy=17.0
	ok(not e.solve(g,"lamp","song") and not s.echo.solved,"No free fire")
	s.energy=100.0
	var ai=preload("res://ai.gd").new()
	var prior=g.council.detail(g,"tao","chat","你有什么打算？").status.duplicate(true)
	ok(e.solve(g,"lamp","song") and s.energy==82 and not e.solve(g,"lamp","song"),"Only one lantern reward")
	var live=g.council.detail(g,"tao","chat","你有什么打算？").status
	ok(ai.facts_changed(g,prior,live,"你有什么打算？"),"Discovery invalidates a stale reply about intentions")
	ai.free()
	s.p.pos=e.pos.mirror
	ok(e.solve(g,"mirror","song") and not e.solve(g,"mirror","wash"),"Summoning locks peaceful route")
	var m=g.by_id("nightglass")
	e.mirror_beast(g,m,1.1)
	ok(m.glass_warn>1 and m.glass_at==s.p.pos,"Marked position committed before strike")
	s.p.pos=g.map.safe(m.pos+Vector2(0,3))
	e.mirror_beast(g,m,1.2)
	ok(s.p.hp==100,"Walk out of marked area")
	s.p.pos=m.pos
	e.mirror_beast(g,m,3.0)
	e.mirror_beast(g,m,1.2)
	ok(s.p.hp==81,"Staying inside costs health")
	g.combat.harm(g,m,200,true,"arc")
	ok(m.hp==0 and e.solve(g,"mirror","song") and not s.loot.has(m.id),"Claim scale without standard ore")
	s.p.pos=e.pos.tree
	ok(e.solve(g,"tree","song") and s.echo.solved.tree=="折光","Use another discovery instead of wind")
	s.p.pos=e.pos.choir
	ok(e.solve(g,"choir","song") and s.echo.solved.size()==4,"Independent relic chain complete")
	s.p.pos=Vector2(39,120)
	var point=s.p.pos
	ok(e.cast(g) and s.energy==58,"Pay to leave one mark")
	s.p.cast=0.0
	s.p.pos=Vector2(39,109)
	ok(not e.cast(g) and e.until>0,"No long-range teleport")
	s.p.pos=Vector2(39,116)
	var foe=g.make_enemy("test",Vector2(39,118),false)
	s.monsters.append(foe)
	s.shots.append({"pos":point,"life":0.2,"v":Vector2.RIGHT})
	s.echo.ending="song"
	s.joined=true
	s.x.hp=49
	s.x.pos=point
	ok(e.cast(g) and s.p.pos==point and foe.hp==34 and foe.stagger>1,"Fold back along segment and root target")
	ok(s.shots.is_empty() and s.x.hp==61 and s.x.hurt>=1,"Dispel and heal nearby ally")
	ok(g.save(),"Record relics and cooldown")
	var back=World.new(g.vault.folder)
	ok(back.s.echo==s.echo and back.echo.ready==e.ready and not back.echo.until,"Reopen without stale return point")
	var invalid=s.duplicate(true)
	invalid.echo.solved.tree="熔霜"
	ok(not g.vault.write(invalid),"Reject wrong site proof")
	invalid=s.duplicate(true)
	invalid.echo.cooldown=INF
	ok(not g.vault.write(invalid),"Reject infinite spell cooldown")
	g=fresh()
	e=g.echo
	s=g.s
	s.p.pos=e.pos.mirror
	ok(e.solve(g,"mirror","wash") and s.water==2 and not g.by_id("nightglass"),"Wash instead of fighting")
	s.p.pos=e.pos.tree
	var wealth=g.society.wealth(g)
	ok(e.solve(g,"tree","hire") and s.reach.credit==1 and g.society.wealth(g)==wealth,"Pay actual residents for recovery")
	s.p.pos=g.supply.SITES.home
	var old=s.econ.shops.home.stock.meal
	ok(g.supply.rations(g) and s.reach.credit==0 and s.food==5 and s.econ.shops.home.stock.meal==old-2,"Purchase two unreserved rations")
	ok(not g.supply.rations(g) and g.society.wealth(g)==wealth and g.supply.valid(s),"No duplicate or unpaid handover")
	lease(false)
	lease(true)
	road()
	absent_host()
	print(("FAIL " if failures else "PASS ")+"echo41 checks=",checks," failed=",failures)
	quit(1 if failures else 0)

func lease(carry):
	var g=fresh()
	var s=g.s
	var o=s.econ.orders.front()
	var stock=s.econ.shops[o.src].stock[o.good]
	var cash=s.econ.shops[o.dst].cash
	ok(g.society.command(g,"take_"+str(o.id)),"Accept "+str(carry))
	s.p.pos=g.supply.SITES[o.src]
	if carry: ok(g.society.command(g,"handoff"),"Physical pickup")
	var legacy=s.duplicate(true)
	legacy.clock=610.0
	legacy.erase("echo")
	legacy.econ.erase("lease")
	legacy.society.erase("life")
	ok(g.vault.write(legacy),"Write legacy order without deadline")
	g=World.new(g.vault.folder)
	o=g.society.assignment(g,"player")
	var seconds=240 if carry else 150
	ok(o and g.supply.left(g,o)==seconds,"One full period on 4.0 migration")
	g.s.clock+=seconds-1
	ok(g.save(),"Save order near expiry")
	g=World.new(g.vault.folder)
	s=g.s
	o=g.society.assignment(g,"player")
	ok(o and g.supply.left(g,o)==1,"Reload cannot extend lease")
	s.clock+=1
	s.econ.next=s.clock+30.0
	s.p.pos=g.society.destination(g,o)
	ok(not g.society.command(g,"handoff"),"No expired handoff")
	g.supply.tick(g,0.02)
	ok(not g.society.busy(g,"player") and s.navigation!="freight" and not s.society.pin,"Deadline releases carrier and route")
	ok(s.econ.shops[o.src].stock[o.good]==stock and s.econ.shops[o.dst].cash==cash and s.econ.returned==int(carry),"Exact escrow and stock return")
	ok(not g.supply.cancel(g,o.id) and s.econ.cancelled==1 and g.save() and g.supply.valid(s),"Idempotent expiry and valid accounts")

func road():
	var g=fresh()
	var s=g.s
	var o=s.econ.orders.front()
	var a=g.guild.actor(s,"shi")
	a.pos=g.supply.SITES[o.src]
	ok(g.supply.claim(g,o.id,["shi"]) and g.supply.pickup(g,o.id),"Traveller carries real cargo")
	g.society.refresh(g)
	var food=s.folk.shi.rations
	var trust=s.folk.shi.trust.get("player",0)
	s.p.pos=Vector2(38,112)
	ok(not g.echo.share(g,"shi"),"Remote gift rejected")
	s.p.pos=a.pos
	ok(g.echo.share(g,"shi") and not g.echo.share(g,"shi"),"One roadside gift per courier")
	ok(s.food==2 and s.folk.shi.rations==food+1 and s.folk.shi.trust.player==trust+1,"Actual ration, trust and memory")
	s.p.pos=g.echo.pos.lamp
	ok(g.echo.solve(g,"lamp","song"),"Relic still attainable")
	s.p.pos=a.pos
	ok(g.echo.cast(g) and g.echo.ready==s.clock+8,"Friendly witness shortens recharge")

func absent_host():
	var g=fresh()
	var s=g.s
	s.reach.seed=71
	s.saga.next=800.0
	for i in 2000: g.tick(0.04,Vector2.ZERO,false)
	ok(g.guild.host_away(s) and not g.society.assignment(g,"tao").is_empty(),"A real delivery takes the innkeeper out")
	ok("pipe" in s.folk.xia.known and not "pipe" in s.folk.tao.known and s.folk.xia.mem.any(func(m):return "陶茵在外" in m.result),"No face-to-face report while innkeeper is away")
