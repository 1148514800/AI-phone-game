extends SceneTree
# Launched by ai574_tls.py, with an isolated trust store and a loopback origin.
const Advisor=preload("res://ai.gd")
const Client=preload("res://direct_client.gd")
const Link=preload("res://link_session.gd")

class World extends RefCounted:
	var s={"world":"test","joined":true,"x":{"hp":5},"plan":1,"events":[]}
	var orders=[]
	func allowed(): return ["hold"]
	func order(action):
		orders.append(action)
		return true

var ai=Advisor.new()
var g=World.new()
var p=Client.new()
var link=Link.new()
var cfg=Client.defaults()
var checks=0
var errors=0

func _initialize(): call_deferred("run")

func check(ok,label):
	checks+=1
	if not ok: errors+=1
	print("TLS574 ","PASS " if ok else "FAIL ",label)

func wait_for(condition,ms=12000):
	var end=Time.get_ticks_msec()+ms
	while not condition.call() and Time.get_ticks_msec()<end:
		await process_frame
		link.tick(ai,Time.get_ticks_msec())
	return condition.call()

func send(lane,actor,line,trigger="chat"):
	return lane.dispatch(g,actor,"1",0,{"trigger":trigger,"message":line,"allowed":["hold"],"protocol":2})

func restore():
	ai.configure("","")
	var calls=p.usage.calls
	var spent=p.usage.spent
	var started=p.recover(ai,cfg)
	check(started and p.recovering and p.blocked() and not p.recover(ai,cfg),"manual TLS gate excludes concurrent recovery")
	await wait_for(func():return not p.recovering)
	var ready=p.manual_first and ai.mode=="cloud" and p.probe==null
	check(ready and calls==p.usage.calls and spent==p.usage.spent and p.usage.locked,"verified TLS alone never bills or unlocks automatic planning")
	if not ready:
		print("TLS574 Recovery failure ",p.info)
		return false
	ai.pool.prepare(ai)
	check(not ai.ready_for_plan() and ai.pool.planning(ai)==null and not send(ai,"xia","automatic","event") and not send(ai.peer,"shi","automatic","event"),"automatic traffic suppressed on both lanes until a manual success")
	return true

func run():
	var args=OS.get_cmdline_user_args()
	if args.size()!=1 or not args[0].is_valid_int() or not FileAccess.file_exists("res://test-ca.pem"):
		quit(2)
		return
	root.add_child(ai)
	ai.start_pool()
	cfg.base="https://127.0.0.1:"+str(int(args[0]))
	cfg.key="synthetic-local-574"
	cfg.model="synthetic-chat"
	p.ledger_path=ProjectSettings.globalize_path("res://isolated-meter")
	var opened=p.open(ai,cfg)
	await wait_for(func():return not p.testing)
	check(opened and ai.mode=="cloud" and p.usage.calls==1 and p.usage.uncertain==0,"test-only endpoint verified and one usage receipt settled")
	if ai.mode!="cloud":
		print("TLS574 Could not open localhost: ",p.info)
		quit(1)
		return
	var start=Time.get_ticks_msec()
	var sent=send(ai,"xia","delayed")
	var old=ai.pending.request_id
	var reason=null
	var gap=0
	var tick=start
	while Time.get_ticks_msec()<start+24000 and not ai.pending.is_empty():
		await process_frame
		reason=ai.poll(g)
		gap=maxi(gap,Time.get_ticks_msec()-tick)
		tick=Time.get_ticks_msec()
	var elapsed=Time.get_ticks_msec()-start
	check(sent and reason=="timeout" and elapsed>=7000 and elapsed<8500 and gap<500,"real delayed response timeout at %d ms, maximum tick gap %d ms"%[elapsed,gap])
	check(p.usage.calls==2 and p.usage.locked and p.usage.uncertain==1 and not p.holds and g.orders.is_empty(),"one delayed charge retained, no late intent")
	check(p.recovery_left()>0 and not p.recover(ai,cfg) and not p.open(ai,cfg),"immediate replay, test and restore prevented")
	await wait_for(func():return p.recovery_left()==0)
	if not await restore():
		quit(1)
		return
	sent=send(ai,"xia","drop")
	check(sent and ai.pending.request_id!=old and not send(ai.peer,"shi","extra"),"new manual message uses a fresh ID and a single lane")
	await wait_for(func():return ai.candidate!=null)
	reason=ai.poll(g)
	check(reason=="upstream_network" and ai.outcomes.back().layer=="transport" and ai.outcomes.back().http==0,"second interruption isolated to the connection, not an HTTP rejection")
	check(p.usage.calls==3 and p.usage.uncertain==2 and p.usage.locked and p.recovery_left()>5000,"second interruption preserves both charges and lengthens cooldown")
	var disk=Client.new()
	disk.ledger_path=p.ledger_path
	check(disk.load_meter() and disk.usage==p.usage,"reload after the second interruption preserves totals")
	await wait_for(func():return p.recovery_left()==0)
	ai.configure("","")
	sent=p.recover(ai,cfg)
	ai.invalidate("background")
	link.on_resume(ai)
	await create_timer(.2).timeout
	link.tick(ai,Time.get_ticks_msec())
	check(sent and p.probe==null and not p.recovering and ai.mode=="" and p.usage.calls==3,"background closes an in-progress handshake without replay on return")
	sent=p.recover(ai,cfg)
	ai.configure("","")
	check(sent and p.probe==null and not p.recovering and ai.direct==null and p.usage.calls==3,"disconnect cancels a handshake before clearing the configuration")
	if not await restore():
		quit(1)
		return
	sent=send(ai,"xia","fresh")
	await wait_for(func():return ai.candidate!=null)
	ai.pool.poll(ai,g)
	ai.pool.poll(ai,g)
	check(sent and g.orders==["hold"] and ai.outcomes.back().reason=="ok" and p.usage.calls==4 and p.usage.uncertain==2,"one new accepted reply settles exactly once, both earlier debits still reserved")
	check(not p.manual_first and not p.usage.locked and not p.failures and ai.ready_for_plan(),"only the accepted manual reply unlocks automatic planning")
	disk=Client.new()
	disk.ledger_path=p.ledger_path
	check(disk.load_meter() and disk.usage==p.usage and p.usage.inflight==0,"final ledger survives reload")
	ai.invalidate()
	ai.queue_free()
	await process_frame
	print("TLS574 checks=",checks," failures=",errors)
	quit(int(errors>0))
