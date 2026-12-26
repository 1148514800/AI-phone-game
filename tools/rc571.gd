extends "res://tests/agent53.gd"

func run():
	var g=fixture()
	var a=preload("res://ai.gd").new()
	root.add_child(a)
	a.start_pool()
	a.mode="cloud"
	a.pool.prepare(a)
	a.meter(["X-Mountain-Left: 7/1000","X-Mountain-Revision: 3"])
	a.peer.meter(["X-Mountain-Left: 7/2000","X-Mountain-Revision: 4"])
	a.meter(["X-Mountain-Left: 7/1000","X-Mountain-Revision: 3"])
	check("0.0020" in a.handshake_quota and a.handshake_quota==a.peer.handshake_quota,"settlement with unchanged calls and reordered reply")
	a.meter(["X-Mountain-Left: 0/0","X-Mountain-Revision: 5"])
	check(a.blocked() and a.peer.blocked(),"no dispatch at zero calls")
	var link=preload("res://link_session.gd").new()
	link.active=true
	a.quota_calls=3
	a.source="fallback"
	a.failure="网关异常"
	link.tick(a,100)
	check(link.retry_at==5100,"retry free status check after unavailable service")
	g.s.wild.notes.xiu={"foam":2}
	var facts=g.wild.conversation(g,"xiu")
	if a.has_method("scene_facts"): facts=a.scene_facts(g,"xiu")
	check("亲见蓝沙脚印" in facts["个人线索"] and "亲见沉船肋骨" in facts["个人线索"],"second site retains first-hand evidence")
	if a.has_method("scene_changed"):
		check(not a.scene_changed(g,"xiu",facts),"stable scene")
		g.s.wild.notes.xiu.chime=1
		check(a.scene_changed(g,"xiu",facts),"late speech cannot contradict new discovery")
	quit(int(errors>0))
