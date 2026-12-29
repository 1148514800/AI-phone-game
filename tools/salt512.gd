extends SceneTree
# Separate, offline replay of the original steps with half-hour checkpoints.
# Compare every segment digest and every dry-step total with the full run.
class Port extends "res://tidefolk.gd":
	var demand=0
	var missed=0
	var missing=[]
	var draws=0
	var early=0
	var legacy=false

	func shift(g):
		var c=g.s.sea
		assert(c.ending=="")
		var available=c.stock
		var routine=(c.turns+1)%6==0
		if c.fund>=5 and (routine if legacy else c.stock<=21 and (routine or c.stock<2)):
			draws+=1
			if not routine: early+=1
			available+=3
		for h in c.homes:
			if h.craft==1 and h.store+1+int(h.trained)>=3: available+=1
		available=mini(24,available)
		super(g)
		var asked=2+3*int(weather(g.s)==3)
		assert(c.stock==maxi(0,available-asked))
		demand+=asked
		if asked>available:
			missed+=asked-available
			missing.append([c.turns,asked-available])

class Guild extends "res://guild.gd":
	var interruptions=[]
	var wages=0
	var extra=0
	func remember(g,id,key,words,peer="",delta=0,source="亲历",where=null):
		super(g,id,key,words,peer,delta,source,where)
		if key=="wage": wages+=1
		if key=="work" and "多晒了一包盐" in words: extra+=1
		if key=="replan" and ("码头搬货受阻" in words or "运盐受阻" in words or "盐栈放不下" in words or "盐栈周转金不足" in words):
			var f=g.s.folk[id]
			interruptions.append({"t":roundi(g.s.clock*10),"id":id,"line":words,
				"stock":g.s.sea.stock,"bank":g.s.sea.shell_bank,"effort":f.shore.effort,"due":g.s.clock>=f.arc.wage})

class World extends "res://expedition.gd":
	var seed_text=""
	func _init(folder,world,old):
		seed_text=world
		guild=Guild.new()
		sea.folk=Port.new()
		sea.folk.legacy=old
		super(folder)
	func fresh():
		var state=super()
		state.world=seed_text
		return state
	func _write_snapshot():
		# This auxiliary observer measures no save or load performance.
		save_next=false
		world_dirty=false
		checkpoint=0.0
		retry_in=0.0
		return true

func _initialize(): call_deferred("run")
func run():
	var args=OS.get_cmdline_user_args()
	var folder=args[0].replace("\\","/")
	var start=int(args[1])
	var g=World.new(folder,args[2],args[3]=="511")
	if not start: g.s.begun=true
	assert(absf(g.s.clock-start)<0.01)
	var runs=[]
	var begin=-1
	var dry=0
	var windows=[]
	var wake=[]
	for step in 18000:
		var n=g.s.currents.n
		g.tick(.1,Vector2.ZERO,false)
		var t=start*10+step+1
		if g.s.currents.n!=n and g.s.currents.open.get("k")=="wake":
			wake.append([g.s.currents.n,g.s.sea.stock,g.s.currents.open.load511])
		if g.s.sea.stock==0:
			if begin<0: begin=t
			dry+=1
		elif begin>=0:
			runs.append([begin,t])
			begin=-1
		if t%3000==0:
			windows.append(dry)
			dry=0
	if begin>=0: runs.append([begin,(start+1800)*10+1])
	var digest=g.vault.digest(var_to_bytes(g.s)).hex_encode()
	assert(g.vault.write(g.s))
	var port=g.sea.folk
	print("SALT ",JSON.stringify({"to":start+1800,"digest":digest,"empty_intervals":runs,
		"dry_steps":windows,"units_requested":port.demand,"units_missing":port.missed,
		"short_shifts":port.missing,"club_orders":port.draws,"emergency_orders":port.early,
		"wake_openings":wake,"labor_paid":g.guild.wages,"extra_harvest":g.guild.extra,"issues":g.guild.interruptions}))
	quit()
