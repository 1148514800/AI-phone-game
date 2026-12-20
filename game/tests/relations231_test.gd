extends SceneTree
const World=preload("res://expedition.gd")
const Board=preload("res://guild_ui.gd")
var passed=0
var failed=0

func check(ok,label):
	if ok: passed+=1
	else: failed+=1
	print("PASS " if ok else "FAIL ",label)

func fresh():
	var g=World.new("user://relations231-"+Crypto.new().generate_random_bytes(10).hex_encode())
	for m in g.s.monsters: m.hp=0
	for f in g.s.folk.values(): f.at=200.0
	return g

func actions(g,id):
	return Board.new().copy(g,"folk_"+id)[2].map(func(row):return row[1])

func pair_ready():
	var g=fresh()
	g.s.p.pos=g.guild.LOC.pair
	for id in ["mi","shi"]:
		var f=g.s.folk[id]
		f.actor.pos=g.s.p.pos
		f.jobs=["pair","forage","report","sleep"]
		f.mission="forage"
		f.work=0.4
	return g

func pairs():
	var g=pair_ready()
	var b=g.guild
	var s=g.s
	b.run_job(g,"shi",0.02)
	check(b.partner(g,"shi")=="mi" and b.partner(g,"mi")=="shi" and b.state(g,"shi").contains("弥朔"),"AI agreement is reciprocal and shown on the board")
	check("escort" not in actions(g,"mi") and not b.join(g,"shi") and not b.join(g,"mi"),"No third party by direct join or UI")
	var before=s.duplicate(true)
	s.folk.mi.actor.hp=0
	check(b.partner(g,"shi")=="" and b.partner(g,"mi")=="","Injury invalidates both ends before the next update")
	g.tick(0.02,Vector2.ZERO,false)
	check(s.folk.shi.mate=="" and s.folk.mi.mate=="" and s.folk.mi.lost,"Independent injured traveller returns to recovery")
	before.market.team="shi"
	check(g.vault.write(before),"Legacy double membership fixture")
	g=World.new(g.vault.folder)
	s=g.s
	check(g.guild.partner(g,"shi")=="player" and s.folk.shi.mate=="" and s.folk.mi.mate=="","Legacy double membership preserves the player agreement")
	check(s.folk.shi.jobs==before.folk.shi.jobs and s.folk.mi.jobs==before.folk.mi.jobs and s.folk.shi.trust==before.folk.shi.trust,"No lost objectives or fabricated rewards on repair")
	g=pair_ready()
	s=g.s
	b=g.guild
	check(b.join(g,"shi") and s.folk.shi.jobs==["forage","report","sleep"],"Player joining first skips AI rendezvous")
	b.run_job(g,"mi",7.0)
	for id in ["shi","mi"]:
		s.folk[id].actor.pos=b.PLOT
		b.run_job(g,id,1.5)
	check(s.market.patch==1 and s.folk.shi.mate=="" and s.folk.mi.mate=="" and s.folk.shi.trust.get("mi",0)==0 and s.folk.mi.trust.get("shi",0)==0,"Two separate harvests never pay a pair bonus")
	g.harm(s.folk.shi.actor,200)
	check(b.partner(g,"shi")=="player" and b.state(g,"shi")=="负伤求援" and not g.radio.active(g),"Downed player companion retains the rescue slot without a join card")
	b.disband(g)
	check(b.partner(g,"shi")=="" and b.state(g,"shi")=="负伤包扎" and "escort" not in actions(g,"shi"),"Released injured companion no longer asks for party rescue")

func proposal(id="shi",job="survey"):
	var g=fresh()
	var f=g.s.folk[id]
	f.actor.pos=g.s.p.pos
	f.at=0.0
	check(g.accept_plan(id,"invite_"+job,"一起来吗？","模拟","plan"),"Legitimate invitation "+id)
	g.tick(0.02,Vector2.ZERO,false)
	return g

