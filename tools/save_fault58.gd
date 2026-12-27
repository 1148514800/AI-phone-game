extends SceneTree
# Controlled fixtures only. Run through save_fault58.py in disposable profiles.
const W=preload("res://expedition.gd")
const Vault=preload("res://vault.gd")
var errors=[]
var checks=[]
var slot=""

func verify(result,label):
	if result: checks.append(label)
	else: errors.append(label)

func historic(src):
	var v=Vault.new(slot)
	var old=v.read(src)
	verify(not old.is_empty(),"old full raw snapshot")
	if old.is_empty(): return
	var f=FileAccess.open(slot.path_join("000000000001.sav"),FileAccess.WRITE)
	f.store_buffer(FileAccess.get_file_as_bytes(src))
	f.close()
	var g=W.new(slot)
	verify(g.vault.seq==1 and not g.vault.recovered,"historical generation selected")
	verify(old.done==g.s.done and old.study==g.s.study and old.market==g.s.market,"quest and equipment continuity")
	verify(old.econ==g.s.econ and old.society.contracts==g.s.society.contracts,"contract and store continuity")
	for id in old.folk:
		var a=old.folk[id]
		var b=g.s.folk[id]
		verify(a.mem==b.mem and a.trust==b.trust and a.study==b.study and a.xp==b.xp,"history retained "+id)
	verify(g.save() and g.vault.seq==2 and g.vault.restore()==g.s,"compression round trip")
	var latest=slot.path_join(g.vault.versions()[0])
	var raw=FileAccess.get_file_as_bytes(latest)
	verify(raw.decode_u32(32)==Vault.PACKED_MAGIC and raw.size()<raw.decode_u32(36),"compressed header and length")
	verify(FileAccess.get_file_as_bytes(slot.path_join("000000000001.sav"))==FileAccess.get_file_as_bytes(src),"old bytes untouched")
	# Reject a header with a valid checksum but an excessive decoded length.
	var broken=raw.slice(32)
	broken.encode_u32(4,Vault.MAX_PACKED_RAW+1)
	f=FileAccess.open(latest,FileAccess.WRITE)
	f.store_buffer(v.digest(broken))
	f.store_buffer(broken)
	f.close()
	verify(v.restore()==old and v.recovered and v.seq==2 and not v.damaged,"bad size falls back to uncompressed predecessor")
	verify(g.save() and g.vault.seq==3 and g.vault.restore()==g.s,"replace from previous, skip damaged generation")
	var restart=W.new(slot)
	verify(not restart.vault.recovered and restart.s.done==g.s.done and restart.s.folk==g.s.folk and restart.s.annals==g.s.annals,"post-upgrade restart intact")

