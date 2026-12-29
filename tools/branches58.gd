extends SceneTree
# Branch QA, no provider and no AI transport. Discover simultaneous legal
# choices in an actual old post-story save. Copy one save to all arms.
# High-level choices are synthetic. Movement, combat, prices, resources,
# agreements, clues, cast costs, region effects and writes use game code.
const W=preload("res://expedition.gd")
const C=preload("res://currents58.gd")
const UI=preload("res://current_ui58.gd")
var slot="user://branches58-"+Crypto.new().generate_random_bytes(8).hex_encode()
var checks=0
var issues=[]
var boots=0
var serial=0
var dt=.1

class Harness:
	var g
	var page="current58"
	var tip=""
	func _init(world): g=world
	func toast(text,_style): tip=text
	func show_page(id): page=id

func check(ok,what):
	checks+=1
	if not ok:
		print("FAIL ",what)
		issues.append(what)
	return ok

func msg(tag,row):
	print(tag," ",JSON.stringify(row))

func _initialize(): call_deferred("run")

func snapshot(g):
	if not check(g.save() and g.vault.restore()==g.s,"save identical"): return ""
	return ProjectSettings.globalize_path(g.vault.folder.path_join("%012d.sav"%g.vault.seq))

func fork(path):
	serial+=1
	var dir=slot+"-"+str(serial)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var to=ProjectSettings.globalize_path(dir.path_join(path.get_file()))
	check(DirAccess.copy_absolute(path,to)==OK and FileAccess.get_sha256(path)==FileAccess.get_sha256(to),"identical input bytes")
	var g=W.new(dir)
	check(g.vault.seq>0 and not g.vault.recovered and not g.vault.damaged,"load branch")
	return g

func boot(g):
	var p=snapshot(g)
	if p=="": return g
	var fresh=W.new(g.vault.folder)
	check(fresh.s==g.s and not fresh.vault.damaged and not fresh.vault.recovered,"cold read matches")
	boots+=1
	return fresh

func click(g,key,visible=true,age=0):
	var a=Harness.new(g)
	var c=g.s.currents
	var page=UI.copy(g)
	var id="cur58_"+key
	if visible: check(page[2].any(func(o):return o[1]==id),"actual button "+key+" "+str(page))
	g.currents.opened=c.n-age
	check(g.currents.action(a,id),"dispatch button "+key)
	return a.tip

func request(g,id,key):
	var d=g.plan_context(id,"field")
	if not check(d and (key=="decline" or key in d.options),"engine offers "+id+" "+key+" "+str(d.get("options",{}))): return false
	return check(g.accept_plan(id,key,"","模拟","field"),"synthetic choice "+key)

func capture(g,id,k,partner):
	var f=g.s.folk[id]
	var a=g.guild.actor(g.s,id)
	return {"name":g.guild.tag(id),"food":f.rations,"trips":f.trips,"studied":f.study.notes.duplicate(),
		"trust":f.trust.get(partner,0),"partner":partner,"cases":f.rounds.get("field58_"+k,0),
		"research":g.s.annals.people[id].scores.get("research",0),"position":str(a.pos.round()),"health":a.hp,
		"skill":g.currents.spell(g,id,k),"focus":a.get("focus31",100.0)}

func world(g,k):
	var s=g.s
	return {"at":snappedf(s.clock,.1),"done":s.paid,"route":s.route,"lore":s.currents.lore.get(k,""),
		"water":s.water,"health":s.p.hp,"energy":snappedf(s.energy,.1),"player":str(s.p.pos.round()),"stock":s.market.patch,
		"weather":g.sea.Folk.weather(s),"days":s.market.season,"turns":s.sea.turns,"ore":s.econ.sent.ore,
		"books":s.currents.book.size(),"after":s.currents.after.get(k,{}).duplicate(),"seen":s.currents.seen.duplicate()}

func observe(g,k,key):
	var s=g.s
	var w=g.currents
	var c=s.currents
	var e=c.open
	var old=s.duplicate(true)
	var num=c.n
	# Expired/stale requests and malformed text must not create outcomes.
	check(not g.accept_plan(e.lead,"solo_trace","已经修好","模拟","field") and s==old,"reject unearned history")
	var folder=g.vault.folder
	g.vault.folder=folder.path_join("absent").path_join("slot")
	check(not g.accept_plan(e.lead,key,"","模拟","field") and g.vault.failed and g.s==old,"interrupted choice rollback")
	g.vault.folder=folder
	g=boot(g)
	check(g.s.currents.n==num,"same case after failure")
	return g

