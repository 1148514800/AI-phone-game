extends SceneTree
# Controlled boundary cases. Walking and repeated transport also run on APK resources.
const World=preload("res://expedition.gd")
var count=0
var failed=0
var g
var page=""
var hud={"route_time":0.0}
func show_page(key): page=key
func toast(_m,_c): pass

func check(ok,label):
	count+=1
	if not ok: failed+=1
	print("PASS " if ok else "FAIL ",label)

func fresh():
	g=World.new("user://society40-"+Crypto.new().generate_random_bytes(9).hex_encode())
	g.s.reach.seed=71
	return g

func command(key):
	return g.society.command(g,key)

func wallet():
	return g.society.wealth(g)==g.s.society.base

func business():
	fresh()
	var s=g.s
	var q=s.society
	var start=q.base
	check(wallet() and start>2000,"Funded economy")
	check(command("found") and command("invite_shi") and not command("invite_shi"),"Charter and one membership")
	check(command("invest") and s.reach.credit==2 and wallet(),"Personal payment into charter")
	check(not command("found"),"No two companies for the same person")
	var club=g.society.org(g,"player")
	for k in ["ore","type","book"]:
		var o=s.econ.orders.filter(func(item):return item.good==k).front()
		var drawer=s.econ.shops[o.dst].cash
		var stock=s.econ.shops[o.src].stock[k]
		var balance=s.reach.credit
		check(command("take_"+str(o.id)) and not command("take_"+str(o.id)) and wallet(),"Single claim "+k)
		check(o.stage=="pickup" and s.econ.shops[o.dst].cash==drawer-o.price-o.fee and s.econ.shops[o.src].stock[k]==stock-o.qty,"Escrow and locked goods "+k)
		check(not command("leave") and not g.tales.command(g,"lead_mi"),"Hold roster while carrying")
		s.p.pos=g.supply.SITES[o.src]
		check(command("handoff") and o.stage=="carry" and not command("handoff") and s.reach.credit==balance,"Loading cannot grant money")
		var h=World.new(g.vault.folder)
		check(h.society.assignment(h,"player")==o and h.society.busy(h,"player") and h.society.wealth(h)==start,"Restore sealed parcel")
		s.p.pos=g.supply.SITES[o.dst]
		check(not command("cancel"),"Cannot return goods at the wrong depot")
		check(command("handoff") and not command("handoff") and wallet(),"One settlement for "+k)
	check(club.done==3 and club.level==2 and club.paid==4 and club.fund==0 and q.dividend==4,"Three deliveries distribute four lamp coins and level up")
	check(q.trips.player==3 and q.earned.player==7 and s.reach.credit==11 and s.folk.shi.study.credit==5,"Gross fee, commission, donation and dividends reconcile")
	check(command("leave") and command("join_"+str(club.id)) and not command("join_"+str(club.id)),"Succession, rejoin, no duplicate")
	var before=q.duplicate(true)
	g.vault.damaged=true
	check(not command("invest") and g.s.society==before and wallet(),"Failed save leaves no donation")
	g.vault.damaged=false
	s=g.s
	var bad=s.duplicate(true)
	bad.society.groups[0].fund+=1
	check(not g.vault.write(bad),"No invented charter balance")
	bad=s.duplicate(true)
	bad.folk.wu.study.credit+=1
	check(not g.vault.write(bad),"No invented traveller balance")
	bad=s.duplicate(true)
	bad.society.contracts[0].erase("good")
	check(not g.vault.write(bad),"Missing receipt item rejected")
	bad=s.duplicate(true)
	bad.society.trips.player+=1
	check(not g.vault.write(bad),"Cumulative trips match individual receipts")
	bad=s.duplicate(true)
	bad.society.groups[0].members.append("shi")
	check(not g.vault.write(bad),"Duplicate member rejected")
	check(g.save() and World.new(g.vault.folder).s.society==s.society,"Valid charter and money survive failed writes")

