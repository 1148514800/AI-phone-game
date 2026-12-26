extends SceneTree
# Launched by save_fault574.py in a fresh scratch directory for each case.
const Game=preload("res://expedition.gd")
const Vault=preload("res://vault.gd")
const Travel=preload("res://travel.gd")
var errors=[]
var checks=[]
var result={}

func check(ok,label):
	if not ok: errors.append(label)
	else: checks.append(label)

func pause_for_kill(folder):
	var f=FileAccess.open(folder.path_join("kill.here"),FileAccess.WRITE)
	f.store_string("ready")
	f.close()
	OS.delay_msec(30000)
	check(false,"missed termination")

func prepare_fixture(folder):
	var g=Game.new(folder)
	g.s.p.pos=g.DESK
	g.s.begun=true
	g.s.pack.append("frost")
	g.s.sample=true
	check(g.vault.seq==0 and g.save() and g.vault.seq==1,"unpaid seed")

func interrupted(folder,phase):
	var g=Game.new(folder)
	check(g.vault.seq==1 and g.s.sample and not g.s.paid,"loaded pre-transaction state")
	if phase=="first":
		# The success signal is emitted after the first generation is published
		# and before the extra copy is requested by finish().
		g.notice.connect(func(_message,sound):
			if sound=="success": pause_for_kill(folder))
	var accepted=g.finish(false)
	if phase=="acknowledged":
		if accepted and g.vault.seq==3:
			g.s.food=101
			g.s.desk.clear()
			pause_for_kill(folder)
	check(false,"did not reach kill marker")

func inspect(folder,seq,recovered):
	var g=Game.new(folder)
	var v=g.vault
	check(v.seq==seq and v.recovered==recovered and not v.damaged,"expected generation and recovery status")
	if seq==1:
		check(g.s.pack==["frost"] and not g.s.paid and g.s.rank==0 and g.s.food==3,"previous generation intact")
		check(g.finish(false) and v.seq==3,"retry publishes two generations")
	check(g.s.paid and g.s.pack==[] and g.s.desk==["frost"] and g.s.rank==1 and g.s.food==5,"exactly one payment")
	check(not g.finish(false) and not g.finish(true),"both replays rejected")
	var back=Game.new(folder)
	check(back.s.paid and back.s.food==5 and back.s.rank==1 and not back.finish(false),"restart rejects replay")

func failed_write(folder,mode):
	var g=Game.new(folder)
	var before=g.s.duplicate(true)
	var v=g.vault
	var old=v.restore()
	var accepted=g.finish(false)
	check(v.failed,"failed write visible")
	if mode=="second_copy":
		check(accepted and v.seq==2 and g.s.paid and g.s.food==5,"acknowledged first copy remains committed")
	else:
		check(not accepted and v.seq==1 and g.s==before,"whole transaction rolled back")
		check(v.restore()==old and v.versions().size()==1,"disk unchanged")

func damaged(folder):
	var g=Game.new(folder)
	check(g.vault.damaged and not g.save() and g.vault.failed,"no overwrite when every generation is damaged")

func scheduler(folder):
	var g=Game.new(folder)
	var v=g.vault
	check(g.save() and v.seq==1,"initial manual generation")
	for i in 240:
		g.world_dirty=true
		g.autosave(1./60.)
		if i==238: check(v.seq==1,"239 notifications coalesced")
	check(v.seq==2 and not g.world_dirty,"continuous activity cannot postpone four-second deadline")
	g.world_dirty=true
	g.save_next=true
	g.autosave(1./60.)
	check(v.seq==3 and not g.world_dirty and not g.save_next,"urgent wins over queued activity")
	g.world_dirty=true
	g.s.p.pos=g.CAMP
	check(g.meet(true,35) and v.seq==4,"immediate party transaction")
	g.autosave(1./60.)
	check(v.seq==4 and not g.world_dirty,"covered changes not written twice")
	for i in 599: g.autosave(1./60.)
	check(v.seq==5,"quiet ten-second checkpoint")
	g.world_dirty=true
	v.folder=folder.path_join("missing")
	g.autosave(4.)
	check(v.seq==5 and v.failed and g.world_dirty,"I/O error keeps request pending")
	v.folder=folder
	g.autosave(.5)
	check(v.seq==5,"failed checkpoint backoff")
	g.autosave(.5)
	check(v.seq==6 and not v.failed and v.restore()==g.s,"retry after storage recovers")
	v.folder=folder.path_join("missing")
	g.save_next=true
	g.autosave(.01)
	v.folder=folder
	g.save_next=true
	g.autosave(.01)
	check(v.seq==7 and not v.failed,"urgent event bypasses backoff")
	check(v.versions().size()==5,"five-generation rotation")
	var bad=g.s.duplicate(true)
	bad.food=NAN
	check(not v.write(bad) and v.seq==7 and v.restore()==g.s,"invalid semantic state refused")