func replay(g):
	var c=g.s.currents
	var event=c.book.back().duplicate(true)
	var k=event.k
	var saved=g.s.duplicate(true)
	click(g,"spell",false)
	click(g,"join",false)
	click(g,"1",false)
	check(g.s==saved,"late completion ignored "+k)
	g=boot(g)
	check(g.s==saved and g.s.currents.book.back()==event and g.s.currents.open.is_empty(),"one settlement after boot "+k)
	return g

func origin(g,k):
	var e=g.s.currents.open
	var s=g.s
	var m=g.sea.Folk.weather(s)
	var before=s.currents.seen.duplicate()
	match k:
		"wake": check(m in [1,2] and s.sea.turns>=before[k],"mist pressure")
		"dew": check(s.market.season>=before[k] and (s.market.herbs<2 or s.market.patch<3 or s.camp_stock<2),"shortage pressure")
		"echo": check(s.econ.sent.ore>=before[k],"freight pressure")
	msg("ROOT",{"event":k,"cause":e.cause,"world":world(g,k),"start":g.currents.site(e,false)[0],"finish":g.currents.site(e,true)[0],"lead":e.lead,"partners":g.currents.candidates(g,e)})

func select_roots(path):
	var g=fork(path)
	var s=g.s
	var first=s.clock
	var initial={"dew":s.market.season,"echo":s.econ.sent.ore,"wake":s.sea.turns}
	check(s.currents.seen==initial,"migration consumes no old pressure")
	check(s.paid and s.route!="","post-story origin")
	msg("INPUT",{"sha256":FileAccess.get_sha256(path),"world":s.world,"position":str(s.p.pos),"clock":s.clock,"baseline":initial,"skills":s.skills,"slots":s.study.slots,"route":s.route})
	var roots={}
	var last=0
	for i in 18000:
		var old=s.currents.seen.duplicate()
		g.tick(dt,Vector2.ZERO,false)
		if g.vault.failed:
			check(false,"driver write failure")
			break
		var e=s.currents.open
		if not e: continue
		if last!=s.currents.n:
			last=s.currents.n
			var k=e.k
			check(s.currents.seen[k]-old[k]>=(2 if k=="echo" else 1),"fresh pressure "+k)
			msg("PRESSURE",{"k":k,"variant":e.v,"cause":e.cause,"delta":s.currents.seen[k]-old[k],"stock":s.market.patch,"herbs":s.market.herbs,"food":s.camp_stock,"weather":g.sea.Folk.weather(s),"clock":roundi(s.clock)})
		if e.phase!="scout" or roots.has(e.k) or not g.currents.candidates(g,e): continue
		var d=g.plan_context(e.lead,"field")
		if not d or not d.options.keys().any(func(k):return k.begins_with("seek_peer_")): continue
		origin(g,e.k)
		var dst=slot+"-"+e.k
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dst))
		var input=snapshot(g)
		if not input: break
		var output=ProjectSettings.globalize_path(dst.path_join(input.get_file()))
		check(DirAccess.copy_absolute(input,output)==OK and FileAccess.get_sha256(input)==FileAccess.get_sha256(output),"persist root "+e.k)
		roots[e.k]=output
		if roots.size()==3: break
	check(roots.size()==3,"all three natural simultaneous decisions")
	msg("SEARCH",{"elapsed":snappedf(s.clock-first,.1),"detected":s.currents.n,"natural_history":s.currents.book,"branches":roots.keys()})
	return roots

func powers(g,k):
	# Controlled effect probes after saving the real outcome. Do not simulate
	# receipt of a rare item, a shot or an empty flask as a player achievement.
	var s=g.s
	var w=g.currents
	check(k in s.currents.after and s.currents.after[k].won,"standing regional change "+k)
	s.clock+=1.6
	if k=="dew": s.water=1
	if k=="wake": s.p.protected_until=0.
	if k=="echo":
		s.shots=[{"pos":s.p.pos,"damage":7},{"pos":s.p.pos+Vector2(10,0),"damage":3}]
	w.tick(g,dt)
	match k:
		"dew": check(s.water==2,"fresh channel refilled flask")
		"echo": check(s.shots.size()==1 and s.shots.front().damage==3,"field intercepts only nearby thorn")
		"wake": check(s.p.protected_until>s.clock,"lantern guards a traveller")
	# Exercise the equipment gate and seven-second cooldown with the world
	# already credited. No writes below this point, discard the probe copy.
	var item=C.EQUIP[k]
	if not g.study.equipped(g,"player",item):
		check(not w.available(g,k),"missing equipment keeps technique dormant")
		g.study.equip(g,"player",item)
	check(w.available(g,k),"technique plus matching item")
	s.p.combo=0
	s.p.protected_until=0.
	w.use(g,k)
	check(s.currents.cooling==s.clock+7,"technique cooldown")
	match k:
		"dew": check(s.water==3,"gear regained water")
		"echo": check(s.p.combo==1 and s.p.next_cut>s.clock,"gear follow-through")
		"wake": check(s.p.protected_until>s.clock,"gear shield")
	s.water=1
	s.p.combo=0
	s.p.protected_until=0.
	w.use(g,k)
	check(s.water==1 and s.p.combo==0 and s.p.protected_until==0.,"no cooldown bypass")
	s.clock=s.currents.after[k].until+.1
	w.tick(g,dt)
	check(not k in s.currents.after,"region eventually settles")

