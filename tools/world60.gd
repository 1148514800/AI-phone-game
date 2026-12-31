extends SceneTree
# Real simulation, no renderer, model, injected rewards or shortened timers.
# One process represents a closed interval; the Python driver reopens the slot.
const R = preload("res://registry.gd")
const Society = preload("res://society.gd")
const Supply = preload("res://supply.gd")
class Observer extends "res://guild.gd":
	# Collect receipts as they are written. Old memories are pruned by the game.
	var flow=[]
	var carried={}
	var here={}
	var dry=0
	var wakes=0
	var alarm=0
	var hold={}
	var spare=0
	var wounds=0
	var cast=0
	var delivered=0
	var load_id=0
	var loaded=0

	func record(g,kind,id,details={}):
		var a=actor(g.s,id)
		var line={"t":snappedf(g.s.clock,.01),"event":kind,"id":id,"at":[roundi(a.pos.x),roundi(a.pos.y)],
			"stock":g.s.folk[id].bag.count("tide")}
		line.merge(details)
		flow.append(line)

	func remember(g,id,key,words,peer="",delta=0,source="亲历",where=null):
		super(g,id,key,words,peer,delta,source,where)
		if key=="experiment59":
			if words.begins_with("用夜潮矿加固"): record(g,"bind",id,{"n":g.s.currents.n})
			if words.begins_with("将夜潮矿磨成止血粉"): record(g,"heal",id,{"hp":actor(g.s,id).hp})
		if key in ["ore512","station512"]:
			var site="home" if key=="station512" else "smith"
			var target=g.supply.SITES[site] if peer=="" else actor(g.s,peer).pos
			var use="station" if site=="home" else "forge" if peer=="" else "survey" if g.currents.held(g,peer) else "wound"
			var payee=g.s.folk[id].study.credit
			var payer=g.s.econ.shops[site].cash if peer=="" else g.s.folk[peer].study.credit
			record(g,"sale",id,{"peer":peer,"receipt":words,"purpose":use,"seller_after":payee,
				"buyer_after":payer,"n":g.s.currents.n,"distance":actor(g.s,id).pos.distance_to(target)})

	func shipment(s,restored=false):
		var e=s.econ
		var l=e.get("tide512",{})
		if delivered<l.get("sent",0):
			if not restored:
				var row=s.society.contracts.filter(func(r):return r.good=="ore").front()
				flow.append({"event":"deliver","order":row.id,"t":snappedf(s.clock,.01),"crew":row.crew,"fee":row.fee})
			delivered=l.sent
		if loaded==e.loads: return
		loaded=e.loads
		if l.get("station",0)<=delivered: return
		for order in e.orders:
			if order.good=="ore" and order.stage=="carry" and order.id!=load_id:
				load_id=order.id
				if not restored:
					flow.append({"event":"load","order":load_id,"t":snappedf(s.clock,.01),"crew":order.crew,"qty":order.qty})

	func survey(g,e):
		var s=g.s
		var c=s.currents
		if c.open or not c.book or c.book.back().n!=c.n: return
		var f=c.after[e.k]
		var stock={}
		for id in IDS:
			var qty=s.folk[id].bag.count("tide")
			if qty: stock[id]=qty
		var need=g.currents.relief.assessment(g,e.k,f).need if f.has("load511") else -1
		flow.append({"t":snappedf(s.clock,.01),"event":"survey","n":c.n,"k":e.k,"need":need,
			"method":c.book.back().method,"crew":c.book.back().actors,"strength":f.get("strength",0),
			"stock":stock,"ward":int(c.stones.get(e.k)=="local")})

	func inventory(g,elapsed):
		var s=g.s
		var holders=0
		var injured=0
		for id in IDS:
			var a=actor(s,id)
			var qty=s.folk[id].bag.count("tide")
			if qty:
				holders+=qty
				hold[id]=hold.get(id,0)+elapsed*qty
				if here.has(id): carried[id]=carried.get(id,0.0)+a.pos.distance_to(here[id])
				here[id]=a.pos
			else:
				here.erase(id)
				if a.hp>0 and a.hp<=g.party.max_hp(id)-12 and a.hurt<=0 and not g.currents.held(g,id): injured+=1
		wounds+=injured*elapsed
		if holders: spare+=injured*elapsed

