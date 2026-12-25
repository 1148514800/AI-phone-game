extends "res://tests/play56.gd"
# Telemetry only. Pilot input and save isolation are inherited from play55/56.
var previous_wave={}
var salt=-1
var last_cloud=-1
var visits=0

func monitor():
	super.monitor()
	var g=app.g
	var s=g.s
	if frames==0:
		var location=FileAccess.open(out+"/location",FileAccess.WRITE)
		location.store_string(ProjectSettings.globalize_path(g.vault.folder))
		location.close()
		print("baseline57 ",JSON.stringify([s.world,s.skills,s.folk.xiu.mem.size(),s.folk.xiu.trust,s.folk.xiu.study,s.reach.credit]))
	if real and app.ai.pool.plan_times:
		var stamp=app.ai.pool.plan_times.back()
		if stamp!=last_cloud:
			last_cloud=stamp
			app.ai.pool.quiet_until=maxi(app.ai.pool.quiet_until,stamp+54000)
	if salt!=s.sea.salt:
		salt=s.sea.salt
		print("salt57 ",frames," ",salt," credit=",s.reach.credit)
	if frames%900==0:
		print("sample57 ",frames," wall_ms=",Time.get_ticks_msec()," memory=",OS.get_static_memory_usage()," nodes=",get_node_count()," saves=",g.vault.seq," team=",g.party.id(g)," queue=",app.ai.pool.queue.size()," requests=",app.ai.flights().size())
	for m in s.monsters:
		if not m.has("wild"): continue
		var wave=[m.get("phase57",0),m.get("shell57",0),m.pulse>0,m.get("ally57",false),m.hp<=0]
		if previous_wave.get(m.id,[])==wave: continue
		previous_wave[m.id]=wave
		print("wave57 ",frames," ",m.id," ",JSON.stringify(wave)," hp=",m.hp," player=",s.p.hp," game=",snapped(s.clock,.01))

func advance():
	if not route and goal!="":
		visits+=1
		if visits%2==0:
			route=Array("desk:rest talk well spring camp garden_shop garden_gate garden_roof frost plume camp wind spring desk:bounty hunt desk:bounty well far_post far_caravan far_hall:take_pump far_mill far_hive far_tutor talk far_inn:far_rest sea_trade sea_pool:sea_salt sea_cache:sea_read sea_first sea_well:sea_eat sea_trade:sea_sell far_inn:far_rest well".split(" ",false))
	super.advance()
