extends "res://tests/relics56_test.gd"
# Controlled fixture based on the real three-stage guardian tests.
const M=preload("res://margins575.gd")
var count=0
func operation(k,op):
	super.operation(k,op)
	var g=app.g
	var s=g.s
	if op!="archive" or s.wild.trails[k].step!=5 or M.active(s,k): return
	var site=M.BOOK[k]
	var at=g.study.SITES[site][0]
	app.action("trails56")
	app.action("margin_map")
	check(s.study.pin==site and s.navigation=="study","map "+k)
	app.show_page("rune_"+site)
	app.action("margin_alone")
	check(not M.active(s,k),"no remote copy")
	var old=s.p.pos
	s.p.pos=at
	app.action("read_"+site)
	check(site in s.study.reads and app.page=="rune_"+site,"open manuscript "+k)
	app.action("margin_pair_mi")
	check(not M.active(s,k),"no absent partner")
	var foe=g.make_enemy("test",at+Vector2.RIGHT,false,400)
	s.monsters.append(foe)
	app.action("margin_alone")
	check(not M.active(s,k),"no transcription in combat")
	for m in s.monsters:
		if m.pos.distance_to(at)<7: m.hp=0
	s.monsters.erase(foe)
	app.action("margin_alone")
	check(M.active(s,k) and s.study.pin=="" and W.new(app.snapshot_path).s.study==s.study,"copy restored "+k)
	var seq=g.vault.seq
	app.show_page("rune_"+site)
	app.action("margin_alone")
	check(g.vault.seq==seq,"idempotent "+k)
	var bad=s.duplicate(true)
	if bad.study.has("margins"):
		bad.study.margins[k]="fake"
		check(not g.vault.write(bad),"reject unknown researcher")
		bad.study.margins[k]="player"
		bad.study.reads.erase(site)
		check(not g.vault.write(bad),"reject unread book")
	s.p.pos=old
	foe.hp=400
	foe.pos=old
	s.shots=[{"pos":old},{"pos":old+Vector2.RIGHT*8}]
	if k=="rill":
		foe.frozen=1
		s.water=1
		g.combat.harm(g,foe,10,true,"fire")
		check(s.water==2,"recover water")
	elif k=="chime":
		s.dodge=2
		g.combat._gust(g,{"pos":old,"kind":"gale","who":"player","dir":Vector2.UP,"passed":[],"power":0})
		check(s.dodge==0 and s.shots.size()==1,"dodge refund only on deflection")
	else:
		foe.wet=1
		g.combat._lightning(g,foe,{"kind":"bolt","who":"player","power":0,"solo":false})
		check(s.shots.size()==1 and foe.wet==0,"conduct clears only nearby shots")
	s.shots=[]
	count+=1

func budget():
	var client=preload("res://direct_client.gd").new()
	var pool=preload("res://request_pool.gd").new()
	var ai={"direct":client}
	client.config=client.defaults()
	var st=client.usage
	st.calls=53
	check(pool.autonomous(ai),"seventh remaining can plan")
	st.calls=54
	check(not pool.autonomous(ai) and not client.blocked(),"last six for letters")
	st.calls=60
	check(client.blocked(),"hard stop")
	st.calls=1
	st.spent=client.config.budget-500
	check(not pool.autonomous(ai) and st.calls==1 and not client.blocked(),"budget holds")
	st.spent=0
	var g=W.new("user://budget575-"+Crypto.new().generate_random_bytes(9).hex_encode())
	check(not pool.valuable(ai,g,"mi",1) and pool.valuable(ai,g,"mi",5.5),"select important intent")
	pool.spent_turn(ai,g,"mi",5.5)
	check(not pool.valuable(ai,g,"xia",6) and st.calls==1,"no early automatic repeat")
	client.manual_first=true
	check(not pool.autonomous(ai),"uncertain payment requires explicit contact")
func run():
	budget()
	trails()
	check(count==3,"all three copies")
	print("EXPERIENCE575 failures=",errors)
	quit(int(errors>0))