func letters():
	var g=proposal()
	var call=g.radio
	var end=g.s.folk.shi.invite_until
	call.dismiss_message()
	check(g.council.local_chat(g,"shi","你准备去哪儿？") and g.council.local_chat(g,"wu","你准备去哪儿？"),"Inviter and bystander can both reply")
	check(call.active(g) and call.card.get("invite",false) and call.card.id=="shi" and call.card.until==end and call.waiting.size()==2,"Replies cannot displace or extend a live offer")
	call.clear()
	call.tick(g)
	check(call.active(g) and call.card.until==end and call.threads.is_empty(),"Local invitation survives clearing endpoint-specific history")
	var h=World.new(g.vault.folder)
	check(h.radio.active(h) and h.radio.card.until==end and "accept_meet" in actions(h,"shi"),"Reloaded card and acceptance share the same deadline")
	g.vault.folder+="/missing"
	check(not g.guild.pass_offer(g,"shi",end) and not g.guild.join(g,"shi",end) and call.active(g) and call.card.until==end,"Failed decline and acceptance preserve the original offer")
	h.radio.show(h,"mi","模拟","先去调查。","谨慎行进")
	h.s.folk.mi.agenda+=1
	h.radio.show(h,"wu","本地","我在驿站。","交谈",9,true)
	check(h.guild.pass_offer(h,"shi",end) and not h.radio.active(h),"Pass closes the invitation once")
	h.radio.tick(h)
	check(h.radio.active(h) and h.radio.card.id=="wu" and not h.radio.card.get("invite",false) and h.radio.waiting.is_empty(),"Superseded action skipped and queued letter shown")
	h.s.clock=end
	check(not h.guild.join(h,"shi",end) and not h.guild.pass_offer(h,"shi",end),"Neither expired handler can reuse the old token")

func boundaries():
	var g=proposal("mi","forage")
	var end=g.s.folk.mi.invite_until
	g.s.folk.mi.trust.player=-1
	g.s.food=1
	check(not g.radio.active(g) and not g.guild.join(g,"mi",end) and "accept_meet" not in actions(g,"mi"),"Updated trust and food requirements apply to both card and acceptance")
	check(g.save(),"Persist unavailable offer before tick")
	g=World.new(g.vault.folder)
	check(not g.radio.active(g) and not g.s.folk.mi.jobs.has("meet") and g.s.folk.mi.jobs.front()=="buy","Unavailable offer cannot reappear after reload")
	g.s.food=2
	check(g.guild.can_join(g,"mi") and not g.guild.join(g,"mi",end),"Fresh joining is possible without reviving the old invitation")
	g=proposal("shi","forage")
	end=g.s.folk.shi.invite_until
	var text=Board.new().copy(g,"folk_shi")[1]
	check("西口结伴" not in text[0] and "柜台备粮" in text[0] and "西桥药圃" in text[1],"Offer preview lists the exact route after acceptance")
	check(g.guild.join(g,"shi",end) and g.s.folk.shi.jobs==["buy","forage","report","sleep"],"Accepting forage retains the purchase but skips AI pair formation")
	g=proposal()
	g.s.folk.wu.actor.pos=g.s.p.pos
	end=g.s.folk.shi.invite_until
	check(g.guild.join(g,"wu") and g.guild.disband(g) and not g.s.folk.shi.jobs.has("meet") and not g.guild.join(g,"shi",end),"Joining then leaving another party cannot revive the old offer in the same frame")
	g=proposal()
	g.s.x.pos=g.s.p.pos
	check(g.guild.can_pact(g) and "invite" in actions(g,"xia") and g.meet(true,35),"Xia can sign an available story agreement")
	check(g.guild.partner(g,"xia")=="player" and not g.s.folk.shi.jobs.has("meet") and not g.radio.active(g) and "escort" not in actions(g,"wu"),"Story pact takes the same party slot and invalidates offers")
	g.harm(g.s.x,200)
	check(g.guild.partner(g,"xia")=="player" and "invite" not in actions(g,"xia") and g.guild.state(g,"xia")=="负伤求援","Story rescue retains membership")
	g=fresh()
	g.s.x.pos=g.s.p.pos
	g.s.x.hp=0
	check(not g.guild.can_pact(g) and "invite" not in actions(g,"xia") and not g.meet(true,35),"Unaffiliated downed Xia cannot be invited")

func detour():
	var g=fresh()
	var f=g.s.folk.wu
	f.actor.pos=g.s.p.pos
	f.mission="seed"
	f.jobs=["survey","seed","report","sleep"]
	check(g.accept_plan("wu","meet_up","去浅槽吧。","模拟","field"),"Invitation to an intermediate destination")
	g.tick(0.02,Vector2.ZERO,false)
	check(g.radio.card.verb=="邀你去北门浅槽" and "北门浅槽" in Board.new().copy(g,"folk_wu")[1][1],"Invitation and board name the actual first stop")
	var end=f.invite_until
	f.jobs=["meet","sleep"]
	check(not g.radio.active(g) and "accept_meet" not in actions(g,"wu") and not g.guild.join(g,"wu",end),"An obsolete offer cannot start a rest-only escort")

func _init():
	pairs()
	letters()
	boundaries()
	detour()
	print("RELATIONS231 pass=",passed," fail=",failed)
	quit(1 if failed else 0)