func terminal(path,k,key):
	var g=fork(path)
	var s=g.s
	var e=s.currents.open
	var w=g.currents
	var panel=UI.copy(g)
	var answer=-1
	for i in 2:
		if panel[1].any(func(h):return C.SIGNS[k][i] in h): answer=i
	if not check(answer>=0,"visible clue "+k): return
	var old=s.duplicate(true)
	click(g,str(1-answer))
	check(s==old,"wrong answer gives no reward")
	var action=str(answer) if key=="trace" else key
	if key=="spell":
		s.energy=25.0
		click(g,"spell")
		check(s.currents.open and s.energy==25.,"deny unpaid spell")
		s.energy=old.energy
		s.spell_cd=1.
		click(g,"spell")
		check(s.currents.open and s.energy==old.energy,"deny cooling spell")
		s.spell_cd=old.spell_cd
	var folder=g.vault.folder
	g.vault.folder=folder.path_join("absent").path_join("slot")
	click(g,action)
	check(g.vault.failed and g.s==old,"interrupted reward and consumption rollback "+k+" "+key)
	g.vault.folder=folder
	g=boot(g)
	click(g,action)
	s=g.s
	if not check(not s.currents.open,"resolution "+k+" "+key): return
	var entry=s.currents.book.back()
	check(entry.method==key and entry.player and s.currents.lore.has(k),"truthful record "+k+" "+key)
	check(s.energy==old.energy-(26 if key=="spell" else 0),"exact cast debit")
	check(s.water==old.water-int(key=="trace" and k=="dew"),"manual solution water cost")
	if key=="spell":
		check(s.spell_cd>0 and g.currents.spell(g,"player",k) in s.study.notes,"casting and practice")
	msg("SOLUTION",{"k":k,"input":key,"receipt":entry,"energy_before":old.energy,"energy_after":s.energy,"water_before":old.water,"water_after":s.water,"visible":C.SIGNS[k][answer]})
	g=replay(g)
	if key=="trace":
		if g.s.currents.has("lab"): reviews(snapshot(g),k)
		powers(g,k)

func reviews(path,k):
	# Same real endpoint, inject the same accumulated strain, vary only the decision.
	for bind in [false,true]:
		var g=fork(path)
		var s=g.s
		var c=s.currents
		var lab=g.currents.lab
		var f=c.after[k]
		for magic in lab.PAIR[k]: g.study.learn(g,"player",magic)
		c.strain[k]=3
		s.energy=25
		check(not lab.reinforce(g,k) and s.energy==25,"no unpaid reinforcement")
		s.energy=100
		if bind:
			check(lab.reinforce(g,k) and s.energy==74,"resource spent for field trial")
			check(not lab.reinforce(g,k) and s.energy==74,"unique intervention")
		g=boot(g)
		s=g.s
		c=s.currents
		f=c.after[k]
		var before=[c.checks59,c.repairs59,s.sea.shell_bank,s.market.patch]
		s.clock=f.audit+.01
		g.currents.lab.tick(g)
		g.currents.lab.tick(g)
		check(c.checks59==before[0]+1 and c.repairs59==before[1]+int(bind),"exactly one review")
		check(f.won==bind and c.strain[k]==(0 if bind else 3),"outcome reflects intervention")
		check(not g.currents.lab.reinforce(g,k),"review has closed")
		msg("REVIEW59",{"site":k,"root":FileAccess.get_sha256(path),"bind":bind,"before":before,"after":[c.checks59,c.repairs59,s.sea.shell_bank,s.market.patch],"energy":s.energy,"follow":c.book.back().follow,"strain":c.strain[k]})
		boot(g)

