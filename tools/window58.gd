extends "res://tests/ai573.gd"
# Synthetic choices only, no real network or receipts.
func run():
	DirAccess.make_dir_recursive_absolute(folder)
	for mode in ["peer","stale","cost","timeout","wrong","refuse"]:
		var g=World.new(folder+"/t"+mode)
		var s=g.s
		s.begun=true
		s.clock=205
		for id in g.guild.IDS:
			s.folk[id].trips=1
		s.market.season+=1
		s.market.patch=1
		g.currents.spawn(g)
		var e=s.currents.open
		g.currents.consider(g,e)
		check(e.phase=="scout" and e.lead!="",mode+" scouting")
		if not e.lead: continue
		check(g.save(),mode+" save scout")
		var id=e.lead
		var p=client(mode)
		var ai=advisor(p)
		var pool=ai.pool
		pool.next_major=Time.get_ticks_msec()+205000
		check(pool.urgent(g) and g.council.priority(g,id)==8 and g.council.dispatch(g,ai) and p.posts==1,mode+" opportunity during routine cooldown")
		var q=ai.pending
		if not q:
			ai.free()
			continue
		var peers=q.context.allowed.filter(func(v):return v.begins_with("seek_peer_"))
		check(peers.size()>0 and "solo_trace" in q.context.allowed and "ask_traveler" in q.context.allowed and "异象调查" in p.sent,mode+" direct prompt roles")
		check(not pool.urgent(g),mode+" no retry for same proposal")
		var key=peers[0] if mode=="peer" else "decline" if mode=="refuse" else "solo_trace"
		var words="我会自己过去。" if mode=="wrong" else "这回不接了。" if mode=="refuse" else "去药圃查一查。"
		if mode=="stale": e.stage+=1
		if mode=="cost": s.folk[id].rations+=1
		if mode=="timeout": s.clock=e.end+1; g.currents.tick(g,.1)
		if mode=="wrong": key=peers[0]; words="我会独行。"
		answer(ai,{"action":key,"say":words})
		pool.poll(ai,g)
		var accepted=ai.outcomes.back().reason=="ok"
		check(accepted==(mode in ["peer","refuse"]),mode+" outcome "+str(ai.outcomes.back().reason))
		if mode=="peer" and accepted:
			var peer=peers[0].trim_prefix("seek_peer_")
			check(e.phase=="reply" and peer in e.crew and pool.urgent(g),"only designated partner can reply")
			pool.quiet_until=0
			s.clock+=1.6
			check(g.council.dispatch(g,ai) and p.posts==2,"reply bypasses soft gap")
			var lane=ai if ai.pending else ai.peer
			if lane.pending:
				answer(lane,{"action":"assist_field","say":"各自备粮，我帮你辨方向。"})
				pool.poll(ai,g)
				check(e.phase=="walk" and not e.share and e.tactic=="pair" and e.source!="" and g.vault.restore().currents==s.currents,"agreement survives reload")
		if mode=="refuse": check(not e.crew and id in e.miss,"refusal stands")
		check(p.usage.calls==p.posts and not p.usage.inflight and not p.usage.uncertain,"meter tallies")
		ai.free()
	print("WINDOW58 checks=",checks," errors=",errors)
	quit(int(errors>0))
