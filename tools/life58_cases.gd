extends SceneTree
# Controlled counterfactual, never a cloud run. Same starting save, synthetic
# reviews / route choices and endpoint placement. Normal jobs, learning,
# discovery, handoff, eligibility, wallets and commits run through game code.
const W=preload("res://expedition.gd")
const Goal=preload("res://purpose58.gd")
var slot="user://life58-"+Crypto.new().generate_random_bytes(8).hex_encode()
var passed=0
var errors=0

func check(ok,what):
	if ok: passed+=1
	else:
		errors+=1
		print("FAIL ",what)

func cold(g):
	check(g.save() and g.vault.restore()==g.s,"save previous state")
	var other=W.new(g.vault.folder)
	check(not other.vault.failed and not other.vault.recovered and other.s.society==g.s.society and other.s.annals==g.s.annals and other.s.econ==g.s.econ and other.s.folk==g.s.folk,"reload evidence and balances")
	return other

func work(g,id):
	var f=g.s.folk[id]
	var a=g.guild.actor(g.s,id)
	for i in 300:
		if not f.jobs: return true
		a.pos=g.guild.route(g,id)
		if g.s.market.team==id: g.s.p.pos=a.pos
		g.s.clock+=.1
		g.guild.run_job(g,id,.1)
	return false

func read_book(g,id,key,shared=false):
	var f=g.s.folk[id]
	var a=g.guild.apprentice
	if not a.available(g,id,key) or f.jobs: return false
	if shared:
		g.s.p.pos=g.guild.actor(g.s,id).pos
		if not g.guild.join(g,id): return false
	f.mission=key
	a.plan(f)
	return work(g,id) and key in f.known and a.ACTIONS[key] in f.study.skills and a.ACTIONS[key] in f.study.notes

func contrast(start,id,field,again):
	var g=W.new(slot+"-"+id+str(int(field))+str(int(again)))
	check(g.vault.write(start),"clone world")
	g=W.new(g.vault.folder)
	check(g.s==start,"identical baseline")
	var v=g.council.vocation
	var old=g.s.annals.people[id].role
	v.decide(g,id,"research","模拟")
	check(g.s.annals.people[id].role==old and g.s.careers[id].focus=="research","short job only")
	if field:
		g.s.p.pos=g.guild.actor(g.s,id).pos
		check(g.guild.join(g,id),"join "+id)
		g.s.p.pos=g.echo.at(g,"choir")
		g.guild.actor(g.s,id).pos=g.s.p.pos
		check(g.echo.solve(g,"choir","pair"),"joint discovery "+id)
		g.guild.disband(g)
		check(work(g,id),"finish rest")
	g.s.clock=150.
	check(read_book(g,id,"book_spark",field),"learn lightning "+id)
	g.s.clock=250.
	v.decide(g,id,"research","模拟")
	var first=Goal.pending(g,id)
	check((first!="")==field,"only firsthand experience opens a review")
	g=cold(g)
	v=g.council.vocation
	check(first==Goal.pending(g,id),"pending reason persisted")
	g.s.clock=410.
	v.decide(g,id,"research","模拟")
	check(g.s.annals.people[id].role==old,"stale progress cannot turn a life")
	if again:
		check(read_book(g,id,"book_basalt" if id=="wu" else "book_reed"),"another actual learning trip "+id)
	g.s.clock=610.
	check(Goal.opportunity(g,id)==(field and again),"meaningful progress signal")
	v.decide(g,id,"research","模拟")
	g=cold(g)
	var p=g.s.annals.people[id]
	var f=g.s.folk[id]
	check((f.trust.get("player",0)>0)==field and ("spark" in g.s.study.reads)==field,"shared study has a receipt and affects trust")
	check(p.role==("research" if field and again else old) and p.epoch==int(field and again),"review requires sustained evidence")
	var bad=g.s.duplicate(true)
	bad.society.life.people[id].resolve.at=INF
	check(not g.vault.write(bad),"reject corrupt review clock")
	bad=g.s.duplicate(true)
	bad.society.life.people[id].resolve.base[0]=-1
	check(not g.vault.write(bad),"reject malformed baseline")
	print("CASE ",JSON.stringify({"who":id,"joint":field,"second_trip":again,"proposed":"research","site":g.s.society.life.reports,"skills":f.study.skills,
		"shared":g.s.study.reads,"notes":f.study.notes,"xp":f.xp,"trips":f.trips,"trust":f.trust.get("player",0),"role":p.role,"initial":old,"current":g.s.careers[id].focus,"turns":p.turns,
		"next_job":v.suggest(g,id),"next_ideas":g.guild.apprentice.candidates(g,id).map(func(row):return row.key)}))