func expire(path,k):
	# Artificial deadlines only in this disposable arm.
	var g=fork(path)
	var w=g.currents
	var s=g.s
	var c=s.currents
	var e=c.open
	var num=c.n
	var now=s.clock
	var lead=e.lead
	var jobs=s.folk[lead].trips
	var original=e.v
	var stamps=c.lore.duplicate()
	var allows="ask_traveler" in w.context(g,lead).options
	if allows:
		if not request(g,lead,"ask_traveler"): return
		e.due=now+.01
	else:
		check(s.folk[lead].trust.get("player",0)<0 and not g.accept_plan(lead,"ask_traveler","","模拟","field"),"low trust precludes invitation")
	e.end=now+.26
	g.tick(dt,Vector2.ZERO,false)
	if allows:
		check(e.phase=="walk" and not e.signed and "player" in e.miss,"no silent consent")
		var before=s.duplicate(true)
		click(g,"yes",false)
		check(g.s==before,"late acceptance does nothing")
	g.tick(dt,Vector2.ZERO,false)
	g.tick(dt,Vector2.ZERO,false)
	check(c.open.is_empty() and c.book.back().method=="lost" and c.missed.has(k) and c.lore==stamps and s.folk[lead].trips==jobs,"expired without reward "+k)
	g=replay(g)
	s=g.s
	c=s.currents
	w=g.currents
	c.seen={"dew":s.market.season,"echo":s.econ.sent.ore,"wake":s.sea.turns}
	w.spawn(g)
	check(not c.open,"no cause no event")
	# Replay just the old pressure with other signals held neutral. The 310s
	# guard must prevent immediate repetition even with demand present.
	c.seen[k]-=2 if k=="echo" else 1
	w.spawn(g)
	check(not c.open,"no rapid repeat")
	s.clock+=320.
	w.spawn(g)
	if check(c.open and c.open.k==k,"missed case can return "+k):
		check(c.n==num+1 and c.open.v==1-original,"alternate site after missed "+k)
	msg("EXPIRY",{"k":k,"first_site":original,"next_site":c.open.get("v",-1),"receipt":c.book.back(),"lore_after":c.lore,"next_cause":c.open.get("cause","")})

