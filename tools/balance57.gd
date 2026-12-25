extends "res://tests/agent53.gd"
# Controlled loadouts. Use the real tick, attack cooldowns, moves and hit rules.
# This does not represent a player record or a measurement of human difficulty.

func bout(k,level):
	var g=fixture()
	var s=g.s
	s.power=level
	s.p.pos=g.wild.pos[k][2]
	s.p.hp=100
	s.study.slots={"armor":"","weapon":"","charm":""}
	if level>=1: g.study.equip(g,"player","guard")
	if level==3: g.study.equip(g,"player","blade")
	var hp=405 if k=="rill" else 465
	var m=g.make_enemy("wild_"+k,g.map.safe(s.p.pos+Vector2(3,-2)),k=="chime",hp)
	m.merge({"wild":k,"mark":m.pos,"next_wave":s.clock+1.5,"pulse":0.0,"surge":false})
	s.wild.trails[k].step=3
	m.cd=1.0
	s.monsters.append(m)
	check(g.save(),"valid encounter "+k)
	var frames=0
	var beats=0
	var parries=0
	var low=s.p.hp
	while m.hp>0 and frames<1800 and s.p.hp>0:
		var layers=m.get("shell57",0)
		var tell=m.pulse
		var direction=s.p.pos.direction_to(m.pos) if m.pos.distance_to(s.p.pos)>1.6 else Vector2.ZERO
		g.tick(1./30,direction,true)
		s=g.s
		m=g.by_id("wild_"+k)
		if s.p.hp<=40 and s.food>0: g.eat()
		low=mini(low,s.p.hp)
		if m.pulse>0 and tell<=0: beats+=1
		if layers==2 and m.shell57==0: parries+=1
		frames+=1
	print(k," power=",level," hp=",hp," seconds=",snapped(frames/30.,.01)," pulses=",beats," early_breaks=",parries," low_hp=",low," remaining=",m.hp)
	check(m.get("phase57",0)==2 and m.hp==0 and low>0,"two shifts and clear "+k+" power="+str(level))

func run():
	var a=preload("res://ai.gd").new()
	root.add_child(a)
	a.mode="cloud"
	a.meter(["X-Mountain-Left: 7/5100"])
	a.meter(["X-Mountain-Left: 8/5700"])
	a.meter(["X-Mountain-Left: -1/0"])
	check(a.quota_calls==7,"ignore out-of-order and malformed quota")
	a.meter(["X-Mountain-Left: 0/4000"])
	check(a.quota_calls==0,"show zero remaining")
	for k in ["rill","chime","foam"]:
		for level in [0,1,3]: bout(k,level)
	print("BALANCE57 failures=",errors)
	quit(int(errors>0))
