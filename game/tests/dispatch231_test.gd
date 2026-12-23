extends SceneTree
const World=preload("res://expedition.gd")
const Pool=preload("res://request_pool.gd")
var passed=0
var failed=0

func check(ok,label):
	if ok: passed+=1
	else: failed+=1
	print("PASS " if ok else "FAIL ",label)

class Worker:
	var pending={}
	var supports_plans=true
	var supports_dialog=true
	var log=[]
	func ready_for_plan(): return true
	func request_plan(id,_g,_line,kind):
		log.append([id,kind])
		return true

func _init():
	var g=World.new("user://dispatch231-"+Crypto.new().generate_random_bytes(10).hex_encode())
	var c=g.council
	var s=g.s
	var b=g.guild
	for m in s.monsters: m.hp=0
	for entry in s.folk.values(): entry.at=200.0
	for who in s.sea.crew: s.folk[who].shore.review=200.0
	var f=s.folk.shi
	f.at=s.clock+2.5
	check(c.priority(g,"shi")==0,"No premature departure")
	f.trips=1
	check(c.priority(g,"shi")==3,"Experienced traveller can prepare")
	f.at=s.clock
	check(c.priority(g,"shi")==4,"Due route gets priority")
	b.pending.shi=s.clock+1
	check(c.priority(g,"shi")==0,"No duplicate deliberation")
	b.pending.clear()
	f.refuse=s.clock+2
	check(c.priority(g,"shi")==0,"Respect refusal")
	f.refuse=0
	f.actor.pos=s.p.pos
	f.rations=0
	f.coin=0
	var choices={"forage":"西桥"}
	c.routes(g,"shi",choices)
	check(not "invite_forage" in choices and "forage" in choices and f.met<0,"No unfunded invitation")
	f.coin=1
	c.routes(g,"shi",choices)
	check("invite_forage" in choices,"Funded expedition possible")
	check(not b.affordable(f,"seed"),"Two portions needed for seed")
	f.rations=1
	check(b.affordable(f,"seed"),"Existing stock counts")
	for job in ["buy","report","meet","pair","aid","cook","sleep","remedy","supplies"]:
		f.jobs=[job]
		check(c.priority(g,"shi")==0,"Skip transient leg "+job)
	f.jobs=["forage","report"]
	s.market.patch=0
	check(not c.can_invite(g,"shi") and not b.viable(g,f),"No invitation to depleted patch")
	s.market.patch=3
	f.jobs=["botany","report"]
	f.work=0.1
	check(c.priority(g,"shi")==0,"Working, no travel decisions")
	f.work=0
	s.food=3
	f.actor.pos=b.route(g,"shi")
	check(c.priority(g,"shi")==0,"Too close to arrival")
	f.actor.pos=Vector2(35,118)
	var worker=Worker.new()
	check(c.priority(g,"shi")==1 and c.dispatch(g,worker) and worker.log==[["shi","field"]],"Long journey considered")
	s.clock+=20
	check(not c.dispatch(g,worker),"No repeat on same long leg")
	f.actor.hp=50
	s.clock+=0.36 # Next dispatch scan, after the 350 ms gate.
	check(c.priority(g,"shi")==3 and c.dispatch(g,worker),"New risk justifies reconsideration")
	var pool=Pool.new()
	var before=pool.team_snapshot(g,"xia")
	s.joined=true
	check(before!=pool.team_snapshot(g,"xia"),"Queued instructions cannot gain party authority")
	s.joined=false
	s.market.commission="herb"
	check(before!=pool.team_snapshot(g,"xia"),"Changed commission invalidates queued question")
	for i in range(Pool.MAX_PLANS): pool.dispatched()
	pool.quiet_until=0
	check(pool.planning(worker)==null,"Sliding plan cap shared between lanes")
	print("DISPATCH231 pass=",passed," fail=",failed)
	quit(1 if failed else 0)
