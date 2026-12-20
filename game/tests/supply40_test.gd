extends SceneTree
# Offline economic unit tests. The fake payee records only the money crossing
# the boundary. Recruitment, navigation and sharing are exercised in world tests.
const Supply=preload("res://supply.gd")
class Payee:
	func pay(g,o):
		g.s.paid_out+=o.fee

class World:
	var guild=preload("res://guild.gd").new()
	var study=preload("res://study.gd").new()
	var supply=Supply.new()
	var society=Payee.new()
	var save_next=false
	var blocked=false
	var s={"clock":0.0,"p":{"pos":Vector2.ZERO,"hp":100},"folk":{},"food":0,
		"skills":["fire"],"reach":{"alarm":0,"flow":"","worn":""},"paid_out":0}
	func _init():
		for id in guild.IDS:
			s.folk[id]={"rations":0,"actor":{"pos":Vector2.ZERO,"hp":100}}
		s.x=s.folk.xia.actor
		study.setup(self)
		supply.setup(self)
	func clear(_a,_b):
		return not blocked
	func shift():
		s.clock+=Supply.PERIOD
		supply.tick(self,Supply.PERIOD)
	func haul(o):
		s.p.pos=Supply.SITES[o.src]
		if not supply.claim(self,o.id,["player"]) or not supply.pickup(self,o.id): return false
		s.p.pos=Supply.SITES[o.dst]
		return supply.deliver(self,o.id)

var checks=0
var failed=0
func check(ok,message):
	checks+=1
	if not ok: failed+=1
	print("PASS " if ok else "FAIL ",message)

func balanced(g):
	var a=g.supply.totals(g)
	return Supply.valid(g.s) and a.earned==g.s.paid_out and a.shops+a.escrow+a.residents+a.earned+a.purchases-a.spent==Supply.CAPITAL

func manifest(g,k):
	for o in g.s.econ.orders:
		if o.good==k: return o
	return {}

func shipping():
	var g=World.new()
	var b=g.supply
	var e=g.s.econ
	check(balanced(g) and e.orders.size()==4 and e.orders[0].src=="home","Four funded notices, first pickup at home")
	var ore=manifest(g,"ore")
	var meal=manifest(g,"meal")
	var crew=["shi","mi"]
	var before=e.duplicate(true)
	check(not b.claim(g,ore.id,["shi","shi"]) and not b.claim(g,ore.id,["player","mi"]) and not b.claim(g,ore.id,[]) and e==before,"Invalid manifests cannot reserve stock")
	check(b.claim(g,ore.id,crew) and b.claim(g,meal.id,["player"]),"Independent simultaneous contracts")
	crew.clear()
	check(ore.crew==["shi","mi"] and e.shops.home.stock.ore==2 and b.totals(g).escrow==ore.price+ore.fee+meal.price+meal.fee and balanced(g),"Shipment and purse enter escrow once")
	check(not b.claim(g,ore.id,["wu"]) and not b.claim(g,manifest(g,"type").id,["mi"]) and not b.deliver(g,ore.id),"No double-booking or settlement before loading")
	g.s.folk.shi.actor.pos=Supply.SITES.home
	check(not b.pickup(g,ore.id),"Both carriers must arrive")
	g.s.folk.mi.actor.pos=Supply.SITES.home
	g.blocked=true
	check(not b.pickup(g,ore.id),"Cannot pick up through a wall")
	g.blocked=false
	g.s.p.pos=Supply.SITES.home
	check(b.pickup(g,ore.id) and b.pickup(g,meal.id) and not b.pickup(g,meal.id) and not b.deliver(g,ore.id),"Goods remain in transit at their source")
	for i in 6: g.shift()
	var saved=var_to_bytes(g.s)
	g.s=bytes_to_var(saved)
	b.setup(g)
	check(g.s.econ==e and balanced(g) and g.s.paid_out==0,"Reload retains both locked quotes, no autonomous delivery")
	e=g.s.econ
	check(b.cancel(g,meal.id) and not b.cancel(g,meal.id) and e.shops.home.stock.meal==Supply.CAP and balanced(g),"Full warehouse still accepts its reserved return")
	g.s.folk.shi.actor.pos=Supply.SITES.smith
	g.s.folk.mi.actor.pos=Supply.SITES.smith
	g.s.folk.mi.actor.hp=0
	check(not b.deliver(g,ore.id),"Injured carrier cannot sign a receipt")
	g.s.folk.mi.actor.hp=40
	check(b.deliver(g,ore.id) and e.shops.smith.stock.ore==2 and g.s.paid_out==ore.fee and balanced(g),"Only physical handoff pays the crew and delivers ore")
	before=g.s.duplicate(true)
	check(not b.deliver(g,ore.id) and not b.cancel(g,ore.id) and g.s==before,"Settled number cannot be reused")
	g.shift()
	check(manifest(g,"meal").id>meal.id and b.quote(g,"smith","ore")<ore.price/2.0,"Fresh serials and lower price after supply recovers")