# Independent transaction reconstruction. A household with cargo may not
# deliver at the salt pan, sell twice, or lose cargo when the quay is full.
class SaltAudit extends "res://tidefolk.gd":
	var demand=0
	var shortage=0
	var unit_loads=0
	var delivered=0
	var dry_shifts=0
	var shifts=0
	var reserve=0
	var total=0
	func shift(g):
		var c=g.s.sea
		var stores=[]
		var available=c.stock
		if c.fund>=5 and c.stock<=21 and ((c.turns+1)%6==0 or c.stock<2): available+=3
		for h in c.homes:
			var n=mini(6,h.store+1+int(h.trained))
			if h.craft==1 and n>=3 and available<24:
				available+=1
				n-=3
			stores.append([n,h.get("pan60",false)])
		super(g)
		for i in stores.size():
			var h=c.homes[i]
			var pair=stores[i]
			if h.get("pan60",false) and not pair[1]:
				assert(h.craft!=1 and h.port==3 and pair[0]>=4 and h.store==pair[0]-4)
				unit_loads+=1
			else:
				assert(h.store==pair[0])
				if pair[1] and not h.get("pan60",false):
					assert(h.port==2 and available<24)
					delivered+=1
					available+=1
		var asked=(1 if c.ending=="fleet" else 2)+3*int(weather(g.s)==3)
		assert(c.stock==maxi(0,available-asked))
		shifts+=1
		total+=c.stock
		reserve+=int(c.stock==0)
		demand+=asked
		shortage+=maxi(0,asked-available)
		dry_shifts+=int(asked>available)

class World extends "res://expedition.gd":
	func _init(path):
		if OS.get_environment("MT_LEDGER512")!="":
			guild=Observer.new()
			sea.folk=SaltAudit.new()
		super(path)
		if guild is Observer:
			currents.test_trace=guild.survey
			guild.alarm=s.reach.alarm
			guild.cast=s.econ.get("tide512",{}).get("cast",0)
			guild.shipment(s,true)

	func on_kill(m,is_player,caster=""):
		var who=fighter
		super(m,is_player,caster)
		if guild is Observer and m.id=="tide" and who!="": guild.record(self,"drop",who)

	func fresh():
		var state=super()
		state.world=OS.get_environment("MT_SEED58")
		assert(state.world.length()==24 and state.world.is_valid_hex_number())
		return state

var start_case=0
var fields=[]
var failures=[]
var ticks=[]
var writes=[]
var counters={}
var totals={}
var bytes_written=0
var moves={}
var observed={}
var blocked={}
var maximum={}
var episodes=[]
var last_seq=0
var new_events={}
var first_tick=0

func expect(test,label):
	if not test and label not in failures:
		failures.append(label)
		print("FAIL ",label)

func timing(values):
	if not values: return {}
	values.sort()
	var n=values.size()
	var total=0
	var slow=0
	for us in values:
		total+=us
		if us>16667: slow+=1
	return {"steps":n,"sum_us":total,"p95_us":values[ceili(n*.95)-1],"p99_us":values[ceili(n*.99)-1],"max_us":values.back(),"above_16ms":slow}

func watch(g,elapsed):
	var s=g.s
	if g.guild is Observer: g.guild.inventory(g,elapsed)
	expect(g.currents.valid(s),"current state")
	for row in s.currents.book:
		if row.n>start_case and (not fields or fields.back().n<row.n): fields.append(row)
	for id in R.IDS:
		var f=s.folk[id]
		var a=g.guild.actor(s,id)
		var key=[a.pos.snapped(Vector2(.25,.25)),f.mission,f.jobs.duplicate(),f.get("shore",{}).get("dest",""),f.trips,s.society.trips[id]]
		if observed.has(id) and observed[id]==key:
			blocked[id]+=elapsed
			maximum[id]=maxi(maximum[id],blocked[id])
			if blocked[id]==180: episodes.append([id,roundi(s.clock),str(a.pos),f.jobs.duplicate(),f.mission,g.guild.state(g,id)])
		else:
			if observed.has(id) and observed[id][0]!=key[0]: moves[id]+=1
			blocked[id]=0
			observed[id]=key
		expect(g.map.open(a.pos),"resident on terrain "+id)
		expect(f.mem.size()<=32 and f.dialog.size()<=6,"memory cap "+id)
		expect(f.rations>=0 and f.study.credit>=0,"supplies "+id)
		if id in R.ISLAND:
			expect(f.mind.started==f.mind.completed+f.mind.failed+int(f.mind.mode!=""),"action ledger "+id)
			expect(g.Agent.Goals.valid(f.arc),"goal envelope "+id)
	var event_counts=s.annals.count
	for status in event_counts:
		var n=event_counts[status]
		expect(n>=counters.get(status,0),"nonmonotone society "+status)
		counters[status]=n
	var count=0
	for n in event_counts.values(): count+=n
	expect(count==s.annals.serial,"event sequence")
	for key in ["ore","type","meal","book"]:
		var n=s.econ.sent[key]
		expect(n>=totals.get(key,0),"nonmonotone sales "+key)
		totals[key]=n
	for row in s.society.contracts:
		if row.id<=last_seq: continue
		new_events[row.id]=1
	expect(g.Social.valid(s) and s.annals.pages.size()<=60,"annals structure")
	expect(Supply.valid(s) and Society.valid(s),"economic invariants")
	expect(g.society.wealth(g)==s.society.base,"wealth")
	expect(g.People.shell_total(s)==s.sea.shell_total,"shell balance")

