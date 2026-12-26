extends SceneTree
# Offline comparison only. Both projects run this unchanged driver.
# The long run steps a fresh, autonomous world at 60 Hz without rendering.
class World extends "res://expedition.gd":
	func fresh():
		var state=super()
		state.world="573057305730573057305730"
		return state

var errors=[]

func require(ok,label):
	if not ok and label not in errors: errors.append(label)

func summarize(samples):
	if not samples: return {}
	var n=samples.size()
	var total=0
	var above_8=0
	var above_16=0
	for value in samples:
		total+=value
		above_8+=int(value>8000)
		above_16+=int(value>16667)
	samples.sort()
	return {"n":n,"total_us":total,"mean_us":snappedf(float(total)/n,.01),
		"p50_us":samples[ceili(n*.5)-1],"p95_us":samples[ceili(n*.95)-1],
		"p99_us":samples[ceili(n*.99)-1],"max_us":samples[-1],
		"above_8ms":above_8,"above_16_667ms":above_16}

func _initialize():
	var args=OS.get_cmdline_user_args()
	var battle=args[0]=="battle"
	var seconds=int(args[1])
	var hz=int(args[2])
	var dt=1.0/hz
	var folder="user://profile-"+Crypto.new().generate_random_bytes(9).hex_encode()
	var g=World.new(folder)
	var s=g.s
	s.begun=true
	var wealth=g.society.wealth(g)
	var shells=g.People.shell_total(s)
	# Same high-load fixture as simulation573.gd. Keep it separate from the
	# autonomous run and exercise the real cooldowns, actors, spells and disk.
	if battle:
		s.p.pos=g.CAMP
		require(g.meet(true,35),"party")
		s.skills=["fire","gale","bolt"]
		s.p.pos=Vector2(56,78)
		s.x.pos=Vector2(57,79)
		for i in 6:
			s.monsters.append(g.make_enemy("bench"+str(i),Vector2(51+i*2,78+(2 if i%2 else -2)),i%2==1,10000,i==0))
	var initial=g.vault.seq
	var generations=0
	var spells=0
	var written=0
	var ticks=[]
	var writes=[]
	var ordinary=[]
	var snapshots=[]
	var last=0
	var longest_gap=0
	for i in seconds*hz:
		var seq=g.vault.seq
		var start=Time.get_ticks_usec()
		if battle:
			s.p.hp=100
			s.x.hp=82
			s.energy=100
			if i%30==0 and g.spell(s.skills[spells%3]): spells+=1
		g.tick(dt,Vector2.ZERO,battle)
		var elapsed=Time.get_ticks_usec()-start
		ticks.append(elapsed)
		require(not g.vault.failed,"failed automatic save")
		if seq!=g.vault.seq:
			writes.append(elapsed)
			longest_gap=maxi(longest_gap,i+1-last)
			last=i+1
			for n in range(seq+1,g.vault.seq+1):
				var f=FileAccess.open(folder.path_join("%012d.sav"%n),FileAccess.READ)
				require(f!=null,"missing published save")
				if f:
					written+=f.get_length()
					f.close()
				generations+=1
		else:
			ordinary.append(elapsed)
		# Observations are outside the timing window. They do not checkpoint.
		if (i+1)%(60*hz)==0 or i+1==seconds*hz:
			snapshots.append(g.vault.digest(var_to_bytes(s)).hex_encode())
			require(g.society.wealth(g)==wealth,"coins")
			require(g.People.shell_total(s)==shells,"shells")
			for id in g.guild.IDS:
				require(g.map.open(g.guild.actor(s,id).pos),"resident "+id)
	require(generations==g.vault.seq-initial,"generation count")
	require(g.s==s,"live world")
	if battle: require(spells>0,"spells")
	elif seconds>=300: require(s.econ.shifts>0 and s.sea.visits>0 and s.annals.serial>0,"autonomy")
	require(g.save() and g.vault.restore()==s,"final manual roundtrip")
	require(g.vault.versions().size()==5,"five generations")
	var report={"case":args[0],"seconds":seconds,"hz":hz,"errors":errors,
		"generations_in_ticks":generations,"published_bytes_in_ticks":written,
		"max_ticks_between_writes":maxi(longest_gap,seconds*hz-last),
		"ticks":summarize(ticks),"write_ticks":summarize(writes),
		"ordinary_ticks":summarize(ordinary),"state_sha256":snapshots,
		"final_payload_bytes":var_to_bytes(s).size(),"activity":{
			"spells":spells,"residents":s.folk.size(),"mobs":s.monsters.size(),
			"shifts":s.econ.shifts,"sea_visits":s.sea.visits,"shipments":s.econ.loads,
			"contracts":s.saga.completed,"annals":s.annals.serial,"coins":wealth,"shells":shells}}
	if g.has_meta("requests"): report.requests=g.get_meta("requests")
	print("SAVE574 ",JSON.stringify(report))
	quit(int(not errors.is_empty()))
