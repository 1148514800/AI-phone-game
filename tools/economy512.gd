extends SceneTree
# Controlled boundary tests. Only seeded supply, a wound, time, position and
# one blocked sightline are fixtures. All trades and processing use game code.
class World extends "res://expedition.gd":
	var blocked=false
	func clear(a,b):
		return not blocked and super(a,b)

var n=0
var failures=0

func check(ok,what):
	n+=1
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",what)

func fresh():
	var g=World.new("user://ore512-"+Crypto.new().generate_random_bytes(8).hex_encode())
	g.s.begun=true
	return g

func shift(g):
	g.s.clock=g.s.econ.next
	g.supply.tick(g,0.1)

func balanced(g):
	return g.supply.valid(g.s) and g.society.valid(g.s) and g.society.wealth(g)==g.s.society.base and g.People.shell_total(g.s)==g.s.sea.shell_total

func trade():
	var g=fresh()
	var ws=g.supply
	var s=g.s
	var f=s.folk.shi
	var smith=s.econ.shops.smith
	var orders=s.econ.orders
	shift(g)
	f.bag.append_array(["tide","tide","tide"])
	var before=s.duplicate(true)
	check(not ws.furnace(g) and s==before,"no remote sale")
	f.actor.pos=ws.SITES.smith
	g.blocked=true
	check(not ws.furnace(g),"blocked line of sight")
	g.blocked=false
	f.actor.hp-=12
	check(not ws.furnace(g),"wounded seller keeps own supply")
	f.actor.hp+=12
	smith.stock.type=ws.CAP
	check(not ws.furnace(g),"no output space")
	smith.stock.type=2
	smith.stock.ore=1
	check(not ws.furnace(g),"no replacement while ore is stocked")
	smith.stock.ore=0
	var cash=smith.cash
	smith.cash=ws._reserved(s.econ,"smith",true)+1
	before=s.duplicate(true)
	check(not ws.furnace(g) and before==s,"does not spend money committed to an existing bid")
	smith.cash=cash
	g.guild.pending.shi=42
	check(not ws.furnace(g),"pending decision keeps ownership")
	g.guild.pending.erase("shi")
	var credit=f.study.credit
	var contracts=orders.duplicate(true)
	check(ws.furnace(g) and f.bag.count("tide")==2 and smith.stock.ore==1,"person hands one unit to an empty furnace")
	check(f.study.credit==credit+2 and smith.cash==cash-2 and orders==contracts and balanced(g),"both ledgers reconcile and orders stay intact")
	check(not ws.furnace(g) and s.econ.tide512.bought==1,"one purchase before firing")
	check(g.save(),"pending smelt saved")
	g=World.new(g.vault.folder)
	check(g.s.econ==s.econ and not g.supply.furnace(g),"pending smelt survives restart once")
	shift(g)
	check(g.s.econ.tide512.cast==1 and g.s.econ.shops.smith.stock.ore==0 and g.s.econ.made.type==1 and balanced(g),"one ingot becomes one unit of movable type")
	check(g.supply.furnace(g) and g.s.folk.shi.bag==["tide"],"can restock at the next shortage")
	shift(g)
	check(not g.supply.furnace(g) and g.s.econ.tide512.cast==2 and balanced(g),"last emergency unit is retained")
	for pair in [["cast",-1],["cast",3],["cast",1],["last",99],["bought",3],["sellers",{"player":2}],["sellers",{"shi":1}],["sellers",{"shi":2.0}]]:
		var bad=g.s.duplicate(true)
		bad.econ.tide512[pair[0]]=pair[1]
		check(not g.supply.valid(bad),"reject forged smelting entry "+str(pair))
	var legacy=fresh()
	check(not legacy.s.econ.has("tide512") and legacy.save() and not World.new(legacy.vault.folder).s.econ.has("tide512"),"no ledger before first sale")