func sample(g,offset):
	var s=g.s
	var active=0
	var youngest=s.annals.serial
	for row in s.annals.pages:
		if row.state in ["open","pledged"]: active+=1
		youngest=mini(youngest,row.id)
	var people={}
	for id in R.IDS:
		var f=s.folk[id]
		var p=s.annals.people[id]
		var m=f.get("mind",{})
		var recent=g.currents.road.habit(s,id) if g.currents.road.has_method("habit") else g.currents.road.style(s,id)
		people[id]={"habit510":g.currents.road.style(s,id),"expert511":s.currents.get("expertise",{}).get(id,{}),"recent511":recent,
			"last510":s.currents.habits.get(id,[]).duplicate(),"role":p.role,"shift":p.epoch,"wins":p.wins,"trips":f.trips,"xp":f.xp,
			"shipments":s.society.trips[id],"mem":f.mem.size(),"anchors":p.anchors.size(),
			"ore59":f.bag.count("tide"),"coin59":f.coin,"lab59":s.currents.get("lab",{}).get(id,{}),"items":f.bag.size(),"known":f.known.size(),"skill_count":f.study.skills.size(),
			"research":s.wild.notes.get(id,{}),"fail":m.get("failed",0),"complete":m.get("completed",0),
			"aim":f.get("arc",{}).get("state",""),"longest_static_s":maximum[id],"moves":moves[id]}
		if g.guild is Observer:
			people[id].credit=f.study.credit
			people[id].voyages512=s.get("voyages",{}).get("reports",{}).get(id,{})
			if g.currents.road.has_method("deployed"):
				people[id].applied512=["guard","scout","weave","aid"].filter(func(key):return g.currents.road.Craft.applied(s,id,key))
			people[id].shells=f.get("shells",0)
			people[id].job=f.jobs.front() if f.jobs else ""
			people[id].mission=f.mission
			people[id].hp=g.guild.actor(s,id).hp
			people[id].salt=f.get("shore",{}).get("salt",0)
	var shops={}
	for id in s.econ.shops:
		var v=s.econ.shops[id]
		shops[id]=[v.cash,v.stock]
	var row={"audit59":[s.currents.get("checks59",0),s.currents.get("repairs59",0),s.currents.get("used59",0)],"recent59":s.currents.book.slice(-4),"seconds":roundi(s.clock),"elapsed_ms":Time.get_ticks_msec()-first_tick,
		"tick":timing(ticks),"write_tick":timing(writes),"seq":g.vault.seq,
		"step":offset,"bytes_written":bytes_written,"raw_bytes":var_to_bytes(s).size()+32,"snapshot_bytes":FileAccess.open(g.vault.folder.path_join("%012d.sav"%g.vault.seq),FileAccess.READ).get_length(),"seed":s.world,"completed":s.currents.n-int(not s.currents.open.is_empty()),"field_memory":s.currents.book.size(),
		"heap_bytes":OS.get_static_memory_usage(),"nodes":get_node_count(),
		"resource_count":Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),"objects":Performance.get_monitor(Performance.OBJECT_COUNT),
		"events":s.annals.serial,"resident_events":s.market.seq,"player_events":s.events.size(),
		"pages":s.annals.pages.size(),"oldest_page":youngest,"active":active,"ties":s.annals.ties.size(),
		"outcomes":s.annals.count,"journal":s.sea.journal.size(),"people":people,
		"sea_visits":s.sea.visits,"battles":s.sea.fights,"sales":s.sea.ships,"clubs":s.society.groups.size(),
		"orders_created":s.econ.seq,"cancelled":s.econ.cancelled,"shifts":s.econ.shifts,
		"goods_sent":s.econ.sent,"shops":shops,"loads":s.econ.loads,"commissions":s.saga.completed,
		"wealth":g.society.wealth(g),"reserve":s.society.reserve,"shells":g.People.shell_total(s),"households":s.econ.residents,
		"food":s.camp_stock,"tide":s.sea.stock,"completed_flags":s.done.size()}
	if g.guild is Observer:
		var obs=g.guild
		row.economy={"flow":obs.flow,"dry_steps":obs.dry,"spawns":obs.wakes,"held_unit_s":obs.hold,
			"carried_distance":obs.carried,"wound_s":obs.wounds,"wound_with_spare_s":obs.spare,
			"sea_fund":s.sea.fund,"shell_bank":s.sea.shell_bank,"short":s.econ.short,
			"made":s.econ.made,"used":s.econ.used,"purse":g.supply.totals(g),"credits":s.society.earned,
			"escrow_orders":s.econ.orders.size(),"returns":s.econ.returned,"pump":s.reach.flow,"smelting":s.econ.get("tide512",{})}
		obs.flow=[]
		obs.hold={}
		obs.carried={}
		obs.spare=0
		obs.wounds=0
		obs.dry=0
		obs.wakes=0
	print("SAMPLE ",JSON.stringify(row))
	ticks.clear()
	writes.clear()

