extends SceneTree
const World=preload("res://expedition.gd")
var failed=0
func _initialize(): call_deferred("play")
func check(ok,label):
	if not ok: failed+=1
	print("PASS " if ok else "FAIL ",label)

func testcase(action):
	var folder="user://branch40-"+Crypto.new().generate_random_bytes(9).hex_encode()
	var g=World.new(folder)
	g.s.reach.seed=71
	if action=="found":
		check(g.society.command(g,"found") and g.society.command(g,"invite_shi") and g.society.command(g,"invest"),"Open player charter with Shi using normal commands")
	elif action=="idle":
		check(not g.society.org(g,"player"),"No organisation for observer")
	for i in 25*900:
		g.tick(.04,Vector2.ZERO,false)
		if i%125==0 and g.society.wealth(g)!=g.s.society.base:
			check(false,"Account drift")
			break
		if i in [629,4050,11243]:
			var old=g.s
			check(g.save(),"Save in "+action)
			g=World.new(folder)
			check(old.society==g.s.society and old.econ==g.s.econ and old.careers==g.s.careers,"Restored "+action)
	var q=g.s.society
	var result={"choice":action,"groups":q.groups,"dividend":q.dividend,"seed":g.s.reach.seed,
		"shipments":g.s.econ.sent,"orders":q.trips,"balance":g.s.reach.credit,"public":q.reserve,"wealth":g.society.wealth(g)}
	print("BRANCH ",JSON.stringify(result))
	return result

func dispute():
	# A negative bond is explicitly injected for this narrow departure probe.
	var g=World.new("user://dispute40-"+Crypto.new().generate_random_bytes(9).hex_encode())
	g.s.reach.seed=71
	g.society.command(g,"found")
	g.society.command(g,"invite_shi")
	var s=g.s
	check("shi" in g.society.org(g,"player").members,"Joined before dispute")
	s.folk.shi.trust.player=-3
	s.clock=123
	s.society.next.shi=160
	g.society.tick(g,.04)
	check(not g.society.org(g,"shi") and not g.society.command(g,"invite_shi"),"Departure after conflict, no immediate coerced re-entry")
	check(g.save() and g.vault.restore().society==s.society,"Departure survives reload")
	print("DISPUTE ",s.society.log.filter(func(line):return "离开" in line.text))

func play():
	var a=testcase("idle")
	var b=testcase("found")
	check(a.wealth==b.wealth and a.seed==b.seed and a.groups!=b.groups,"Same seed, different actual membership")
	check(a.balance==3 and b.balance>2 and b.orders.player==0,"Founder earned dividends through the organisation, no personal freight attributed")
	dispute()
	print("PASS branching worlds" if failed==0 else "FAIL branch")
	quit(int(failed!=0))
