extends SceneTree
# Real simulation, no renderer, model, injected rewards or shortened timers.
# One process represents a closed interval; the Python driver reopens the slot.
const R = preload("res://registry.gd")
const Society = preload("res://society.gd")
const Supply = preload("res://supply.gd")
class World extends "res://expedition.gd":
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
		people[id]={"habit510":g.currents.road.style(s,id),"expert511":s.currents.get("expertise",{}).get(id,{}),"recent511":g.currents.road.habit(s,id),
			"last510":s.currents.habits.get(id,[]).duplicate(),"role":p.role,"shift":p.epoch,"wins":p.wins,"trips":f.trips,"xp":f.xp,
			"shipments":s.society.trips[id],"mem":f.mem.size(),"anchors":p.anchors.size(),
			"ore59":f.bag.count("tide"),"coin59":f.coin,"lab59":s.currents.get("lab",{}).get(id,{}),"items":f.bag.size(),"known":f.known.size(),"skill_count":f.study.skills.size(),
			"research":s.wild.notes.get(id,{}),"fail":m.get("failed",0),"complete":m.get("completed",0),
			"aim":f.get("arc",{}).get("state",""),"longest_static_s":maximum[id],"moves":moves[id]}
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
	print("RESULT ",JSON.stringify(info))
	quit(int(not failures.is_empty()))