func _initialize(): call_deferred("run")

func run():
	var args=OS.get_cmdline_user_args()
	assert(args.size()==4 and args[0].is_absolute_path())
	var folder=args[0].replace("\\","/")
	var from=int(args[1])
	var duration=int(args[2])
	var hz=int(args[3])
	var g=World.new(folder)
	var s=g.s
	if from==0:
		expect(g.vault.seq==0,"not a fresh folder")
		s.begun=true
	else:
		expect(not g.vault.recovered and not g.vault.damaged and g.vault.seq>0,"cold restore")
		var restored=g.vault.restore()
		var changed=[]
		for key in s:
			if not restored.has(key) or s[key]!=restored[key]: changed.append(key)
		print("LOAD ",JSON.stringify({"seconds":from,"seq":g.vault.seq,"digest":g.vault.digest(var_to_bytes(restored)).hex_encode(),"changed":changed}))
		expect(s.currents==restored.currents and s.folk==restored.folk and s.annals==restored.annals and s.econ==restored.econ and s.done==restored.done,"critical data survives boot")
	expect(absf(s.clock-from)<.01,"starting clock")
	start_case=s.currents.n-int(not s.currents.open.is_empty())
	last_seq=s.econ.seq
	for id in R.IDS:
		moves[id]=0
		maximum[id]=0
	watch(g,0)
	first_tick=Time.get_ticks_msec()
	for i in duration*hz:
		var seq=g.vault.seq
		var t=Time.get_ticks_usec()
		g.tick(1.0/hz,Vector2.ZERO,false)
		var elapsed=Time.get_ticks_usec()-t
		if g.guild is Observer:
			if g.s.sea.stock==0: g.guild.dry+=1
			if g.s.econ.has("tide512"): g.guild.shipment(g.s)
			if g.s.econ.has("tide512") and g.s.econ.tide512.cast>g.guild.cast:
				g.guild.flow.append({"t":snappedf(g.s.clock,.01),"event":"smelt","shift":g.s.econ.shifts})
				g.guild.cast=g.s.econ.tide512.cast
			if g.s.reach.alarm==2 and g.guild.alarm!=2: g.guild.wakes+=1
			g.guild.alarm=g.s.reach.alarm
		ticks.append(elapsed)
		if g.vault.seq!=seq:
			writes.append(elapsed)
			for k in range(seq+1,g.vault.seq+1):
				var file=FileAccess.open(folder.path_join("%012d.sav"%k),FileAccess.READ)
				expect(file!=null,"missing generation")
				if file:
					bytes_written+=file.get_length()
					file.close()
		expect(not g.vault.failed and not g.vault.recovered,"disk error")
		if (i+1)%(5*hz)==0: watch(g,5)
		if (i+1)%(300*hz)==0 or i+1==duration*hz:
			sample(g,i+1)
			if failures: break
	var digest=g.vault.digest(var_to_bytes(g.s)).hex_encode()
	var t=Time.get_ticks_usec()
	expect(g.save(),"final manual save")
	var saved=Time.get_ticks_usec()-t
	expect(g.vault.restore()==g.s,"full manual roundtrip")
	expect(g.vault.versions().size()<=5,"generation retention")
	expect(absf(g.s.clock-from-duration)<.01,"elapsed game time")
	var info={"investigations":fields,"seed":g.s.world,"from":from,"to":roundi(g.s.clock),"hz":hz,"seq":g.vault.seq,"manual_us":saved,"writes_bytes":bytes_written,
		"digest":digest,"new_contracts":new_events.size(),"stationary_180s":episodes,"errors":failures}
	if g.sea.folk is SaltAudit:
		var audit=g.sea.folk
		info.salt60={"demand":audit.demand,"short":audit.shortage,"loads":audit.unit_loads,"delivered":audit.delivered,"dry_shifts":audit.dry_shifts,"shifts":audit.shifts,"empty":audit.reserve,"sum_stock":audit.total,"cargo":g.s.sea.homes.filter(func(h):return h.get("pan60",false)).size()}
	print("RESULT ",JSON.stringify(info))
	quit(int(not failures.is_empty()))
