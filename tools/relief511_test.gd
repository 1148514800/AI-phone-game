extends "branches58.gd"
# Same real openings. No provider. The offline arm is unattended, the two
# comparison arms choose legal high-level options and otherwise keep ticking.
# Site access, rollback and effect probes run only AFTER the measured audit.
var screen=""
var exposed={}
var recovered={}
var puzzle_count=0

func puzzles():
	for k in C.TYPES:
		for v in 2:
			for need in range(1,5):
				var p=C.relief.puzzle(k,{"need511":need,"v":v})
				var n=p[3]
				check(n in [0,1,2] and p[2].size()==3,"three tactile inputs "+k)
				match k:
					"dew":
						var order=[need,5-need,2]
						if v: order.reverse()
						check(order[n]==order.min() and n==(order.rfind(order.min()) if v else order.find(order.min())),"lowest irrigation")
					"echo": check(int(p[2][n].substr(1,1))+mini(3,need)==4+v,"echo sum")
					"wake": check(posmod(n-mini(2,need-1),3)==(1 if v else 2),"lamp moves with tide")
				puzzle_count+=1

func follow(g,k):
	# Controlled vicinity. Input is exercised through the regular interaction
	# and panel dispatch, with no player credit for the NPCs' work.
	var s=g.s
	var w=g.currents
	var c=s.currents
	var f=c.after[k]
	var at=w.relief.POINT[k]
	var key="post_trail_"+k
	var contribution=c.book.back().duplicate(true)
	var n=f.serial
	var strain=c.strain[k]
	var original=f.won
	var only_player=c.lore.duplicate()
	var wild=s.wild.trails.duplicate(true)
	var old=w.lab.note(s,"player",k).duplicate()
	var post=w.road.page(g,k)
	check(w.relief.hint(g,k) in post[1],"post points to old trail "+k)
	check(w.relief.hint(g,k) in w.lab.journal(g)[1],"journal carries lead "+k)
	var app=Harness.new(g)
	app.page=key
	var p=w.relief.puzzle(k,f)
	var choice="trail511_%d_%d"%[n,p[3]]
	var saved=s.duplicate(true)
	w.action(app,choice)
	check(g.s==saved,"remote repair refused "+k)
	s.p.pos=at
	screen=""
	g.panel.connect(func(v):screen=v)
	g.interact(key)
	if not check(g.map.open(at) and screen==key,"real site opens "+k): return
	var view=w.road.page(g,key.trim_prefix("post_"))
	check(view[2][p[3]][1]==choice and view[1].has(p[0]),"visible clue and correct input "+k)
	var bad=s.duplicate(true)
	bad.currents.after[k].need511=5
	check(not w.valid(bad),"invalid pressure denied "+k)
	bad=s.duplicate(true)
	bad.currents.after[k].serial=-1
	check(not w.valid(bad),"unrelated case denied "+k)
	for monster in s.monsters:
		if monster.pos.distance_to(at)<5: monster.pos=Vector2(36,119)
	saved=s.duplicate(true)
	w.action(app,"trail511_%d_%d"%[n-1,p[3]])
	for i in 3:
		if i!=p[3]: w.action(app,view[2][i][1])
	check(g.s==saved,"wrong or stale solution earns nothing "+k)
	var folder=g.vault.folder
	g.vault.folder=folder.path_join("missing").path_join("slot")
	w.action(app,choice)
	check(g.vault.failed and g.s==saved,"failed side save rolls back "+k)
	g.vault.folder=folder
	w.action(app,choice)
	s=g.s
	c=s.currents
	f=c.after[k]
	if not check(f.get("side511",false) and f.won and not w.relief.active(g,k),"one use side valve "+k): return
	check(c.strain[k]==maxi(0,strain-int(not original)),"one pending fault removed "+k)
	check(c.lore==only_player and s.wild.trails==wild and not c.book.back().player and c.book.back().actors==contribution.actors,"no false joint credit, no relic or lore "+k)
	var learned=w.lab.note(s,"player",k)
	check(learned.seen==old.seen+1 and learned.proof==old.proof and learned.lesson==old.lesson,"one observation, no free proof "+k)
	if contribution.actors:
		var memory=w.relief.brief(g,contribution.actors[0],k)
		check(memory.has("上次亲历") and not "另行" in memory["上次亲历"],"no second-hand repair in firsthand record "+k)
	else:
		check(contribution.method=="lost" and c.book.back().actors.is_empty(),"missed adventure stays missed "+k)
	var forgery=s.duplicate(true)
	forgery.currents.after[k].erase("side511")
	check(not w.valid(forgery),"spent valve cannot be reopened "+k)
	saved=s.duplicate(true)
	app.page=key
	w.action(app,choice)
	check(g.s==saved and g.vault.restore()==saved,"durable and idempotent "+k)
	g=boot(g)
	s=g.s
	c=s.currents
	f=c.after[k]
	f.pulse=s.clock
	s.clock+=1.7
	match k:
		"dew": s.water=0
		"echo": s.shots=[{"pos":at},{"pos":at+Vector2(11,0)}]
		"wake": s.p.protected_until=0.
	g.currents.tick(g,.1)
	match k:
		"dew": check(s.water==1,"water flows to second site")
		"echo": check(s.shots.size()==1 and s.shots[0].pos!=at,"only nearby missile dispelled")
		"wake": check(s.p.protected_until>s.clock,"light protects player")
	msg("AFTERCARE",{"k":k,"puzzle":view[1],"receipt":c.book.back().follow,"faults":[strain,c.strain[k]],"from_NPC":contribution.actors,"observed":learned.seen-old.seen,"fixture":"player proximity, monster clearance and effect probe"})
	s.clock=f.until+.1
	g.currents.tick(g,.1)
	check(k not in c.after and not g.currents.relief.active(g,k),"expires after recovery "+k)