func attempt(path,k,mode):
	var g=fork(path)
	var lead=g.s.currents.open.lead
	var friend=g.currents.candidates(g,g.s.currents.open)[0]
	var leader="seek_peer_"+friend if mode=="peers" else "ask_traveler"
	var allows="ask_traveler" in g.plan_context(lead,"field").options
	if mode!="peers" and not allows:
		if mode=="join":
			mode="independent"
			leader="decline"
		else:
			mode="ward"
			leader="solo_ward"
	var player=mode in ["join","independent"]
	var party=[lead,friend] if mode=="peers" else [lead]
	if player: g=observe(g,k,leader)
	if mode=="independent": party=[]
	if not request(g,lead,leader): return
	var h=g.s.currents.open
	if mode=="peers":
		check(h.phase=="reply","invitation awaits consent")
		g=boot(g)
		var opts=g.plan_context(friend,"field").options
		if not request(g,friend,"share_field" if "share_field" in opts else "assist_field"): return
	elif mode=="independent":
		check(h.phase=="open" and lead in h.miss,"respect refusal")
		click(g,"track")
	elif mode=="ward":
		check(h.tactic=="spell","solo chooses known magic")
	else:
		check(h.phase=="offer","offer visible")
		var before=g.s.duplicate(true)
		click(g,"yes",true,1)
		check(g.s==before,"stale offer ignored")
		click(g,"yes" if player else "no")
		check(g.s.currents.open.signed==player,"player choice respected")
		if mode=="refuse":
			var again=g.plan_context(lead,"field")
			if not check(h.phase=="scout" and "player" in h.miss and h.get("rethink")=="旅人" and not again.options.has("ask_traveler"),"declined once, no second invitation"): return
			if not request(g,lead,"solo_trace"): return
	g=boot(g)
	var s=g.s
	var w=g.currents
	var c=s.currents
	var e=c.open
	var start=s.clock
	var num=c.n
	var goal=w.site(e,true)[1]
	var start_world=world(g,k)
	var before={}
	var distances={"player":0.0}
	var observed=s.wild.notes.duplicate(true)
	var at_read=false
	var chose=false
	var endpoints=""
	var path_steps=[]
	var share=e.share
	var compared=[]
	for id in party:
		var partner=party[1-party.find(id)] if party.size()==2 else "player" if player else ""
		before[id]=capture(g,id,k,partner)
		distances[id]=0.
	var min_distance=1e6
	var last_pos={}
	var elapsed=0
	var max_step=0.
	var scan={}
	for i in 2600:
		if c.open.is_empty() or num!=c.n: break
		var dir=Vector2.ZERO
		if player:
			var target=w.target(g)[1]
			if not g.in_reach(target,1.1): dir=g.map.step_to(s.p.pos,target)
		for id in party: last_pos[id]=g.guild.actor(s,id).pos
		var from=s.p.pos
		g.tick(dt,dir,player and g.enemy(s.p.pos,3)!=null)
		elapsed+=1
		min_distance=minf(min_distance,s.p.pos.distance_to(goal))
		for id in party:
			var step=last_pos[id].distance_to(g.guild.actor(s,id).pos)
			distances[id]+=step
			max_step=maxf(max_step,step)
		distances.player+=from.distance_to(s.p.pos)
		max_step=maxf(max_step,from.distance_to(s.p.pos))
		if g.vault.failed or s.p.hp<=0:
			check(false,"write failure or hero death "+mode+" "+k)
			return
		if not c.open: break
		if i%50==0 or (not at_read and e.read):
			var line=[roundi(s.clock-start),str(s.p.pos.round())]
			for id in party: line.append(str(g.guild.actor(s,id).pos.round()))
			path_steps.append(line)
		var reload_now=false
		if player and not e.scan and g.in_reach(w.site(e,false)[1],2.35) and not g.enemy(s.p.pos,4):
			click(g,"scan")
			check(e.scan and s.navigation=="current" and w.target(g)[1]==goal,"clue switches tracked destination")
			scan={"at":roundi(s.clock-start),"pos":str(s.p.pos),"sign":C.SIGNS[k][e.clue]}
			reload_now=true
		if mode!="independent" and e.read and not at_read:
			at_read=true
			for id in party:
				check(w.at(g,id,w.site(e,false)[1]),"read only at actual start "+id)
				var row=capture(g,id,k,before[id].partner)
				var used=int(not share) if id==lead else (2 if share else 1)
				var cooks=int(before[id].food<used)
				check(row.food==before[id].food+2*cooks-used and row.food>=0,"actual supplies "+id)
				compared.append(row)
			reload_now=true
		if mode!="independent" and e.phase=="review" and not chose:
			chose=true
			check(e.read and at_read,"review after verified clue")
			if not request(g,e.lead,"hold_ward" if mode=="ward" else "take_reading"): return
		if player and e.scan and g.in_reach(goal,2.35) and not g.enemy(s.p.pos,4):
			if not endpoints:
				endpoints=snapshot(fork(snapshot(g)))
				check(s.p.pos.distance_to(goal)<2.4 and w.target(g)[1]==goal,"player reached final point")
			if mode=="independent":
				click(g,"spell")
				break
			if w.join_ready(g,e):
				click(g,"join")
				break
		if reload_now:
			g=boot(g)
			s=g.s
			w=g.currents
			c=s.currents
			e=c.open
	if not check(c.open.is_empty() and c.book and c.book.back().n==num,"resolved "+mode+" "+k+" "+str(c.open)): return
	var entry=c.book.back()
	var after={}
	for id in party:
		var partner=before[id].partner
		var now=capture(g,id,k,partner)
		after[id]=now
		# A route may cross a second relic clue. Account only for independently
		# verified rank changes, never an arbitrary extra research credit.
		var finds=0
		for relic in g.wild.KEYS:
			if observed.get(id,{}).get(relic,0)==2 or s.wild.notes.get(id,{}).get(relic,0)!=2: continue
			var point=g.wild.pos[relic][1]
			var site=g.wild.SITE[relic][1]
			var evidence=s.folk[id].mem.filter(func(m):return m.key=="field56" and m.source=="亲历" and m.time>=int(start) and m.place.distance_to(point)<=5 and g.clear(m.place,point) and "核实了"+site+"的线索" in m.result)
			check(evidence.size()==1,"one physical relic discovery "+id+"/"+relic)
			finds+=1
		check(now.cases==before[id].cases+1 and now.trips==before[id].trips+1 and now.research==before[id].research+1+finds,"one physical adventure per traveller "+id)
		check(g.currents.at(g,id,goal,2.8),"participant on site "+id)
		check(s.folk[id].mem.any(func(r):return r.key=="venture58" and r.result==entry.text and r.peer==partner),"firsthand memory "+id)
		if partner!="": check(now.trust==mini(9,before[id].trust+1+int(share)),"earned trust "+id)
		if now.skill!="": check(now.skill in now.studied,"matching skill learned "+id)
	var method={"join":"pair","peers":"pair","independent":"spell","ward":"spell","refuse":"trace"}[mode]
	check((at_read or mode=="independent") and entry.method==method and entry.actors==party and entry.player==player,"actual participants only "+mode+" "+k)
	check(max_step<1.5 and distances.get(lead,distances.player)>5.,"continuous steps "+mode+" "+k)
	if mode=="ward": check(after[lead].focus<=74.1,"NPC spent magic energy")
	if player:
		check(scan and distances.player>5. and k in c.lore and c.lore[k]==("player" if mode=="independent" else lead),"shared knowledge "+k)
	else:
		check(distances.player==0 and min_distance>6 and not k in c.lore,"no benefit to absent player")
	msg("BRANCH",{"site":k,"mode":mode,"root_sha256":FileAccess.get_sha256(path),"from":start_world,"to":world(g,k),"actors_in":before,
		"actors_at_clue":compared,"actors_out":after,"paths_5s":path_steps,"path_length":distances,"max_step":max_step,"ticks":elapsed,"player_scan":scan,"shared_food":share,"review":chose,"receipt":entry})
	g=replay(g)
	if player and check(not endpoints.is_empty(),"saved endpoint "+k):
		lost_sign(endpoints,k)
		terminal(endpoints,k,"trace")
		terminal(endpoints,k,"spell")
		if g.study.equipped(g,"player",C.EQUIP[k]): terminal(endpoints,k,"gear")

