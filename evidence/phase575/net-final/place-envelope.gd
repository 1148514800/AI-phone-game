extends "res://tests/ai573.gd"
# Headless only. Inherited Stub.post intercepts every turn before HTTP starts.
# Each scenario positions one NPC at the markers for a controlled observation.
# This checks the intent envelope and accounting, not model behavior or pathing.
func witness(g,trail,index):
	g.s.clock+=1.0
	g.s.folk.shi.actor.pos=g.wild.pos[trail][index]
	g.wild.tick(g)

func scenario(label,words,outcome):
	var g=World.new(folder+"/"+label+"-world")
	witness(g,"rill",0)
	if label!="late": witness(g,"rill",1)
	if label=="separate":
		witness(g,"foam",0)
		witness(g,"foam",1)
	var p=client(label)
	var ai=advisor(p)
	var start=g.s.folk.shi.dialog.size()
	var sent=ai.pool.ask(ai,g,"shi","在溪谷你亲眼见过哪些线索？")
	check(sent=="sent" and p.posts==1,label+" synthetic message opened once")
	if ai.pending.is_empty():
		ai.free()
		check(false,label+" no pending envelope")
		return
	var scene=ai.pending.context.status["同行现场"]
	var focus=scene.get("本次只问此地",{})
	var seen=["鱼骨刻痕"] if label=="late" else ["鱼骨刻痕","逆泉眼"]
	check(focus.get("地名")=="溪谷" and focus.get("亲眼所见")==seen and "本次只问此地" in p.sent,label+" localized evidence in direct payload")
	if label=="late": witness(g,"rill",1)
	answer(ai,{"action":"talk","say":words})
	ai.pool.poll(ai,g)
	var actual=ai.outcomes.back().reason if ai.outcomes else "missing"
	print(label," observed=",actual)
	check(actual==outcome,label+" validated reason")
	var expected=outcome=="ok"
	check(g.s.folk.shi.dialog.size()==start+int(expected) and ai.last_say==(words if expected else ""),label+" no rejected speech displayed or saved")
	check(p.posts==1 and p.usage.calls==1 and p.usage.inflight==0 and p.usage.uncertain==0,label+" one receipt even for rejected speech")
	ai.free()

func run():
	DirAccess.make_dir_recursive_absolute(folder)
	scenario("foreign","亲眼见过哑铃树。","fact_conflict")
	scenario("local","亲眼见过鱼骨刻痕和逆泉眼。","ok")
	scenario("separate","见过逆泉眼。白帆渡那边还见过沉船肋骨。","ok")
	scenario("late","亲眼见过鱼骨刻痕。","facts_changed")
	print("PLACE_ENVELOPE575 checks=",checks," failures=",errors)
	quit(int(errors>0))
