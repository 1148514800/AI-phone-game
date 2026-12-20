extends "res://tests/touch_run.gd"
# Rendered control rectangles, actual touch events and travel. The only
# scenario input is the seed. Run with -- demo for the longer movie route.
var movie=false

func layout():
	var buttons=app.hud.hits
	for i in buttons.size():
		var r=buttons[i][0]
		if not app.get_viewport_rect().encloses(r): fail("clipped "+buttons[i][1])
		if r.size.y<54: fail("tiny button "+buttons[i][1])
		for j in i:
			if r.intersects(buttons[j][0]): fail("overlap "+buttons[i][1]+" / "+buttons[j][1])

func view(name_,wait=45):
	if app.page in ["guild","ledger"]: layout()
	if movie: await tick(wait)
	await shot(("d40-" if movie else "ui40-")+name_)

func play():
	movie="demo" in OS.get_cmdline_user_args()
	capture_dir="res://../tmp/ui40/"
	if "review" in OS.get_cmdline_user_args(): capture_dir+="review/"
	app=load("res://main.tscn").instantiate()
	app.snapshot_path="user://ledger40-"+script_id
	root.add_child(app)
	g=app.g
	g.s.reach.seed=71
	await tick(25)
	await view("00-title",16)
	await tap("begin")
	await tick(15)
	await tap("guild")
	await view("01-guild",33)
	await tap("ledger")
	var paused_clock=g.s.clock
	if app.page!="ledger" or g.s.econ.orders.size()<2: return fail("new journey offers")
	var first=g.s.econ.orders.front()
	var other=g.s.econ.orders[1]
	await view("02-orders")
	await tap("ledger_row_"+str(other.id))
	if app.board.ledger.selected!=other.id: return fail("selection")
	await view("03-switch",28)
	await tap("ledger_market")
	await view("04-market",62)
	await tap("ledger_groups")
	await view("05-groups",42)
	await tap("ledger_found")
	layout()
	await tap("ledger_invite_shi")
	var club=g.society.org(g,"player")
	if not club or "shi" not in club.members: return fail("charter")
	await view("06-charter")
	await tap("ledger_browse")
	layout()
	await tap("ledger_news")
	await view("07-news",38)
	await tap("ledger_orders")
	await tap("ledger_row_"+str(first.id))
	await view("08-selected")
	if g.s.clock!=paused_clock: return fail("world advanced while reading")
	var cash=g.s.reach.credit
	await tap("ledger_take_"+str(first.id))
	if app.page!="" or g.s.navigation!="freight" or first.stage!="pickup": return fail("take")
	print("CONTRACT ",first," club=",club)
	await travel(g.supply.SITES[first.src])
	await view("09-pickup",32)
	if app.shown_site!="freight": return fail("pickup focus")
	await use_site("freight")
	if first.stage!="carry" or g.target()[1]!=g.supply.SITES[first.dst]: return fail("load")
	await view("10-carry",31)
	await tap("map")
	await view("11-map")
	await tap("close")
	await travel(g.reach.SITES.post[0])
	await use_site("far_post")
	await view("12-ride",28)
	await tap("ride_pier")
	if g.s.navigation!="freight" or g.s.p.pos.distance_to(g.reach.SITES.pier[0])>1: return fail("ride")
	await view("13-east",18)
	await travel(g.supply.SITES[first.dst])
	await view("14-arrival",28)
	if app.shown_site!="freight": return fail("delivery focus")
	await use_site("freight")
	if g.society.assignment(g,"player") or g.s.reach.credit!=cash+first.fee-1: return fail("payment")
	if club.fund!=1 or club.done!=1: return fail("club accounting")
	print("DELIVERED ",g.s.society.contracts.front()," personal balance ",cash," -> ",g.s.reach.credit)
	await view("15-paid",39)
	await tap("guild")
	await tap("ledger")
	await tap("ledger_books")
	await view("16-books",50)
	if app.hud.hits.any(func(h):return h[1]=="ledger_next"):
		await tap("ledger_next")
		layout()
		await tap("ledger_prev")
	await tap("ledger_paid")
	await view("17-receipt")
	await tap("ledger_careers")
	for id in g.guild.IDS:
		await tap("ledger_person_"+id)
		layout()
		if app.board.ledger.who!=id: return fail("career "+id)
		if movie: await tick(13)
	await view("18-career")
	await tap("ledger_groups")
	await tap("ledger_invest")
	if club.fund!=2 or g.s.reach.credit!=cash+first.fee-2: return fail("investment")
	await view("19-fund",40)
	if movie:
		await demo(other)
	else:
		await membership(club,other)
	app.queue_free()
	await process_frame
	quit()