func freight(folder):
	var g=Game.new(folder)
	var initial=g.society.wealth(g)
	var order=g.s.econ.orders[0]
	var task="take_"+str(order.id)
	check(g.society.command(g,task) and not g.society.command(g,task),"single freight reservation")
	g.s.p.pos=g.supply.SITES[order.src]
	check(g.society.command(g,"handoff"),"pickup checkpoint")
	g=Game.new(folder)
	g.s.p.pos=g.supply.SITES[order.dst]
	var prior=g.s.duplicate(true)
	g.vault.folder=folder.path_join("missing")
	check(not g.society.command(g,"handoff") and g.s==prior,"failed delivery rolls back cargo and balances")
	g.vault.folder=folder
	check(g.society.command(g,"handoff") and not g.society.command(g,"handoff"),"delivery pays once")
	g=Game.new(folder)
	check(not g.society.command(g,"handoff") and not g.society.command(g,task),"delivery cannot be reclaimed after restart")
	check(g.society.wealth(g)==initial and g.s.reach.credit==prior.reach.credit+order.fee and g.s.society.contracts.size()==1,"closed ledger, one receipt")

func historic(folder,kind):
	var v=Vault.new(folder)
	if kind in ["schema1","schema2"]:
		var t=Travel.new("")
		var old=t.fresh() if kind=="schema1" else t.s
		old.schema=1 if kind=="schema1" else 2
		old.world="574057405740574057405740"
		old.clock=81.0
		old.trust=4
		old.pack=["ore0"]
		check(v.write(old),"generated legacy fixture")
	var original=v.restore()
	if original.is_empty():
		check(false,"historical fixture unreadable")
		return
	var g=Game.new(folder)
	check(g.s.schema==3 and not g.vault.recovered and not g.vault.damaged,"historical load without fallback")
	for key in ["world","clock","trust","rank","pack","desk","xia_pack","sample","paid","done","food"]:
		if key in original: check(g.s[key]==original[key],"retained "+key)
	# sea.setup restores the already unlocked tide spell on old stage-3+ slots.
	var expected=original.get("skills",["fire"]).duplicate()
	if original.get("sea",{}).get("stage",0)>=3 and "tide" not in expected:
		expected.append("tide")
	check(g.s.skills==expected,"all learned skills and historical tide unlock")
	if kind=="schema1": check(g.s.save_hint and g.s.skills==["fire"],"legacy hint and initial spell")
	result["migration_sha256"]=v.digest(var_to_bytes(g.s)).hex_encode()
	check(g.save() and g.vault.seq==2 and g.vault.restore()==g.s,"migrated roundtrip")
	var restored=Game.new(folder)
	check(restored.s.folk==g.s.folk and restored.s.annals==g.s.annals and restored.s.done==g.s.done,"restored histories")
	check(restored.society.wealth(restored)==g.society.wealth(g) and restored.People.shell_total(restored.s)==g.People.shell_total(g.s),"restored accounts")

func _initialize():
	var args=OS.get_cmdline_user_args()
	var mode=args[0]
	var folder=args[1]
	match mode:
		"seed": prepare_fixture(folder)
		"first","acknowledged","partial","staged": interrupted(folder,mode)
		"inspect": inspect(folder,int(args[2]),args[3]=="recovered")
		"header","body","silent_short","second_copy": failed_write(folder,mode)
		"damaged": damaged(folder)
		"scheduler": scheduler(folder)
		"freight": freight(folder)
		"historic": historic(folder,args[2])
		_: check(false,"unknown test")
	result["checks"]=checks
	result["errors"]=errors
	print("SAVE574 ",JSON.stringify(result))
	quit(int(not errors.is_empty()))