func depot():
	var g=fresh()
	var s=g.s
	var f=s.folk.shi
	f.actor.pos=g.supply.SITES.home
	f.bag.append_array(["tide","tide","tide"])
	shift(g)
	check(not g.supply.station(g),"no local purchase until a real mine shipment")
	var o=s.econ.orders.filter(func(item):return item.good=="ore").front()
	s.p.pos=g.supply.SITES.home
	check(g.society.command(g,"take_"+str(o.id)) and g.society.command(g,"handoff"),"first shipment loaded")
	s.p.pos=g.supply.SITES.smith
	check(g.society.command(g,"handoff") and s.econ.sent.ore==2,"first ore delivery creates replacement demand")
	var home=s.econ.shops.home
	var cash=home.cash
	var credit=f.study.credit
	var stock=home.stock.ore
	home.cash=g.supply._reserved(s.econ,"home",true)+1
	check(not g.supply.station(g),"home protects other purchase orders")
	home.cash=cash
	g.blocked=true
	check(not g.supply.station(g),"station cannot reach through a wall")
	g.blocked=false
	check(g.supply.station(g) and balanced(g) and not g.supply.station(g),"one physical replacement purchase")
	check(f.study.credit==credit+2 and home.cash==cash-2 and f.bag.count("tide")==2 and home.stock.ore==stock+1,"replacement debits till and credits actual supplier")
	var l=s.econ.tide512
	var ore=s.econ.made.ore
	check(l.station==1 and l.sent==0 and l.cast==0 and g.save(),"one waiting unit saved at home")
	for pair in [["previous_ore",0],["previous_ore",1],["station",-1],["station","one"],["station",2],["station_shift",0],["sent",1],["sent",-1],["cast",1]]:
		var bad=s.duplicate(true)
		bad.econ.tide512[pair[0]]=pair[1]
		check(not g.supply.valid(bad),"reject malformed replacement "+str(pair))
	shift(g)
	check(s.econ.made.ore-ore==1 and s.econ.used.ore==1 and not l.cast and balanced(g),"one less mined and only existing ore fired")
	o=s.econ.orders.filter(func(item):return item.good=="ore").front()
	s.p.pos=g.supply.SITES.home
	check(g.society.command(g,"take_"+str(o.id)) and g.society.command(g,"handoff") and not g.supply.station(g),"bound to next real crate without another purchase")
	g=World.new(g.vault.folder)
	s=g.s
	l=s.econ.tide512
	check(l.sent==0 and not l.cast and g.society.assignment(g,"player").stage=="carry" and balanced(g),"restart while en route")
	check(g.society.command(g,"cancel") and l.sent==0 and l.cast==0 and balanced(g),"cancel restores crate without seller refund or second payment")
	shift(g)
	o=s.econ.orders.filter(func(item):return item.good=="ore").front()
	check(g.society.command(g,"take_"+str(o.id)) and g.society.command(g,"handoff"),"next carrier loads returned material")
	s.p.pos=g.supply.SITES.smith
	check(g.society.command(g,"handoff") and not g.society.command(g,"handoff") and l.sent==1 and l.cast==0 and balanced(g),"actual handoff delivers exactly once")
	g=World.new(g.vault.folder)
	shift(g)
	check(g.s.econ.tide512.cast==1 and g.s.econ.sent.ore==4 and balanced(g),"ordinary firing consumes replacement once")
	shift(g)
	check(g.s.econ.tide512.cast==1 and g.s.folk.shi.study.credit==credit+2 and balanced(g),"no duplicate consumption or payment")