func retail():
	var g=World.new()
	var b=g.supply
	var e=g.s.econ
	check(b.sale(g,"player","home","meal",1) and b.sale(g,"player","home","meal",1) and not b.sale(g,"player","home","meal",1),"Counter cannot sell inventory reserved for a delivery")
	check(b.sale(g,"player","home","rest",1) and b.purchase(g,"home",2) and b.purchase(g,"smith",2) and e.shops.smith.stock.ore==1 and balanced(g),"Inn and ore sales transfer real funds")
	check(g.haul(manifest(g,"meal")) and b.sale(g,"shi","smith","guard",4) and g.s.folk.shi.rations==1 and e.shops.smith.stock.meal==1,"A real food shipment supplies a smith's customer")
	check(b.sale(g,"player","tutor","fire",3) and g.s.study.xp.is_empty(),"A listed crate is unavailable for tuition")
	check(g.haul(manifest(g,"type")),"Carry movable type to the printer")
	g.shift()
	check(e.made.book==2 and e.used.type==2 and b.sale(g,"player","tutor","fire",3) and g.s.study.xp.fire==1 and g.s.study.notes.is_empty() and balanced(g),"Printing consumes type, real lesson adds practice only")
	check(g.haul(manifest(g,"book")),"Printed books get a separate return journey")
	g.shift()
	check(e.used.book>0 and e.made.meal>1 and e.shops.home.stock.meal<=Supply.CAP and balanced(g),"Shared books speed up meal production")
	for i in 10: b.purchase(g,"smith",2)
	check(e.shops.smith.stock.ore==Supply.CAP-Supply.LOT and not b.purchase(g,"smith",1) and balanced(g),"Ore counter protects space for pending deliveries")
	var saved=e.duplicate(true)
	check(not b.dues(g,0) and not b.dues(g,b.headroom(g)+1) and saved==e and b.dues(g,3) and balanced(g),"Only funded and bounded road dues enter the resident pool")

func long_run():
	var g=World.new()
	var b=g.supply
	var e=g.s.econ
	var healthy=true
	var previous={}
	for turn in 120:
		if turn==110: previous=e.sent.duplicate()
		g.s.reach.alarm=2 if turn%7<2 else 0
		for o in e.orders.duplicate():
			if not g.haul(o) or not balanced(g):
				healthy=false
				break
		g.shift()
		if not healthy or not balanced(g):
			healthy=false
			break
	var a=b.totals(g)
	print("SUPPLY shifts=",e.shifts," sent=",e.sent," made=",e.made," used=",e.used," totals=",a)
	check(healthy and e.log.size()==48 and a.residents>0 and e.shifts==120,"Cash and every bin reconcile over 120 shifts, logs stay bounded")
	check(e.sent.values().min()>60 and Supply.GOODS.keys().all(func(k):return e.sent[k]>previous[k]),"All four routes still deliver during the final ten shifts without an external cash injection")
	for turn in 300:
		for o in e.orders.duplicate(): g.haul(o)
		g.shift()
	check(e.residents==0 and not e.orders and e.short and balanced(g),"Exhausted residents cannot finance new orders")
	previous=e.sent.duplicate()
	var turnover=mini(1000,g.s.paid_out)
	check(b.dues(g,turnover) and balanced(g),"Return part of the carrier's accumulated earnings to the local market")
	for turn in 20:
		for o in e.orders.duplicate(): g.haul(o)
		g.shift()
	check(Supply.GOODS.keys().all(func(k):return e.sent[k]>previous[k]) and balanced(g),"Returning money restarts all four routes")
	g=World.new()
	for i in 60: g.shift()
	check(g.s.econ.sent==Supply.ZERO and g.s.econ.orders.size()==4 and balanced(g),"Idle merchants cannot transport goods or issue freight payments")

func corrupt():
	var g=World.new()
	var o=manifest(g,"ore")
	g.supply.claim(g,o.id,["shi"])
	var malformed=0
	for field in ["id","price","fee","qty","crew","good","src","dst","stage","since","supply","demand"]:
		var bad=g.s.duplicate(true)
		bad.econ.orders[0][field]=null
		if not Supply.valid(bad): malformed+=1
	check(malformed==12,"Malformed cargo or pricing data cannot load")
	var bad=g.s.duplicate(true)
	bad.econ.orders[0].stage="carry"
	check(not Supply.valid(bad),"A forged shipment cannot bypass pickup")
	bad=g.s.duplicate(true)
	bad.econ.shops.smith.cash+=1
	bad.econ.shops.home.cash-=1
	check(not Supply.valid(bad),"A silent inter-shop transfer fails per-account reconciliation")
	bad=g.s.duplicate(true)
	bad.econ.shops.home.stock.ore+=1
	check(not Supply.valid(bad),"An extra crate in an otherwise balanced snapshot fails validation")
	bad=g.s.duplicate(true)
	bad.econ.orders.append(o.duplicate(true))
	check(not Supply.valid(bad),"Duplicate shipment rejected")
	g.s.erase("econ")
	check(Supply.valid(g.s),"Pre-market journey remains loadable")
	g.supply.setup(g)
	check(balanced(g),"First migration issues a single opening balance")

func _init():
	shipping()
	retail()
	long_run()
	corrupt()
	print("SUPPLY40 checks=",checks," failed=",failed)
	quit(int(failed!=0))
