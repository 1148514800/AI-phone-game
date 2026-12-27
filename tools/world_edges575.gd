extends SceneTree
# Explicit edge fixtures, independent of the organic runs in world575.gd.
const World=preload("res://expedition.gd")
const Social=preload("res://social55.gd")
var errors=[]
var checks=0

func check(ok,label):
	checks+=1
	if not ok:
		errors.append(label)
		print("FAIL ",label)

func field(g,id):
	return g.plan_context(id,"field").get("options",{})

func courier():
	var g=World.new("")
	var s=g.s
	var b=g.guild
	var f=s.folk.shi
	var a=b.actor(s,"shi")
	a.pos=b.PLOT
	var m=s.market
	m.patch=3
	m.herbs=0
	m.season=3
	f.harvest=1
	f.jobs=["survey","report","sleep"]
	f.mission="survey"
	check("forage" in b.options(g,"shi"),"free courier can plan to forage")
	check("gather_stop" in field(g,"shi"),"free courier can offer detour")
	var tao=s.folk.tao
	tao.jobs=["watch","report","sleep"]
	tao.mission="watch"
	check(not "gather_stop" in field(g,"tao"),"keeper cannot self-deliver")
	for i in 11: f.bag.append("herb")
	check(not "forage" in b.options(g,"shi"),"do not accumulate more unsold herbs")
	check(not "gather_stop" in field(g,"shi"),"do not accumulate via detours")
	s.p.pos=b.PLOT
	b.collect(g,"guild_herb")
	check(m.pocket.count("herb")==1 and m.patch==2,"player still collects")
	b.collect(g,"guild_herb")
	check(m.pocket.count("herb")==1 and m.patch==2,"no repeat collection")
	# A queued job in an older save must still execute, consuming real stock.
	f.jobs=["forage","report","sleep"]
	f.mission="forage"
	a.pos=b.route(g,"shi")
	b.run_job(g,"shi",1.40)
	check(f.bag.count("herb")==12 and m.patch==1 and f.jobs[0]=="report","old commitment honored")
	a.pos=b.route(g,"shi")
	b.actor(s,"tao").pos=a.pos
	tao.coin=0
	var money=f.coin
	var before=tao.bag.count("herb")
	b.run_job(g,"shi",1.40)
	check(f.bag.count("herb")==12 and m.herbs==0 and f.coin==money,"insufficient funds hold sale")
	tao.coin=1
	b.run_job(g,"shi",1.40)
	check(f.bag.count("herb")==11 and m.herbs==1 and tao.bag.count("herb")==before+1,"one unit physically delivered")
	check(tao.coin==0 and f.coin==money+1 and f.jobs[0]=="sleep","one real payment")
	b.run_job(g,"shi",.1)
	check(tao.coin==0 and f.coin==money+1 and m.herbs==1,"no double payment")
	m.season+=1
	check(not "forage" in b.options(g,"shi"),"next season blocked with stock")
	while "herb" in f.bag: f.bag.erase("herb")
	check("forage" in b.options(g,"shi"),"available again without stock")
	print("COURIER patch=",m.patch," rationed=",m.herbs," paid=",f.coin-money)

func society():
	var g=World.new("")
	var a=g.s.annals
	check(a.pages.is_empty(),"new book")
	for i in 60:
		var t=Social.start(g,"case%d"%i,"委托",["shi","mi"],"查证书信")
		Social.add(g,t,"共同调查","pledged","shi")
	check(a.pages.size()==60 and Social.valid(g.s),"60 live agreements")
	var kept=Social.page(g,"case0")
	var serial=a.serial
	check(Social.start(g,"case0","委托",["shi","mi"],"重复")==kept and a.serial==serial,"same key idempotent")
	check(not Social.start(g,"extra","相遇",["shi"],"不覆盖约定") and a.serial==serial,"capacity no live eviction")
	var detail="经历".repeat(70)
	Social.add(g,kept,detail,"pledged","shi")
	Social.add(g,kept,detail,"pledged","shi")
	check(a.serial==serial+1 and kept.events.back().text.length()==108,"same long fact only once")
	Social.add(g,kept,detail,"pledged","mi")
	Social.add(g,kept,detail,"pledged","mi","行会")
	check(a.serial==serial+3,"different speakers and sources remain distinct")
	var opening=kept.events.front()
	for i in 200: Social.add(g,kept,"第%d份物证"%i,"pledged","shi")
	check(kept.events.size()==12 and kept.events.front()==opening and Social.valid(g.s),"receipt chain compacted")
	Social.outcome(g,kept,"kept","成功递交")
	Social.outcome(g,kept,"kept","重复递交")
	check(Social.tie(g,"mi","shi").kept==1,"only one relationship outcome")
	for i in 1000:
		var t=Social.start(g,"encounter%d"%i,"相遇",["shi","mi"],"沿岸相遇")
		if not t:
			check(false,"closed slots must turn over")
			break
		Social.outcome(g,t,"resolved","互道平安")
	check(a.pages.size()==60 and a.count.get("resolved",0)==1000 and Social.valid(g.s),"1000 records cycled")
	for i in range(1,60): check(not Social.page(g,"case%d"%i).is_empty(),"live receipt "+str(i))
	print("SOCIAL records=",a.serial," pages=",a.pages.size()," resolved=",a.count.get("resolved",0)," kept=",Social.tie(g,"mi","shi").kept)

