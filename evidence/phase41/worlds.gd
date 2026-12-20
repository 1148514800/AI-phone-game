extends SceneTree
# Zero player input. All transactions, routes and decisions belong to the engine.
const World=preload("res://expedition.gd")
var errors=0
func _initialize(): call_deferred("play")

func require(ok,msg):
	if ok: return
	print("FAIL ",msg)
	errors+=1

func run_world(number,duration):
	var folder="user://durable41-"+Crypto.new().generate_random_bytes(10).hex_encode()
	var g=World.new(folder)
	g.s.reach.seed=number
	var reloads=0
	var company_ids=[]
	var last_delivered=0
	var missions=0
	var voc={}
	var min_coins=10000
	var minimum=10000
	var high=0
	var shared=0
	var previous=0
	var first=0
	var changed=false
	var delivered={}
	var last_epoch=0
	var last_line=0
	var flags={}
	for frame in duration*25:
		g.tick(0.04,Vector2.ZERO,false)
		var s=g.s
		var q=s.society
		if s.saga.completed!=missions:
			missions=s.saga.completed
			print("NOTICE ",number," ",JSON.stringify(s.saga.chronicle.front()))
		if q.contracts and q.contracts[0].id!=last_delivered:
			var batch=[]
			for receipt in q.contracts:
				if receipt.id==last_delivered: break
				batch.push_front(receipt)
			for p in batch:
				require(p.id not in delivered,"duplicate order")
				delivered[p.id]=true
				last_delivered=p.id
				last_epoch=int(s.clock)
				if not first: first=last_epoch
				if p.crew.size()>1: shared+=1
				print("FREIGHT ",number," ",JSON.stringify(p))
			var shipped=0
			for n in s.econ.sent.values(): shipped+=n
			require(delivered.size()*2==shipped,"all receipts in same-step settlements")
		if q.log and q.log[0].at>last_line:
			for e in q.log:
				if e.at>last_line: print("LEDGER ",number," ",JSON.stringify(e))
			last_line=q.log.front().at
		if frame%125==0:
			var total=g.society.wealth(g)
			require(total==q.base,"balance "+str(total)+" vs "+str(q.base)+" at "+str(int(s.clock)))
			var copper=0
			for id in g.guild.IDS:
				var f=s.folk[id]
				copper+=f.coin
				require(mini(f.study.credit,f.rations)>=0 and g.map.open(g.guild.actor(s,id).pos),"stock or collision "+id)
				if id in voc and voc[id]!=s.careers[id].focus: changed=true
				voc[id]=s.careers[id].focus
			require(copper==28,"copper")
			require(g.supply.valid(s) and g.society.valid(s),"account validation")
			require(s.p.pos==g.HOME and s.reach.credit==3,"idle player")
			for c in q.groups:
				if c.id not in company_ids: company_ids.append(c.id)
				high=maxi(high,c.level)
			min_coins=mini(min_coins,s.econ.residents)
			minimum=mini(minimum,q.reserve)
			if frame%1500==0:
				var live=s.econ.orders.filter(func(item):return item.crew.size()>0)
				print("MONTH ",number," ",JSON.stringify({"time":int(s.clock),"shops":s.econ.shops,"ledger":g.supply.totals(g),"orders":live,"guild":q.reserve,"worth":total,"organisations":q.groups,"goals":voc,"life":q.life}))
			if errors>0: break
		if frame%1425==629:
			var saved=g.save()
			g=World.new(folder)
			require(saved and g.s.econ==s.econ and g.s.society==q and g.s.folk==s.folk and g.s.saga==s.saga and g.s.careers==s.careers and g.s.echo==s.echo,"restore in flight "+str(frame))
			reloads+=1
	var s=g.s
	var q=s.society
	var result={"seed":number,"seconds":roundi(s.clock),"notices":s.saga.completed,"finished":delivered.size(),"shared":shared,"first":first,"last":last_epoch,"reloads":reloads,"min_public":minimum,"min_residents":min_coins,"funds":g.supply.totals(g),"sent":s.econ.sent,"made":s.econ.made,"used":s.econ.used,"cancelled":s.econ.cancelled,"trips":q.trips,"earned":q.earned,"dividend":q.dividend,"max_level":high,"ever_formed":company_ids,"concurrent":q.max_active,"parallel":q.simultaneous,"careers":s.careers,"career_changed":changed,"end_groups":q.groups,"life":q.life,"wealth":g.society.wealth(g),"base":q.base}
	print("END ",JSON.stringify(result))
	if duration>=900:
		require(shared>0 and q.simultaneous>=2 and high>=2 and delivered.size()>=6 and reloads>=15,"alive and evolving")
		require(last_epoch>duration-300 and s.econ.sent.values().all(func(v):return v>0),"recent deliveries and all product lines")

func play():
	var args=OS.get_cmdline_user_args()
	var duration=1800 if not args else int(args[0])
	for number in [71,72,819957]:
		run_world(number,duration)
		if errors>0: break
	print("PASS world economies" if not errors else "FAIL economies "+str(errors))
	quit(int(errors>0))