func deliveries():
	var g=W.new(slot)
	var value=g.society.wealth(g)
	var teams=[["mi","shi"],["xia","wu"]]
	var orders=[]
	for i in 2:
		var o=g.s.econ.orders[i]
		orders.append(o)
		verify(g.supply.claim(g,o.id,teams[i]),"reserve "+str(i))
		for id in o.crew: g.guild.actor(g.s,id).pos=g.supply.SITES[o.src]
		verify(g.supply.pickup(g,o.id),"pickup "+str(i))
		for id in o.crew: g.guild.actor(g.s,id).pos=g.supply.SITES[o.dst]
	g.society.refresh(g)
	verify(g.save(),"both loads in transit")
	var prev=g.s.duplicate(true)
	for o in orders:
		verify(g.supply.deliver(g,o.id),"deliver "+str(o.id))
	g.society.refresh(g)
	var after=g.s.duplicate(true)
	verify(after.society.contracts.size()==2 and g.society.wealth(g)==value,"two receipts, conserved funds")
	for o in orders:
		for id in o.crew:
			var a=prev.folk[id]
			var b=after.folk[id]
			verify(b.xp==a.xp+1 and b.study.credit>a.study.credit and b.mem.size()>a.mem.size(),"real growth and earnings "+id)
	# Inject storage failure after both in-memory deliveries. The autosave
	# scheduler retains that world for retry; the old file cannot be half-paid.
	g.vault.folder=slot.path_join("absent")
	g.autosave(.02)
	verify(g.vault.failed and g.vault.seq==1 and g.retry_in>0,"failed publication remains pending")
	verify(Vault.new(slot).restore()==prev,"prior in-flight state complete")
	g.vault.folder=slot
	g.autosave(1.1)
	verify(not g.vault.failed and g.vault.seq==2 and g.vault.restore()==after,"both delivered in one retry")
	# Mutate nested collections after commitment: no reference into a snapshot.
	g.s.folk.wu.mem.clear()
	g.s.society.contracts.clear()
	g.s.econ.sent.clear()
	verify(g.vault.restore()==after,"post-save mutations isolated")
	var restart=W.new(slot)
	verify(restart.s.folk==after.folk and restart.s.econ==after.econ and restart.s.annals==after.annals,"all actors and shared histories survive")
	for o in orders: verify(not restart.supply.deliver(restart,o.id),"no replay "+str(o.id))
	verify(restart.s.society.contracts==after.society.contracts and restart.society.wealth(restart)==value,"no repeated fees")
	var oldkey=restart.s.folk.wu.mem[-1]
	oldkey.key=&"supply"
	verify(restart.save() and oldkey.key is StringName,"writing never mutates interned live keys")
	var reload=restart.vault.restore()
	verify(reload.folk.wu.mem[-1].key is String and reload.folk.wu.mem[-1].key=="supply","read normalises the legacy key")
	oldkey.key=null
	verify(not restart.save() and restart.vault.restore()==reload,"invalid memory refused without publication")
	var orphan=reload.duplicate(true)
	orphan.navigation="current"
	orphan.erase("currents")
	verify(not restart.vault.write(orphan) and restart.vault.restore()==reload,"unbound current navigation refused")
	if reload.has("currents"):
		var damaged=reload.duplicate(true)
		damaged.currents.open={"phase":"walk"}
		verify(not restart.vault.write(damaged) and restart.vault.restore()==reload,"malformed event refused")
		damaged.market.erase("team")
		verify(not restart.vault.write(damaged) and restart.vault.restore()==reload,"bad market rejected before reading event actors")

# Controlled physical positions and injury, not a live model or observed play.
class Screen:
	extends RefCounted
	var g
	var page=""
	func show_page(next):
		page=next
		if page=="current58": g.currents.opened=g.s.currents.n
	func toast(_line,_sound): pass