func routes():
	fresh()
	var s=g.s
	var o=s.econ.orders[2]
	var prev=s.econ.shops.home.cash
	s.p.pos=g.supply.SITES.tutor
	check(command("take_"+str(o.id)) and command("handoff"),"Book shipment at origin")
	g.retreat(false)
	check(not g.society.busy(g,"player") and s.reach.credit==3 and wallet() and s.econ.shops.home.cash==prev and s.econ.shops.tutor.stock.book==2,"Retreat returns cargo and escrow, never teleports it for payment")
	fresh()
	s=g.s
	g.tales.post(g)
	s.folk.shi.trust.player=-1
	check(not g.tales.can_recruit(g,"shi"),"Hostility matters")
	s.folk.shi.trust.player=1
	check(g.tales.command(g,"lead_shi"),"Willing member recruited")
	s.food=0
	check(not g.tales.command(g,"depart") and s.saga.team.phase=="prep","Leader must pack rations")
	s.food=2
	check(g.tales.command(g,"depart") and s.saga.team.phase=="prep" and s.saga.team.requested,"Departure request waits at counter")
	for i in 450:
		g.tick(.04,Vector2.ZERO,false)
		if s.saga.team.get("phase")=="out": break
	check(s.saga.team.phase=="out" and s.folk.shi.rations>0,"Departure after a real well and cooking stop")
	fresh()
	s=g.s
	g.tales.post(g)
	check(g.tales.command(g,"lead_shi"),"A second player-led company")
	var fee=s.saga.event.purse
	for k in s.saga.event.foes: g.combat.harm(g,g.by_id(k),500,false,"ally","wu")
	g.tick(.04,Vector2.ZERO,false)
	check(not s.saga.team and s.folk.wu.study.credit==3+fee and s.reach.credit==3 and wallet(),"Independent combatant beats idle party to the reward")
	fresh()
	s=g.s
	s.reach.alarm=2
	check(g.society.draw(g,352) and s.society.reserve==48,"Control the last eight spendable coins")
	s.reach.credit+=352
	g.tales.post(g)
	check(s.saga.event.purse==8 and not g.society.draw(g,2),"Promised reward is unavailable to other jobs")
	for k in s.saga.event.foes: g.combat.harm(g,g.by_id(k),500)
	g.tales.finish(g,true)
	check(s.society.reserve==40 and wallet() and g.save(),"Last full bounty paid without debt")

func shop():
	fresh()
	var s=g.s
	var inn=s.society.inn
	s.p.pos=g.reach.SITES.inn[0]
	s.food=0
	for i in 3:
		page="way_inn"
		g.reach.book.action(self,"far_food")
	check(inn.food==0 and s.food==6 and inn.cash==15 and wallet(),"Inn dispenses six local rations")
	s.food=0
	s.reach.flow="town"
	page="way_inn"
	g.reach.book.action(self,"far_rest")
	check(s.food==0 and inn.food==0 and s.econ.shops.home.stock.meal==6 and wallet(),"Free stay cannot invent meals or drain a distant store")
	s.reach.herbs=1
	page="way_inn"
	g.reach.book.action(self,"far_sell")
	check(inn.cash==13 and s.reach.credit==2 and wallet(),"Actual star herb sale paid by inn")
	s.clock=39
	g.society.tick(g,.04)
	check(inn.food==2 and g.save(),"Local kitchen makes new meals")
	fresh()
	s=g.s
	for key in ["society","econ","careers"]: s.erase(key)
	check(g.save(),"A 3.2-shaped snapshot is accepted")
	var h=World.new(g.vault.folder)
	check(h.society.wealth(h)==h.s.society.base and h.save() and h.s.econ==World.new(g.vault.folder).s.econ,"Opening inventory created once")

func _init():
	business()
	routes()
	shop()
	print("PASS society40" if not failed else "FAIL society40"," checks=",count," errors=",failed)
	quit(int(failed!=0))