func treatment():
	var g=fresh()
	var s=g.s
	var seller=s.folk.shi
	var patient=s.folk.mi
	var a=patient.actor
	seller.bag.append_array(["tide","tide"])
	a.pos=seller.actor.pos
	check(not g.supply.buy_for_wound(g,"mi"),"healthy traveller will not buy")
	a.hp-=12
	var own=patient.study.credit
	var other=seller.study.credit
	patient.study.credit=2
	check(not g.supply.buy_for_wound(g,"mi"),"leave at least one coin for provisions")
	patient.study.credit=own
	patient.trust.shi=-1
	check(not g.supply.buy_for_wound(g,"mi"),"no sale across a feud")
	patient.trust.erase("shi")
	s.market.team="mi"
	check(not g.supply.buy_for_wound(g,"mi"),"player companion excluded")
	s.market.team=""
	g.blocked=true
	check(not g.supply.buy_for_wound(g,"mi"),"no trade through a wall")
	g.blocked=false
	g.currents.lab.tick(g)
	check(patient.study.credit==own-2 and seller.study.credit==other+2 and balanced(g),"buyer pays seller from own purse")
	check(seller.bag==["tide"] and not patient.bag and a.hp==g.party.max_hp("mi") and s.currents.used59==1,"one powder binds exactly twelve missing health")
	check(g.save() and World.new(g.vault.folder).s.currents.used59==1,"treatment survives restart")
	s.clock+=5
	g.currents.lab.tick(g)
	check(s.currents.used59==1 and seller.bag==["tide"],"no repeat payment after healing")

func provision():
	var g=fresh()
	var s=g.s
	var f=s.folk.mi
	s.folk.shi.bag.append_array(["tide","tide"])
	f.actor.pos=s.folk.shi.actor.pos
	var e={"k":"echo","load511":0,"phase":"walk","signed":false,"lead":"mi","crew":["mi"],"tactic":"spell"}
	s.currents.open=e
	check(not g.supply.provision(g),"adequate spell strength needs no ore")
	e.load511=2
	s.currents.stones.echo="local"
	check(not g.supply.provision(g),"existing ward is counted")
	s.currents.stones.erase("echo")
	e.signed=true
	check(not g.supply.provision(g),"player invitation does not purchase automatically")
	e.signed=false
	check(g.supply.provision(g) and f.bag==["tide"] and s.folk.shi.bag==["tide"],"solo traveller buys for a forecast shortfall")
	check(not g.supply.provision(g) and s.currents.used59==0 and balanced(g),"no repeated purchase or consumption before arrival")
	var row={"n":1,"actors":["mi"],"method":"spell"}
	e.v=0
	s.currents.n=1
	s.currents.book.append(row)
	s.currents.after.echo={"won":true,"v":0}
	g.currents.lab.finish(g,e,["mi"],"spell")
	check(not f.bag and s.currents.used59==1 and s.currents.after.echo.strength==3,"material adds exactly one missing layer")

func salt():
	var g=fresh()
	var s=g.s
	var c=s.sea
	var f=s.folk.xiu
	c.stock=0
	f.shore.aim="freight"
	f.shore.effort=2
	f.shore.steps=["trade","port"]
	f.shore.dest="pool"
	g.sea.folk.arrive(g,"xiu")
	check(f.shore.salt==2 and f.shore.effort==0 and f.shore.dest=="trade","second pan uses a second point of effort on a direct run")
	f.shore.salt=0
	f.shore.effort=2
	f.shore.dest="pool"
	g.sea.folk.arrive(g,"xiu","salt")
	check(f.shore.salt==1 and f.shore.effort==1,"explicit tool sequence keeps its effort budget")
	f.shore.dest="trade"
	f.shore.salt=2
	c.stock=23
	var bank=c.shell_bank
	g.sea.folk.arrive(g,"xiu","sell")
	check(c.stock==23 and f.shore.salt==2 and c.shell_bank==bank and c.ships==0,"full warehouse leaves the whole cargo with its owner")
	c.stock=0
	c.shell_bank-=5
	c.fund+=5
	g.sea.folk.shift(g)
	check(c.fund==0 and c.shell_bank==bank and balanced(g),"urgent shipment is funded even before seasonal departure")
	c.turns=5
	c.stock=24
	c.shell_bank-=5
	c.fund+=5
	g.sea.folk.shift(g)
	check(c.fund==5 and c.shell_bank==bank-5 and balanced(g),"club avoids a purchase that will not fit")

func _initialize():
	trade()
	depot()
	treatment()
	provision()
	salt()
	print("ECONOMY512 checks=",n," failed=",failures)
	quit(int(failures!=0))