func upkeep():
	# Controlled balances test only the existing two-way transfer, not a world fixture.
	var g=World.new("")
	var q=g.s.society
	var e=g.s.econ
	for f in g.s.folk.values(): f.study.credit=0
	var player=g.s.reach.credit
	var rates={0:0,10:0,11:1,14:4,15:5,16:5,39:5,40:6,69:6,70:7,99:7,100:8,129:8,130:9,159:9,160:10,550:10}
	for amount in rates:
		var d=g.s.folk.tao.study
		d.credit=amount
		q.reserve=398
		e.residents=1400
		var before=g.society.wealth(g)
		var expected=rates[amount]
		g.society._upkeep(g)
		check(d.credit==amount-expected,"upkeep tariff "+str(amount))
		check(g.society.wealth(g)==before and g.s.reach.credit==player,"no created money or player levy")
		check(q.reserve==398+mini(2,expected) and e.residents==1400+maxi(0,expected-2),"civic then household")
	print("UPKEEP threshold=40 max=10 preserved=10")

func inventory(path):
	var vault=preload("res://vault.gd").new("")
	var s=vault.read(path)
	check(not s.is_empty(),"valid snapshot")
	if not s: return
	var herbs={}
	var purses={}
	var tide=0
	var count=0
	for id in s.folk:
		var f=s.folk[id]
		purses[id]=f.study.credit
		herbs[id]=f.bag.count("herb")
		if id!="tao": count+=herbs[id]
		tide+=f.bag.count("tide")
	print("STOCK ",JSON.stringify({"name":path.get_base_dir().get_base_dir().get_file(),"gen":path.get_file(),"seconds":roundi(s.clock),"herbs":herbs,"cargo":count,"tide":tide,"market":s.market.herbs,"medicine":s.market.medicine,"purses":purses}))

func upgrade(path,out):
	var old=preload("res://vault.gd").new("").read(path)
	if not old: return check(false,"old fixture validity")
	DirAccess.make_dir_recursive_absolute(out)
	var file=out.path_join(path.get_file())
	check(not FileAccess.file_exists(file) and DirAccess.copy_absolute(path,file)==OK,"new sandbox copy")
	var g=World.new(out)
	var s=g.s
	check(g.vault.seq>0 and not g.vault.damaged and not g.vault.recovered,"load previous release")
	for key in ["clock","world","done","society","econ","sea","annals","market"]:
		check(old[key]==s[key],"retained "+key)
	for id in old.folk:
		var f=s.folk[id]
		for key in ["xp","known","coin","trips","bag","trust","jobs","study","mem"]:
			check(old.folk[id][key]==f[key],"retained "+id+" "+key)
	check(g.save() and g.vault.restore()==s,"upgraded save roundtrip")
	var back=World.new(out)
	check(back.s.folk==s.folk and back.s.annals==s.annals,"reload upgraded")
	print("UPGRADE seconds=",s.clock," previous=",path.get_file()," next=",g.vault.seq," people=",s.folk.size())

func _initialize():
	courier()
	society()
	var args=OS.get_cmdline_user_args()
	upkeep()
	for i in args.size():
		if i!=1: inventory(args[i].replace("\\","/"))
	if args.size()>=2:
		upgrade(args[0].replace("\\","/"),args[1].replace("\\","/"))
	print("EDGES checks=",checks," failures=",errors.size())
	quit(int(not errors.is_empty()))