func unprompted(path,k):
	# This arm has no choices, no synthetic pressure and no player input.
	var g=fork(path)
	var w=g.currents
	var s=g.s
	var e=s.currents.open
	var id=e.lead
	var initial=capture(g,id,k,"")
	var route=[]
	var prev=""
	var elapsed=0
	for i in 2600:
		var state=e.phase+"/"+e.way
		if prev!=state:
			route.append({"seconds":snappedf(i*dt,.1),"choice":e.way,"phase":e.phase,"people":e.crew.duplicate(),"read":e.read,"source":e.source})
			prev=state
		g.tick(dt,Vector2.ZERO,false)
		elapsed+=1
		if not s.currents.open: break
	if not check(not s.currents.open and not g.vault.failed,"local rules resolved "+k): return
	var entry=s.currents.book.back()
	check(not entry.player and entry.origin=="本地" and entry.method!="lost" and not k in s.currents.lore,"genuine offline control "+k)
	var final=capture(g,id,k,"")
	check(final.cases==initial.cases+1,"local member earned result "+k)
	msg("LOCAL",{"k":k,"root_sha256":FileAccess.get_sha256(path),"ticks":elapsed,"observed":route,"before":initial,"after":final,"receipt":entry})
	replay(g)

# An intervening fight can spend focus even when the survey doesn't. Observe
# successful casts directly; the guild only writes one memory per season.
class ReplanCombat extends "res://combat.gd":
	var lead=""
	var casts=[]
	func npc_cast(g,who,skill,foe):
		if who!=lead or foe==null: return super(g,who,skill,foe)
		var a=g.guild.actor(g.s,who)
		var start=a.get("focus31",100.)
		var target=foe.id
		var ok=super(g,who,skill,foe)
		if ok:
			casts.append({"at":snappedf(g.s.clock,.1),"skill":skill,"foe":target,"from":start,"to":a.focus31,"cost":cost(g,skill,who)})
		return ok

func replan_step(g,e,id,account):
	var s=g.s
	var f=s.folk[id]
	var a=g.guild.actor(s,id)
	var key=e.k
	var leg=e.steps[id].leg
	var serial=s.market.seq
	var meals={}
	for who in s.folk: meals[who]=s.folk[who].rations
	var water="water" in f.bag
	var allowed=a.get("recover32",0.)
	var walking=a.walk
	var alive=a.hp>0
	var focus=a.get("focus31",100.)
	g.tick(dt,Vector2.ZERO,false)
	# Check both ends of each gift, preparation at the cook and the
	# consumption exactly on the first reading. No unexplained changes.
	var expected=meals[id]
	var receipts=f.mem.filter(func(m):return m.serial>serial and m.source=="亲历" and m.who==id)
	for receipt in receipts:
		if receipt.key not in ["relief","cook","field58"]: continue
		var event={"at":snappedf(s.clock,.1),"leg":leg,"from":expected,"action":receipt.result}
		if receipt.key=="relief":
			var donor=receipt.peer
			if not check(donor in s.folk and donor!=id and receipt.time==int(s.clock),"identified real donor "+key): continue
			var other=s.folk[donor]
			var giver=g.guild.actor(s,donor)
			var gift=other.mem.any(func(m):return m.serial>serial and m.key=="relief" and m.source=="亲历" and m.peer==id and m.who==donor)
			check(gift and giver.pos.distance_to(a.pos)<=3 and g.clear(giver.pos,a.pos),"reciprocal in-person relief "+key)
			check(meals[donor]==other.rations+1,"donor debited exactly once "+key)
			event.donor=[donor,meals[donor],other.rations]
			expected+=1
			account.gifts+=1
		elif receipt.key=="cook":
			check(leg==1 and water and not "water" in f.bag and g.currents.at(g,id,g.guild.LOC.cook),"two meals made at counter with water "+key)
			expected+=2
			account.cooked+=2
		else:
			check(leg==2 and e.read and e.phase=="review" and C.SIGNS[key][e.clue] in receipt.result and g.currents.at(g,id,g.currents.site(e,false)[1]),"one meal at the sign "+key)
			expected-=1
			account.readings+=1
		event.to=expected
		account.food.append(event)
	if expected!=meals[id] or f.rations!=expected: check(f.rations==expected,"no other meal movement "+key)
	# Recovery happens before the survey tick. Reconstruct it independently
	# using the actual threat cache and the pre-step walking flag.
	var gain=0.
	if alive and focus<100 and s.clock>=allowed:
		var rate=2.4 if g.party.threats[id].danger else (5.0 if walking else 7.0)
		gain=minf(100.-focus,dt*rate)
	account.recovered+=gain
	var predicted=focus+gain
	for cast in g.combat.casts:
		check(absf(predicted-cast.from)<.00001 and absf(cast.from-cast.to-cast.cost)<.00001,"exact battle cost "+key+" "+cast.skill)
		predicted-=cast.cost
		account.spent+=cast.cost
		account.casts.append(cast)
	g.combat.casts.clear()
	if absf(predicted-a.get("focus31",100.))>.00001: check(false,"unexplained focus change "+key+" "+str(s.clock))
	if not s.currents.open:
		check(leg==3 and absf(focus+gain-a.get("focus31",100.))<.00001,"no charge on manual resolution "+key)

