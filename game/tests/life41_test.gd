extends SceneTree
# Offline, no provider. Controlled counterfactuals are separate from
# three hands-off openings, which run on unmodified market and actor state.
const World=preload("res://expedition.gd")
var count=0
var failed=0

func check(ok,label):
	count+=1
	if not ok: failed+=1
	print("PASS " if ok else "FAIL ",label)

func fresh(n=71):
	var g=World.new("user://life41-"+Crypto.new().generate_random_bytes(9).hex_encode())
	g.s.reach.seed=n
	return g

func reasoning():
	var g=fresh()
	var s=g.s
	var q=s.society
	var life=g.society.life
	var v=g.council.vocation
	check(q.life.people.size()==g.guild.IDS.size() and life.line(g,"shi")==g.guild.PEOPLE.shi[2],"Registered individual starting purposes")
	var f=s.folk.shi
	var initial=life.weigh(g,"shi")
	s.reach.credit+=f.study.credit
	f.study.credit=0
	check(initial[0]=="venture" and v.suggest(g,"shi")=="trade","An empty purse favours funded work over exploration")
	var lots=s.econ.orders
	s.econ.orders=[]
	check(v.suggest(g,"shi")!="trade","Remove the actual demand, remove the incentive")
	s.econ.orders=lots
	life.discover(g,"shi","tree")
	check(not q.life.reports,"No report for an unsolved site")
	s.p.pos=f.actor.pos
	check(g.guild.join(g,"shi"),"Meet before solving a clue together")
	s.p.pos=g.echo.at(g,"choir")
	f.actor.pos=s.p.pos
	check(g.echo.solve(g,"choir","pair"),"Sing together in the actual hall")
	var before=q.life.duplicate(true)
	life.discover(g,"player","choir")
	check(q.life==before and "沉钟合唱席" in life.line(g,"shi") and v.suggest(g,"shi")=="research","A personal discovery leads to one career review")
	check(f.mem.back().source=="亲历" and s.careers.shi.serial==0 and f.study.skills==["quake"],"A lead creates neither a forced action nor free expertise")
	g.guild.disband(g)
	s.p.pos=g.echo.at(g,"lamp")
	f.actor.pos=g.DESK
	check(g.echo.solve(g,"lamp","song"),"Relight the lamp without an assistant")
	check(s.folk.tao.mem.back().source=="驿站消息" and life.talk(g,"tao").length()<=12,"Unaccompanied findings are reports, not eyewitness memories")
	s.clock=35.0
	v.tick(g)
	check(f.jobs==["sleep"] and s.careers.shi.serial==0,"Keep the rest scheduled after parting")
	f.actor.pos=g.guild.route(g,"shi")
	for i in 100:
		g.guild.run_job(g,"shi",.04)
		if not f.jobs: break
	s.clock=39.0
	v.tick(g)
	check(s.careers.shi.focus=="research" and "沉钟合唱席" in life.line(g,"shi"),"A free traveller acts on the clue and remembers why")
	check(g.save() and World.new(g.vault.folder).s.society.life==q.life,"Independent motives and review evidence survive reload")
	var bad=s.duplicate(true)
	bad.society.life.people.wu.clue="choir"
	check(not g.vault.write(bad),"Cannot attribute another person's discovery to a bystander")
	bad=s.duplicate(true)
	bad.society.life.people.wu.apart=INF
	check(not g.vault.write(bad),"Reject malformed deliberation timer")
	bad=s.duplicate(true)
	bad.society.life.workshops=1
	check(not g.vault.write(bad),"No workshop without books received and consumed")
	var old=s.duplicate(true)
	old.society.erase("life")
	check(g.vault.write(old) and World.new(g.vault.folder).s.society.life.people.size()==g.guild.IDS.size(),"Migrate a 4.0 charter without changing wallets")

func association():
	var g=fresh()
	var s=g.s
	var b=g.society
	var q=s.society
	var v=g.council.vocation
	var c=b.create(g,"shi")
	b.enroll(g,c,"mi")
	s.clock=185.0
	v.decide(g,"shi","research","模拟")
	b.life.review(g,c)
	check(c.goal==b.AIM.research and q.life.reforms==1,"Two members with the same aim reform a charter")
	v.decide(g,"mi","trade","模拟")
	check(not b.life.parting(g,c,"mi"),"A single disagreement does not induce immediate departure")
	s.clock+=112
	b._join_at_inn(g)
	check(not b.org(g,"mi") and q.life.departures==1 and c.members==["shi"],"Sustained differences lead to a voluntary departure")
	check(b.wealth(g)==q.base and g.save() and World.new(g.vault.folder).s.society==q,"Departure preserves company balances and eligibility clocks")
	g=fresh()
	s=g.s
	b=g.society
	s.clock=36.0
	# Only the two ore specialists are available for the same lot.
	for id in ["mi","tao","xia"]: s.society.next[id]=90.0
	b._dispatch(g)
	check(s.society.life.contests==1 and s.econ.orders.filter(func(o):return o.crew).size()==1,"Competing bids reserve just one shipment")
	check(g.save() and b.wealth(g)==s.society.base,"Competition transfers no unearned funds")

func workshop():
	var g=fresh()
	var s=g.s
	var b=g.society
	var t=g.study
	s.clock=36.0
	g.supply.tick(g,0.04)
	var f=s.folk.mi
	t.study_hint(g,"mi","spike")
	var o=s.econ.orders.filter(func(x):return x.good=="book").front()
	var h=s.econ.shops.home.stock
	var food=h.meal
	var credit=f.study.credit
	check(g.supply.claim(g,o.id,["mi"]),"Sign a real book delivery")
	f.actor.pos=g.supply.SITES.tutor
	check(g.supply.pickup(g,o.id) and not g.supply.deliver(g,o.id) and h.book==0 and f.study.xp.is_empty(),"No benefit before arrival")
	f.actor.pos=g.supply.SITES.home
	check(g.supply.deliver(g,o.id) and h.book==1 and h.meal==food+1 and s.society.life.workshops==1,"Demonstrate one book at the station and keep the other")
	check(f.study.xp.get("spike",0)==1 and f.study.credit==credit+o.fee and not g.supply.deliver(g,o.id),"One practice and one fee on a unique receipt")
	check(g.save() and b.wealth(g)==s.society.base and World.new(g.vault.folder).s.econ==s.econ,"Real books, food, payment and practice survive save checks")

func opening(n):
	var g=fresh(n)
	var paths=[]
	for i in 25*235:
		g.tick(.04,Vector2.ZERO,false)
		if i%125!=0: continue
		var groups=g.s.society.groups.map(func(c):return [c.name,c.goal,c.members.duplicate()])
		if groups and (not paths or paths.back()!=groups): paths.append(groups)
	var s=g.s
	var roles=s.careers.values().map(func(c):return c.focus)
	print("RUN ",n," roles=",roles," associations=",paths)
	check(s.saga.completed>0 and s.society.trips.player==0 and g.society.wealth(g)==s.society.base and g.save(),"Unaided work, finite money and legal persistence "+str(n))
	return [paths,roles]

func _init():
	reasoning()
	association()
	workshop()
	var a=opening(71)
	var b=opening(72)
	var c=opening(819957)
	check(a[0]!=b[0] and b[0]!=c[0] and a[0]!=c[0],"Different charter histories across three natural openings")
	check(a[1]!=b[1] or a[1]!=c[1],"Distinct actual career combinations")
	print("PASS life41" if failed==0 else "FAIL life41"," checks=",count," errors=",failed)
	quit(int(failed!=0))