func membership(club,other):
	await tap("ledger_leave")
	layout()
	if "player" not in club.members: return fail("unconfirmed withdrawal")
	await tap("ledger_confirm")
	if g.society.org(g,"player") or club.fund!=2: return fail("exit")
	await view("20-directory")
	await tap("ledger_join_"+str(club.id))
	if "player" not in club.members: return fail("rejoin")
	await view("21-rejoined")
	await tap("ledger_orders")
	await tap("ledger_row_"+str(other.id))
	await tap("ledger_pin_"+str(other.id))
	if g.s.society.pin!=other.id or other.crew: return fail("inspect without signing")
	await tap("ledger")
	await tap("ledger_take_"+str(other.id))
	await tap("ledger")
	await tap("ledger_handoff")
	if other.stage!="carry": return fail("in-person handoff")
	await tap("ledger")
	await tap("ledger_cancel")
	await view("22-cancel")
	await tap("ledger_confirm")
	if g.society.assignment(g,"player"): return fail("return crate")
	await tap("guild")
	await tap("close")
	var replay=load("res://expedition.gd").new(app.snapshot_path)
	if replay.s.society.trips.player!=1 or replay.society.org(replay,"player").fund!=2: return fail("reloaded payment")
	print("PASS ledger40 touch; offers, logistics, charter, investment, exit, rejoin, returns and reload. Frames=",frames," shots=",snaps)

func demo(other):
	# Two more deliveries complete the circuit and trigger a real dividend.
	await tap("ledger_orders")
	await tap("ledger_row_"+str(other.id))
	await view("20-type")
	await tap("ledger_take_"+str(other.id))
	await use_site("freight")
	await view("21-press",30)
	await travel(g.supply.SITES[other.dst])
	await use_site("freight")
	if g.s.society.trips.player!=2: return fail("second order")
	await view("22-printer",36)
	print("SECOND ",g.s.society.contracts.front())
	var back=g.s.econ.orders.filter(func(item):return item.good=="book").front()
	await tap("guild")
	await tap("ledger")
	await tap("ledger_row_"+str(back.id))
	await view("22-return-order")
	await tap("ledger_take_"+str(back.id))
	await use_site("freight")
	await travel(g.reach.SITES.hall[0])
	await travel(g.reach.SITES.pier[0])
	await use_site("far_pier")
	await tap("ride_post")
	await travel(g.supply.SITES.home)
	await use_site("freight")
	if g.s.society.trips.player!=3 or not g.s.society.dividend: return fail("third order dividend")
	print("THIRD ",g.s.society.contracts.front()," group=",g.society.org(g,"player"))
	await view("22-returned",45)
	await tap("guild")
	await tap("ledger")
	await tap("ledger_groups")
	await view("22-level",40)
	await tap("ledger_books")
	await tap("ledger_clubs")
	await view("22-dividend",55)
	await tap("close")
	await travel(g.HOME)
	var job={}
	for i in 2400:
		for item in g.s.econ.orders:
			if item.crew and "player" not in item.crew:
				job=item
				break
		if job: break
		await tick()
	if not job: return fail("no autonomous courier")
	await tap("guild")
	await tap("ledger")
	await tap("ledger_row_"+str(job.id))
	await view("23-autonomous")
	print("CONVOY ",job," t=",g.s.clock)
	await tap("ledger_watch_"+str(job.id))
	if g.guild.watch!=job.crew.front(): return fail("watch")
	var watched=false
	for i in 2250:
		if not g.supply.order(g,job.id): break
		if job.stage=="carry" and not watched:
			watched=true
			await view("24-convoy",46)
		await tick()
	if not watched or not g.s.society.contracts.any(func(c):return c.id==job.id): return fail("courier delivery")
	await tap("guild")
	await tap("ledger")
	await tap("ledger_books")
	await view("25-recap")
	await tap("ledger_paid")
	await view("26-payouts",71)
	print("PASS ledger40 local journey. Contracts=",g.s.society.contracts," frames=",frames," shots=",snaps)