func missed(path,k):
	var g=fork(path)
	var s=g.s
	var w=g.currents
	var c=s.currents
	var e=c.open
	var bad=s.duplicate(true)
	bad.currents.open.load511=3
	check(not w.valid(bad),"malformed load rejected "+k)
	var audits=c.checks59
	# Controlled deadline, real timeout settlement. No credit to the scout.
	s.clock=e.end
	if not check(w.finish(g,e,[],false,"lost") and c.checks59==audits and c.book.back().method=="lost","deadline closes without audit "+k): return
	if not check(w.relief.active(g,k) and c.book.back().actors.is_empty(),"side repair survives missed window "+k): return
	follow(boot(g),k)

func compare(path,k,mode):
	var g=fork(path)
	var s=g.s
	var w=g.currents
	var c=s.currents
	var e=c.open
	var n=c.n
	var lead=e.lead
	var start=s.clock
	var from=w.relief.brief(g,lead,k)
	var case_before=c.checks59
	var offer=g.plan_context(lead,"field")
	check(offer.status["异象调查"]["复查"]==from["复查"],"same pressure exposed to planning "+k)
	if mode=="pair":
		var peers=offer.options.keys().filter(func(v):return v.begins_with("seek_peer_"))
		var matched=peers.filter(func(v):return w.relief.complements(g,k,lead,v.trim_prefix("seek_peer_")))
		var peer=matched[0] if matched else peers[0]
		if not request(g,lead,peer): return
		if not request(g,peer.trim_prefix("seek_peer_"),"assist_field"): return
	elif mode=="trace":
		if not request(g,lead,"solo_trace"): return
	for i in 3200:
		if mode=="trace" and e.phase=="review":
			if not request(g,lead,"take_reading"): return
		g.tick(dt,Vector2.ZERO,false)
		if not c.open and c.after.get(k,{}).has("need511"): break
	if not check(c.open.is_empty() and c.n==n and c.after.get(k,{}).has("need511") and c.checks59==case_before+1,"one offscreen audit "+k+"/"+mode): return
	var f=c.after[k]
	var row=c.book.back()
	check(not row.player and row.origin==("本地" if mode=="offline" else "模拟"),"provenance "+k+"/"+mode)
	check(row.method!="lost" and row.actors.has(lead),"autonomous response "+k+"/"+mode)
	check(f.won==(f.strength>=f.need511) and f.won==(c.strain[k]==0),"audited by actual conditions "+k+"/"+mode)
	check(w.relief.active(g,k) and not g.vault.failed,"optional follow-up "+k)
	msg("SURVEY",{"k":k,"start":FileAccess.get_sha256(path),"arm":mode,"seconds":snappedf(s.clock-start,.1),"forecast":from,"actors":row.actors,"method":row.method,"follow":row.follow,"source":row.origin,"need":f.need511,"strength":f.strength,"won":f.won,"strain":c.strain[k]})
	if not f.won: exposed[k]=true
	if f.won: recovered[k]=true
	if mode!="offline": follow(boot(g),k)

func run():
	puzzles()
	var path=OS.get_cmdline_user_args()[0].replace("\\","/")
	var roots=select_roots(path)
	for k in roots:
		missed(roots[k],k)
		for mode in ["offline","pair","trace"]: compare(roots[k],k,mode)
	check(exposed.size()>0 and recovered.size()>0 and exposed.keys().any(func(k):return k in recovered),"same opening, different outcome")
	msg("SUMMARY",{"checks":checks,"failed":issues.size(),"cold_reads":boots,"copies":serial,"puzzles":puzzle_count,"provider":"none","arms":["offline","synthetic choice pair","synthetic choice trace"]})
	quit(int(not issues.is_empty()))
