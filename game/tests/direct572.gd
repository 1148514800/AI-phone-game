extends SceneTree
# Synthetic accounting and lifecycle tests. No paid model or network.
const Client=preload("res://direct_client.gd")
const Advisor=preload("res://ai.gd")
var errors=0
var count=0
var folder="user://direct572-"+Crypto.new().generate_random_bytes(6).hex_encode()

func _initialize(): call_deferred("run")

func check(ok,label):
	if not ok: errors+=1
	count+=1
	print("PASS " if ok else "FAIL ",label)

func client():
	var p=Client.new()
	p.ledger_path=folder+"/meter"
	return p

func run():
	DirAccess.make_dir_recursive_absolute(folder)
	var p=client()
	var c=Client.defaults()
	c.key="fake-private-test"
	c.calls=3
	var sample={"prompt_tokens":19,"completion_tokens":6,"total_tokens":25,"prompt_cache_hit_tokens":9}
	check(p.valid(c) and p.endpoint(c.base)=="https://api.deepseek.com/chat/completions","official endpoint")
	check(p.endpoint("https://example.org/v1/chat/completions")=="https://example.org/v1/chat/completions","full endpoint")
	for bad in ["http://example.org","https://a@b","https://example.org/v1?key=foo","https://abc:0","https://abc:65536","https://example.org/#url","https://example.org/../v1","https://example.org\n","https://localhost/"+c.key]:
		var t=c.duplicate()
		t.base=bad
		check(not p.valid(t),"invalid URL refused")
	for bad in [{"budget":0},{"input_rate":-1},{"output_rate":1.5},{"calls":0},{"key":"unsafe\r\nHeader"},{"model":"token "+c.key}]:
		var t=c.duplicate()
		t.merge(bad,true)
		check(not p.valid(t),"invalid credential or ceiling refused")
	check(p.set_route("direct"),"save initial route")
	var cap=c.duplicate()
	cap.budget=100
	check(p.reserve("low",cap,"{}",240)=="quota" and p.usage.calls==0,"reject before dispatch if estimate exceeds cap")
	check(p.reserve("a",c,"{}",240)=="" and p.reserve("b",c,"{}",240)=="","two concurrent reservations")
	var amount=p.usage.spent
	check(p.reserve("c",c,"{}",240)=="busy" and p.usage.calls==2,"no third concurrent flight")
	var restart=client()
	check(restart.load_meter() and restart.usage.inflight==2 and restart.usage.uncertain==2 and restart.usage.spent==amount,"force stop preserves full debit")
	var receipt=p.settle("b",c,sample)
	check(receipt.cached==9 and receipt.charge_nusd==31000 and p.usage.inflight==1,"out of order usage and cache hit")
	check(p.settle("b",c,sample).is_empty() and p.usage.prompt==19,"no double refund")
	check(p.settle("a",c,{"prompt_tokens":1,"completion_tokens":1,"prompt_cache_hit_tokens":2}).is_empty() and p.usage.uncertain==1,"invalid usage retains debit")
	p.freeze("interrupted")
	restart=client()
	check(restart.load_meter() and restart.usage.locked and restart.usage.uncertain==1 and restart.usage.spent==amount/2+31,"unresolved survives restart")
	var a=Advisor.new()
	root.add_child(a)
	a.start_pool()
	p.activate(a,c)
	a.pool.prepare(a)
	check(a.peer.direct==p and a.token=="" and a.url=="" and a.supports_goals and a.roster.size()==9,"two lanes one ledger, no gateway credentials")
	check(p.reserve("c",c,"{}",240)=="" and a.blocked() and a.peer.blocked(),"last call blocks both lanes")
	p.cancel("c")
	check(p.holds.is_empty() and p.usage.uncertain==2 and p.usage.locked,"cancel conservatively")
	check(p.set_route("offline") and client().reserve("d",c,"{}",240)=="quota","offline or restart never replenishes")
	var f=FileAccess.open(p.ledger_path,FileAccess.WRITE)
	f.close()
	check(not client().load_meter(),"empty existing ledger fails closed")
	a.configure("","")
	check(a.direct==null and a.peer.direct==null and a.token=="" and a.source=="local","switch clears direct state")
	a.free()
	var app=load("res://main.gd").new()
	app.snapshot_path=""
	app.personal.ledger_path=folder+"/form"
	root.add_child(app)
	app.show_page("direct")
	var form=app.direct_panel
	check(form.edits.size()==7 and form.edits[1].secret and not form.edits[1].context_menu_enabled,"masked key field")
	app.personal.saved=c.duplicate()
	app.show_page("direct")
	check(form.edits[1].text=="" and form.fields(app.personal)==c,"encrypted settings never prefill key")
	form.edits[0].text="https://example.org/v1"
	check(form.fields(app.personal).key=="","edited endpoint requires new key")
	app.ai.rate_until=Time.get_ticks_msec()+20000
	app.action("restore_direct")
	app.action("test_direct")
	check(app.page=="direct" and app.personal.usage.calls==0,"rate pause leaves form intact")
	app.show_page("network")
	app.fields[1].text="https://example.org "+c.key
	app.action("connect")
	check(app.fields[1].text.is_empty() and app.ai.mode=="" and not app.link.attempt,"reject provider token on gateway")
	app.show_page("direct")
	form.edits[1].text=c.key
	app._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	check(form.edits.is_empty() and app.page=="pause" and app.paused,"background clears input")
	app._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	check(not app.paused and app.ai.flights().is_empty(),"resume does not resend")
	app.music.stop()
	app.breeze.stop()
	app.free()
	await create_timer(.4).timeout
	print("DIRECT572 checks=",count," failures=",errors)
	quit(int(errors>0))