func replan(path,k):
	# Isolated equipment/condition probe. Set a 48 HP, empty-rations leader.
	# No item grants. Force neither the leg nor the result. Only tell the
	# traveller to aim for a spell, then choose the physical clue at review.
	var g=fork(path)
	var s=g.s
	var e=s.currents.open
	var id=e.lead
	var f=s.folk[id]
	var a=g.guild.actor(s,id)
	a.hp=48
	f.rations=0
	var had_water="water" in f.bag
	if not request(g,id,"solo_ward"): return
	check(e.tactic=="spell" and e.steps[id].leg==int(had_water),"low supplies route before investigation "+k)
	var legs=[]
	var was_reviewed=false
	var last=-1
	var before_focus=a.get("focus31",100.)
	var before_food=f.rations
	var account={"food":[],"cooked":0,"gifts":0,"readings":0,"casts":[],"recovered":0.,"spent":0.}
	g.combat=ReplanCombat.new()
	g.combat.lead=id
	for i in 2600:
		var step=e.steps[id].leg
		if last!=step:
			legs.append({"at":snappedf(i*dt,.1),"step":step,"destination":g.currents.stop(g,e,id)[0],"position":str(a.pos.round()),"food":f.rations,"water":"water" in f.bag})
			last=step
		if e.phase=="review" and not was_reviewed:
			was_reviewed=true
			check(e.read and account.readings==1 and account.cooked==2 and f.rations==1+account.gifts and g.currents.at(g,id,g.currents.site(e,false)[1]),"one meal consumed only on reading "+k)
			g=boot(g)
			g.combat=ReplanCombat.new()
			g.combat.lead=id
			s=g.s
			e=s.currents.open
			f=s.folk[id]
			a=g.guild.actor(s,id)
			var d=g.plan_context(id,"field")
			check(d.options.has_all(["hold_ward","take_reading"]) and d.status["异象调查"]["亲历"]==C.SIGNS[k][e.clue],"actual finding and meaningful alternative")
			if not request(g,id,"take_reading"): return
			check(e.tactic=="trace","audit before revising route "+k)
		replan_step(g,e,id,account)
		if not s.currents.open: break
		if not id in e.crew:
			check(false,"replan traveller left before finishing "+k)
			return
	if not check(not s.currents.open and not g.vault.failed,"replanned case completed"): return
	var row=s.currents.book.back()
	check(was_reviewed and row.method=="trace" and row.actors==[id] and not row.get("trials",[]),"only visible clue selected "+k)
	check(account.readings==1 and account.cooked==2 and f.rations==1+account.gifts,"end-to-end single meal debit "+k)
	check(absf(a.get("focus31",100.)-(before_focus+account.recovered-account.spent))<.00001,"no focus spent outside actual combat "+k)
	msg("REPLAN",{"k":k,"account":account,"root_sha256":FileAccess.get_sha256(path),"injected":{"hp":48,"food":before_food,"orders":["solo_ward","take_reading"]},"legs":legs,
		"had_water":had_water,"food_after":f.rations,"hp_after":a.hp,"focus_before":before_focus,"focus_after":a.get("focus31",100.),"receipt":row})
	replay(g)

