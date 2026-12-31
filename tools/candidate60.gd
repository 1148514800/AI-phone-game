extends "res://tests/ai573.gd"
const Facts=preload("res://facts58.gd")
const Book=preload("res://sea_book.gd")
class Socket:
	var state=HTTPClient.STATUS_RESOLVING
	var closed=false
	func poll(): return OK
	func get_status(): return state
	func close(): closed=true
class Sim extends Stub:
	func start_probe(_ai,now):
		probe_attempt+=1
		connecting=false
		retry_probe_at=0
		stage_end=mini(probe_end,now+DNS_MS)
		probe=Socket.new()

func run():
	DirAccess.make_dir_recursive_absolute(folder)
	var p=Sim.new()
	p.ledger_path=folder+"/meter"
	var ai=advisor(p)
	var cfg=config()
	check(p.recover(ai,cfg),"anonymous recovery")
	var t=p.probe_end-p.PROBE_MS
	p.poll_recovery(ai,t+10800)
	check(p.recovering and p.probe_attempt==1 and not p.usage.calls,"cold DNS still valid at 10.8 s")
	p.probe.state=HTTPClient.STATUS_CONNECTING
	p.poll_recovery(ai,t+10900)
	check(p.stage_end==t+20900,"TLS receives a separate connection window")
	p.probe.state=HTTPClient.STATUS_CONNECTED
	p.poll_recovery(ai,t+19500)
	check(p.manual_first and not p.recovering and not p.posts,"no paid request after recovery")
	check(p.recover(ai,cfg),"second session")
	t=p.probe_end-p.PROBE_MS
	var old=p.probe
	p.poll_recovery(ai,t+16001)
	check(old.closed and p.probe==null,"expired resolver released")
	p.poll_recovery(ai,t+17202)
	check(p.probe_attempt==2 and p.probe!=null,"one bounded retry")
	p.probe.state=HTTPClient.STATUS_CANT_RESOLVE
	p.poll_recovery(ai,t+17300)
	check(not p.recovering and p.usage.locked and p.posts==0 and p.recovery_left()>0,"second failure locks and cools")
	p.retry_at=0
	check(p.recover(ai,cfg),"after cooldown")
	p.probe.state=HTTPClient.STATUS_TLS_HANDSHAKE_ERROR
	p.poll_recovery(ai,Time.get_ticks_msec())
	check(not p.recovering and p.probe_attempt==1 and p.usage.calls==0,"certificate error cannot retry")
	ai.free()
	var g=World.new(folder+"/world")
	var s=g.s
	var v=g.voyages
	s.folk.tao.rations=26
	check(Facts.false_stock(g,"tao","我喜欢暖道","同意，冷泉生火不划算；这趟行粮两箱，先赶铁铺。"),"5.12 volunteered quantity")
	check(Facts.false_stock(g,"tao","暖道","行粮26箱"),"matching number but wrong unit")
	check(not Facts.false_stock(g,"tao","行粮","行粮二十六份"),"real count")
	check(not Facts.false_stock(g,"tao","暖道","我想去买两份干粮"),"plan is not stock")
	check(Facts.false_stock(g,"tao","行粮","火塘存粮两口，干粮二十六。"),"live wrong camp unit")
	check(Facts.false_stock(g,"tao","想去哪","我那两口粮也搭进去"),"口 is not an inventory unit")
	check(Facts.false_stock(g,"tao","暖道","我有行粮27"),"volunteered bare count")
	check(not Facts.false_stock(g,"tao","行粮","火塘存粮两份，我随身带了二十六份行粮。"),"distinct stocks")
	check(not Facts.false_stock(g,"tao","行粮","我的口粮还有二十六份。"),"ration synonym")
	var m=g.make_enemy(v.FOE,g.map.safe(v.points.den[-1]),true)
	s.monsters.append(m)
	g.combat.harm(g,m,1,false,"ally","xia")
	g.combat.harm(g,m,999,false,"ally","wu")
	check(m.hp==0 and v.role(s,"wu")=="亲自击退守夹兽" and v.role(s,"xia")=="协助击退守夹兽","actual hit and finishing blow")
	var f=s.folk.shi
	f.trips=3
	f.rations=5
	s.clock=800
	s.market.season=5
	f.at=799
	check(v.depart(g,"shi","voy_den","本地","去查兽夹"),"third party starts investigation")
	for job in ["voy_den","end_den"]:
		f.actor.pos=v.route(job)
		f.work=2
		v.arrive(g,"shi",job)
	check(v.done(s,"den","shi")=="snare" and not s.voyages.jaw60.has("shi") and "未有参战" in v.role(s,"shi"),"late arrival gets investigation only")
	check(Facts.false_history(g,"shi","守夹兽是谁打的？","我亲手击退守夹兽。"),"false kill blocked")
	check(not Facts.false_history(g,"wu","守夹兽是谁打的？","我亲手击退守夹兽。"),"actual finisher")
	check(g.save() and World.new(g.vault.folder).s.voyages==s.voyages,"credit survives cold boot")
	var copy=s.voyages.duplicate(true)
	s.voyages.jaw60.shi="last"
	check(not v.valid(s),"cannot have two finishers")
	s.voyages=copy
	s.voyages.erase("jaw60")
	check(v.valid(s) and "亲自" not in v.role(s,"shi"),"legacy report grants no inferred kill")
	check(not v.valid_speech(g,"shi","invite_voy_den","我独自出发") and not v.valid_speech(g,"shi","decline","不去，但我保证送到"),"invitation and decline consistency")
	check("三艘船" in str(Book.copy(g,"sea_port")),"before letter")
	v.lesson(g,"player","post","beacon")
	check("回灯" in str(Book.copy(g,"sea_ship")) and "回灯" in str(Book.copy(g,"sea_port")),"both shores acknowledge lamp")
	print("RC60 checks=",checks," errors=",errors)
	quit(int(errors>0))