func event_restart(src):
	var screen=Screen.new()
	DirAccess.make_dir_recursive_absolute(slot)
	var file=FileAccess.open(slot.path_join(src.get_file()),FileAccess.WRITE)
	file.store_buffer(FileAccess.get_file_as_bytes(src))
	file.close()
	var g=W.new(slot)
	screen.g=g
	var lead=""
	for i in 7000:
		g.tick(.1,Vector2.ZERO,false)
		var pending=g.s.currents.open
		if pending and pending.phase=="scout" and "ask_traveler" in g.currents.context(g,pending.lead).get("options",{}):
			lead=pending.lead
			break
	verify(lead!="" and not g.vault.failed,"spontaneous investigation with admissible invitation")
	if lead=="": return
	verify(g.currents.decide(g,lead,"ask_traveler","本地",""),"selected eligible offer")
	g.currents.action(screen,"current58")
	verify(g.save() and g.s.currents.open.phase=="offer","offer checkpoint")
	var before=g.s.duplicate(true)
	g.vault.folder=slot.path_join("absent")
	g.currents.action(screen,"cur58_yes")
	verify(g.vault.failed and g.s==before and Vault.new(slot).restore()==before,"failed invitation commit rolled back")
	g.vault.folder=slot
	g.currents.action(screen,"cur58_yes")
	verify(g.s.currents.open.signed and g.s.navigation=="current","accepted offer after recovery")
	g=W.new(slot)
	screen.g=g
	var e=g.s.currents.open
	verify(e.signed and e.lead==lead and e.phase=="walk","reloaded signed mission")
	# Preserve integer actor HP and the one consumed ration across a save.
	# A float here made every following generation fail validation.
	var wounded=g.guild.actor(g.s,lead)
	wounded.hp=36
	wounded.meal32=0.0
	g.s.folk[lead].rations=2
	g.currents.journey(g,e,.16)
	verify(wounded.hp is int and wounded.hp==64 and g.s.folk[lead].rations==1,"meal keeps integer HP and consumes one ration")
	verify(g.save(),"healed investigator can checkpoint")
	if errors: return
	g=W.new(slot)
	screen.g=g
	e=g.s.currents.open
	wounded=g.guild.actor(g.s,lead)
	verify(wounded.hp==64 and not g.party.can_eat(g,wounded) and g.s.folk[lead].rations==1,"restored HP, meal cooldown and single debit")
	g.guild.actor(g.s,lead).hp=20
	g.currents.journey(g,e,.16)
	verify(not e.signed and not e.share and e.said=="" and e.source=="" and "player" in e.miss and e.phase=="open","injury invalidates old agreement")
	verify(g.save(),"save released team")
	g=W.new(slot)
	screen.g=g
	e=g.s.currents.open
	verify(not e.crew and not e.signed and e.lead=="" and not e.steps and e.tactic=="trace","no phantom participant after restart")
	var key=e.k
	g.s.p.pos=g.currents.site(e,false)[1]
	for m in g.s.monsters:
		if g.in_reach(m.pos,7): m.hp=0
	g.currents.action(screen,"current58")
	g.currents.action(screen,"cur58_scan")
	verify(e.scan and g.s.navigation=="current","player can inspect same site")
	g.s.p.pos=g.currents.site(e,true)[1]
	for m in g.s.monsters:
		if g.in_reach(m.pos,7): m.hp=0
	g.currents.action(screen,"current58")
	var choice="cur58_"+str(e.clue)
	before=g.s.duplicate(true)
	g.vault.folder=slot.path_join("absent")
	g.currents.action(screen,choice)
	verify(g.vault.failed and g.s==before and not key in g.s.currents.lore,"failed reward commit restored progress")
	g.vault.folder=slot
	g.currents.action(screen,choice)
	var c=g.s.currents
	verify(not c.open and c.lore.get(key)=="player" and c.book[-1].actors==[],"solo result after interrupted journey")
	var seq=g.vault.seq
	screen.page="current58"
	g.currents.action(screen,choice)
	verify(g.vault.seq==seq and g.vault.restore()==g.s,"stale reward button has no effect")
	g.study.equip(g,"player",g.currents.EQUIP[key])
	g.s.water=1
	g.currents.use(g,key)
	var until=c.cooling
	verify(until>g.s.clock and g.save(),"equipment effect persisted")
	g=W.new(slot)
	verify(g.s.currents.cooling==until and g.s.currents.book==c.book,"cooldown and history restored")
	var state=g.s.duplicate(true)
	g.currents.use(g,key)
	verify(g.s==state,"restarting cannot refresh equipment effect")

func _initialize():
	var args=OS.get_cmdline_user_args()
	slot=args[1].replace("\\","/")
	match args[0]:
		"old": historic(args[2])
		"crews": deliveries()
		"field": event_restart(args[2])
		"mismatch":
			var g=W.new(slot)
			verify(not g.save() and g.vault.failed and g.vault.seq==0 and not g.vault.versions(),"mismatched temporary decode rejected")
		_: errors.append("unknown test")
	print("SAVE58 ",JSON.stringify({"errors":errors,"checks":checks}))
	quit(int(not errors.is_empty()))