func lost_sign(path,k):
	# Controlled clocks and a deliberately poor answer without removing
	# a player's real items. Check that the second stop cannot be farmed.
	var g=fork(path)
	var s=g.s
	var w=g.currents
	var e=s.currents.open
	var old=s.duplicate(true)
	var bad=s.duplicate(true)
	bad.currents.open.clue=7
	check(not g.vault.write(bad),"invalid clue cannot enter save "+k)
	bad=s.duplicate(true)
	if e.lead!="": bad.currents.open.steps[e.lead].leg=-1
	else: bad.currents.open.steps["shi"]={"leg":-1}
	check(not g.vault.write(bad),"invalid route cannot enter save "+k)
	check(s==old and g.vault.restore()==s,"failed writes preserve checkpoint")
	if k=="wake":
		e.ember=s.clock+.1
		s.clock+=.2
		w.tick(g,.2)
		check(not e.scan and w.target(g)[1]==w.site(e,false)[1],"expired ember can be collected again")
		old=s.duplicate(true)
		click(g,"spell",false)
		check(s==old,"spent light cannot finish")
	elif k=="dew":
		s.water=0
		click(g,str(e.clue))
		check(s.currents.open and s.water==0,"dry manual gate takes no reward")
		if not g.study.equipped(g,"player","guard"):
			click(g,"gear",false)
			check(s.currents.open,"unequipped item cannot finish")

func receipts591(path,k):
	for key in ["solo_ward","solo_test","short","early","hurt","other","joined"]:
		var g=fork(path)
		var w=g.currents
		var s=g.s
		var c=s.currents
		var e=c.open
		var id=e.lead
		var a=g.guild.actor(s,id)
		var lab=w.lab
		var n=lab.note(s,id,k)
		var old=n.proof
		var trips=s.folk[id].trips
		for magic in lab.PAIR[k]+[w.SPELL[k]]:
			g.study.learn(g,id,magic)
		a.focus31=80.
		a.hp=g.party.max_hp(id)
		s.folk[id].rations=2
		var signed=key in ["early","hurt","other","joined"]
		if signed:
			s.folk[id].trust.player=1
			request(g,id,"ask_traveler")
			click(g,"yes")
		else:
			request(g,id,"solo_ward" if key=="solo_ward" else "solo_test")
		# Controlled last station, independently vary work, fitness, resource and method.
		a.pos=w.site(e,true)[1]
		for monster in s.monsters:
			if monster.pos.distance_to(a.pos)<8: monster.pos=Vector2(36,119)
		s.p.pos=a.pos
		s.p.hp=80
		e.scan=true
		e.ember=s.clock+50
		e.read=true
		e.steps[id].leg=3
		e.steps[id].work=0.1 if key=="early" else 1.7
		if key=="hurt": a.hp=18
		if key=="short": a.focus31=10.
		s.water=2
		if signed:
			click(g,str(e.clue) if key=="other" else "join",false)
		else:
			w.journey(g,e,.1)
		var completes=key in ["solo_test","solo_ward","joined","other"]
		check(c.open.is_empty()==completes,key+" settlement "+k)
		check(s.folk[id].trips==trips+int(completes and key!="other"),key+" actual work "+k)
		check(n.proof==old+int(key=="solo_test"),key+" exclusive proof "+k)
		if key=="solo_test" and not c.open:
			check(c.book.back().method=="experiment" and a.focus31==54.,key+" separate execution "+k)
			var restored=boot(g)
			var saved=restored.s.currents
			check(saved.lab[id][k].proof==old+1 and saved.book.back().trials[0].who==id,"unique saved trial")
			check(not w.finish(g,e,[id],false,"experiment") and n.proof==old+1,"duplicate denied")
			var broken=restored.s.duplicate(true)
			broken.currents.book.back().trials[0].who="player"
			check(not w.valid(broken),"no other author")
		if key=="short":
			check(e.phase=="review" and e.steps[id].work==0 and n.miss>0,"short: new decision")
			request(g,id,"take_reading")
			w.journey(g,e,.1)
			check(c.open and n.proof==old,"repeat work after shortage")
			w.journey(g,e,1.6)
			check(not c.open and c.book.back().method=="trace" and n.proof==old,"no free proof after recovery")
		msg("SETTLE",{"k":k,"case":key,"id":id,"delta":n.proof-old,"trips":s.folk[id].trips-trips,"focus":a.focus31,"closed":not c.open})

func run():
	var args=OS.get_cmdline_user_args()
	if args.size()<1: quit(2); return
	var paths=select_roots(args[0].replace("\\","/"))
	for k in paths:
		receipts591(paths[k],k)
		unprompted(paths[k],k)
		replan(paths[k],k)
		expire(paths[k],k)
		for m in ["join","peers","refuse"]:
			attempt(paths[k],k,m)
	msg("SUMMARY",{"checks":checks,"failed":issues.size(),"cold_reads":boots,"copies":serial,"provider":"none","decisions":"synthetic options + engine"})
	quit(int(not issues.is_empty()))