func clinic(path):
	var folder=slot+"-clinic"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	check(DirAccess.copy_absolute(path,ProjectSettings.globalize_path(folder+"/"+path.get_file()))==OK,"copy historical automated save")
	var g=W.new(folder)
	var s=g.s
	check(g.vault.seq>0 and not g.vault.recovered and not s.econ.has("clinic"),"load pre-clinic save")
	var count=0
	for f in s.folk.values(): count+=f.bag.count("herb")
	check(count==192 and s.folk.tao.coin==0,"original stranded inventory")
	var h=s.econ.shops.home
	var a=g.supply
	var old_cash=h.cash
	var old_copper=s.folk.tao.coin
	var old_stock=s.market.herbs
	var withheld=a._reserved(s.econ,"home",true)
	var f=s.folk.xiu
	var old_value=f.study.credit
	var old_count=f.bag.count("herb")
	# Isolate a single seller and shift without changing her goods or wallet.
	for id in g.guild.IDS:
		g.guild.actor(s,id).pos=g.DESK+Vector2(8,0)
	check(not a.intake(g),"distance check")
	if "forage" in f.jobs or "report" in f.jobs:
		check(false,"fixture chosen at wrong point")
		return
	g.guild.actor(s,"xiu").pos=a.SITES.home
	h.cash=withheld+1
	check(not a.intake(g),"protect escrow")
	h.cash=old_cash
	check(a.intake(g),"one paid handoff")
	check(not a.intake(g),"one per shift")
	check(f.study.credit==old_value+2 and h.cash==old_cash-2 and s.folk.tao.coin==old_copper,"funded transfer")
	check(f.bag.count("herb")==old_count-1 and s.market.herbs==old_stock+1 and a._left(s.econ.clinic)==1,"physical stock")
	check(a.valid(s) and g.society.wealth(g)==s.society.base,"wealth and medicine valid")
	g=cold(g)
	check(not g.supply.intake(g),"same receipt cannot be replayed after boot")
	for mutation in [{"sellers":{"xiu":2}},{"sellers":{"player":1}},{"sellers":null},{"last":0},{"workers":2},{"bought":2}]:
		var bad=g.s.duplicate(true)
		bad.econ.clinic.merge(mutation,true)
		check(not g.vault.write(bad),"reject forged receipt "+str(mutation))
	g.supply.consume_herbs(g,1,"aid")
	g=cold(g)
	check(g.s.econ.clinic.aid==1 and a._left(g.s.econ.clinic)==0 and g.s.market.herbs==old_stock,"physical use saved")
	print("CLINIC ",JSON.stringify({"initial":count,"old_copper":old_copper,"cash_before":old_cash,"cash_after":g.s.econ.shops.home.cash,"credit_before":old_value,"credit_after":g.s.folk.xiu.study.credit,"ledger":g.s.econ.clinic}))

func _initialize():
	var g=W.new(slot)
	g=cold(g)
	for id in ["shi","wu","tao"]:
		contrast(g.s,id,false,true)
		contrast(g.s,id,true,false)
		contrast(g.s,id,true,true)
	var args=OS.get_cmdline_user_args()
	if args: clinic(args[0].replace("\\","/"))
	print("CASES pass=",passed," fail=",errors)
	quit(int(errors>0))
