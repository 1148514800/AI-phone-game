extends SceneTree
# No provider. Two initial seeds and real local ticks, then controlled boundary probes.
const Game=preload("res://expedition.gd")
var count=0
var failed=0

func check(ok,label):
	count+=1
	if not ok: failed+=1
	print("PASS " if ok else "FAIL ",label)

func fresh(number):
	var g=Game.new("user://tales-"+Crypto.new().generate_random_bytes(10).hex_encode())
	g.s.reach.seed=number
	return g

func total(ledger):
	var result=0
	for id in ledger: result+=ledger[id]
	return result

func observe(n):
	var g=fresh(n)
	var stages=[]
	var restored=false
	for frame in 25*142:
		g.tick(0.04,Vector2.ZERO,false)
		var q=g.s.saga
		var stage=q.dialog.get("step",q.team.get("phase",""))
		if stage!="" and stage not in stages:
			stages.append(stage)
			print("TRACE ",n," t=",int(g.s.clock)," ",stage," ",q.event.title," ",q.dialog.get("offer","")," ",q.team.get("ids",[]))
		if not restored and stage=="return":
			check(g.save(),"Save before settlement")
			g=Game.new(g.vault.folder)
			restored=g.s.saga.team==q.team
		if q.completed>0: break
	var s=g.s
	var q=s.saga
	check(restored and not q.team and q.completed==1 and s.p.pos==g.HOME,"No player action required, return and disband after reload")
	if not q.chronicle: return ""
	var r=q.chronicle[0]
	print("RESULT ",n," ",r," ",q.links)
	check(stages==["open","reply","prep","out","return"],"Two autonomous speakers, preparation, journey and settlement")
	check(r.hits.size()>=2 and r.awards.size()==2 and total(r.awards)==6 and "player" not in r.awards,"Multiple combatants, one finite purse")
	check(s.reach.credit==3 and q.links.wu_tao.shared==1 and q.links.tao_wu.shared==1,"Shared history and player funds separate")
	if r.lead=="wu":
		check("gale" in s.folk.tao.study.skills and "gale" in q.links.tao_wu.mentor,"Teacher and spell remembered")
		check(s.folk.tao.study.xp.get("gale",0)>0 and s.folk.tao.mem.any(func(m):return m.key=="cast_gale"),"Autonomous student uses new wind spell in combat")
	else:
		check(q.links.tao_wu.deals==1 and q.links.wu_tao.deals==1,"Both sides retain the trade")
	if r.title=="西桥护药": check(s.market.medicine>0,"Medicine replenished")
	else: check(s.camp_stock==3,"Stores replenished")
	var before=q.duplicate(true)
	g.tales.finish(g,true)
	check(q==before and g.save(),"No duplicate claim")
	g=Game.new(g.vault.folder)
	check(g.s.saga==before and g.s.folk==s.folk,"Material outcomes and relationships persisted")
	for i in 25*90:
		g.tick(.04,Vector2.ZERO,false)
		if g.s.saga.event: break
	check(g.s.saga.event and g.s.saga.event.title!=r.title,"Changed demand produces a different next commission")
	return r.title

