extends SceneTree
const World=preload("res://expedition.gd")
var failed=0
func _initialize(): call_deferred("play")
func check(ok,label):
	if not ok: failed+=1
	print("PASS " if ok else "FAIL ",label)

func testcase(action):
	var folder="user://branch41-"+Crypto.new().generate_random_bytes(9).hex_encode()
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
		"shipments":g.s.econ.sent,"orders":q.trips,"balance":g.s.reach.credit,"life":q.life,"public":q.reserve,"wealth":g.society.wealth(g)}
	print("BRANCH ",JSON.stringify(result))
	return result

func play():
	var a=testcase("idle")
	var b=testcase("found")
	check(a.wealth==b.wealth and a.seed==b.seed and a.groups!=b.groups,"Same seed, different actual membership")
	check(a.balance==3 and b.orders.player==0 and b.balance>=0,"Founder role never counts as personal delivery")
	print("PASS branching worlds" if failed==0 else "FAIL branch")
	quit(int(failed!=0))