func stale():
	var g=fresh(71)
	for i in 100:
		g.tick(.04,Vector2.ZERO,false)
		if g.tales.speaker(g)!="": break
	var d=g.s.saga.dialog
	if not d:
		check(false,"Expected live offer")
		return
	check(g.tales.answer(g,d.a,"rally","","本地"),"Make proposal")
	var before=g.s.folk.duplicate(true)
	for id in g.s.saga.event.foes: g.combat.harm(g,g.by_id(id),600)
	check(not g.tales.answer(g,d.b,"agree","","本地") and not g.tales.can_recruit(g,"shi"),"Last kill invalidates pending proposal and recruitment")
	check(not g.s.saga.team and g.s.folk==before,"No late side effects")
	for i in 10: g.tick(.04,Vector2.ZERO,false)
	check(g.s.reach.credit==9 and not g.s.saga.dialog and g.s.saga.completed==1,"Independent response pays once, without the team")
	g=fresh(71)
	g.tales.post(g)
	check(g.tales.command(g,"lead_shi") and g.tales.command(g,"lead_mi"),"Player recruits two allies")
	check(not g.tales.command(g,"lead_mi") and not g.guild.join(g,"tao"),"No second membership or pact")
	var s=g.s
	var t=s.saga.team
	var bad=s.duplicate(true)
	bad.erase("saga")
	bad.navigation="auto"
	check(not g.vault.write(bad),"Orphaned event targets cannot be mistaken for a legacy save")
	bad=s.duplicate(true)
	bad.saga.team.ids.append("shi")
	check(not g.vault.write(bad),"Duplicate actor rejected")
	bad=s.duplicate(true)
	bad.saga.team.hits={"tao":0}
	check(not g.vault.write(bad),"Zero-hit outsider rejected")
	g.vault.damaged=true
	check(not g.tales.command(g,"lead_xia") and g.s.saga.team.ids==["shi","mi"],"Failed enlistment rolls back")
	g.vault.damaged=false
	s=g.s
	t=s.saga.team
	t.phase="out"
	for id in s.saga.event.foes:
		g.combat.harm(g,g.by_id(id),10,false,"ally","shi")
		g.combat.harm(g,g.by_id(id),1000)
	t.phase="return"
	check(g.tales.command(g,"leave") and not g.tales.member(g,"player"),"Can leave on return")
	check(s.saga.team and s.saga.team.hits.get("shi",0)>0 and s.reach.credit==3,"Contribution survives departure without instant payout")
	g.tales.finish(g,true)
	check(s.reach.credit==3 and s.saga.chronicle[0].awards.size()==2,"No last-hit theft by abandoning the party")
	var old=fresh(9)
	for field in ["saga","society","econ","careers"]: old.s.erase(field)
	check(old.save() and Game.new(old.vault.folder).s.saga.serial==0,"Migrate a pre-team save without posting rewards")

func extra():
	var g=fresh(819957)
	for frame in 25*90:
		g.tick(.04,Vector2.ZERO,false)
		if g.s.saga.completed: break
	check(g.s.saga.links.get("tao_wu",{}).get("deals",0)==1,"Autonomous fair trade during a different journey")
	var s=g.s
	var pool=preload("res://request_pool.gd").new()
	g=fresh(71)
	s=g.s
	g.tales.post(g)
	var old=pool.team_snapshot(g,"shi")
	g.tales.start(g,["shi","mi"],"shi","equal")
	check(old!=pool.team_snapshot(g,"shi"),"Unsent solo messages cannot cross a new team agreement")
	var t=s.saga.team
	t.player=true
	t.phase="out"
	s.p.pos=s.saga.event.at
	g.band.tick(g,.04)
	s.p.pos=g.HOME
	for code in s.saga.event.foes:
		g.combat.harm(g,g.by_id(code),1000,false,"ally","shi")
	g.tales.finish(g,true)
	check(not "player" in s.saga.chronicle[0].awards and s.reach.credit==3,"A bystander does not earn a share")
	g=fresh(71)
	s=g.s
	s.reach.alarm=2
	g.tales.post(g)
	s.reach.flow="town"
	s.reach.alarm=0
	for code in s.saga.event.foes: g.combat.harm(g,g.by_id(code),1000)
	g.tales.finish(g,true)
	check(s.reach.alarm==0 and g.save(),"Repair during an expedition stays effective")
	g=fresh(71)
	s=g.s
	g.tales.post(g)
	g.tales.start(g,["shi","mi"],"shi","equal")
	check(g.tales.command(g,"decline") and not g.tales.can_join(g),"Declining keeps the band independent")
	for code in s.saga.event.foes: g.combat.harm(g,g.by_id(code),1000)
	g.tales.finish(g,true)
	check(s.reach.credit==9 and s.saga.links.shi_player.rival==1 and s.folk.shi.trust.player<0,"Winning before another band creates competition")

func _init():
	extra()
	var a=observe(71)
	var b=observe(72)
	check(a!=b and a!="" and b!="","Different world histories")
	stale()
	print("PASS tales32" if failed==0 else "FAIL tales32"," checks=",count," failed=",failed)
	quit(int(failed!=0))
