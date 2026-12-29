extends "res://tests/ai573.gd"
# Headless only. ai573.Stub intercepts direct POSTs before HTTP; every world
# starts with a private copy of the recorded generation. No generated dialogue.
const F=preload("res://facts58.gd")
const HASH="de1df50b8aff573cbd8a00878f161608076fa275c7889231335c9be9b95169de"
const FILE="000000003289.sav"
const ASK="你和乌澈一起做过什么？"
const DENY="我没和乌澈一起做过事，记录里没有共同经历。"
const SAY="我教过乌澈地脉，还和乌澈一起完成了雾中归灯。"
const NORTH="雾中归灯 · 乌澈、石遥在北灯龛合勘，归灯照亮潮路"

func run():
	var args=OS.get_cmdline_user_args()
	if args.size()!=2 or args[1] not in ["before","after"]:
		quit(2)
		return
	var src=args[0].replace("\\","/")
	if FileAccess.get_sha256(src)!=HASH or DirAccess.make_dir_recursive_absolute(folder)!=OK:
		quit(3)
		return
	var g=clone_world(src,"witnesses")
	if not g:
		quit(4)
		return
	var state=var_to_bytes(g.s)
	check(g.vault.seq==3289,"generation 3289 loaded")
	for id in ["shi","wu"]:
		var peer="wu" if id=="shi" else "shi"
		var receipts=g.s.folk[id].mem.filter(func(e): return e.peer==peer and e.source=="亲历")
		check(receipts.any(func(e): return e.key=="venture58" and e.time==5878 and e.result==NORTH),id+" actual field witness")
		check(receipts.any(func(e): return e.key=="lesson" and e.time==751 and "地脉" in e.result),id+" actual lesson receipt")
	check(g.s.saga.links.wu_shi.mentor==["quake"] and not g.s.saga.links.get("shi_wu",{}).get("mentor",[]),"乌澈为学生，石遥为导师")
	context_cases(g)
	answer_cases(g)
	check(state==var_to_bytes(g.s),"inspection leaves world byte-identical")
	wire(src,"denial",DENY,false)
	wire(src,"truth",SAY,true)
	wire(src,"changed",SAY,false,true)
	non_witnesses(clone_world(src,"origin"))
	check(FileAccess.get_sha256(src)==HASH and FileAccess.get_sha256(folder.path_join("witnesses/"+FILE))==HASH,"original and read-only copy unchanged")
	print("SUMMARY ",JSON.stringify({"phase":args[1],"checks":checks,"failures":errors,"provider_calls":0,"source_sha256":HASH}))
	quit(int(errors>0))

func context_cases(g):
	for q in [ASK,"你跟乌澈搭档做过什么？","你们和乌澈合勘过吗？","你和乌澈一同做过什么？","你跟乌澈学过什么？","你教给乌澈什么？","你从乌澈学会了什么？"]:
		var lens=F.topics(g,"shi",q,[])
		var pair=lens.get("与乌澈",{})
		check("与旅人" not in lens and NORTH in str(pair.get("共同亲历",[])) and pair.get("教给乌澈",[])==["地脉"] and not pair.has("向乌澈学会"),"石遥 → 乌澈 · "+q)
	var back=F.topics(g,"wu","你和石遥一起做过什么？",[]).get("与石遥",{})
	check(NORTH in str(back.get("共同亲历",[])) and back.get("向石遥学会",[])==["地脉"] and not back.has("教给石遥"),"互相亲历，不倒置教学")
	var parallel=F.topics(g,"shi","你和弥朔、乌澈一起做过什么？",[])
	var mi=parallel.get("与弥朔",{})
	check(mi.get("向弥朔学会",[])==["连雷"] and mi.get("教给弥朔",[])==["地脉","风刃"],"同一人双向教学不混淆")
	check(NORTH not in str(mi) and NORTH in str(parallel.get("与乌澈",{})) and not parallel.has("与旅人"),"双人分别查账，无交叉归属")
	var many=F.topics(g,"shi","你和弥朔、陶茵、乌澈一起做过什么？",[])
	check("指代" in many and NORTH not in str(many),"多个同伴先澄清")
	var player=F.topics(g,"shi","你与我一起做过什么？",[])
	check("与旅人" in player and NORTH not in str(player) and "与乌澈" not in player,"旅人不继承两人收据")
	check(F.topics(g,"shi","帮我去和乌澈一起调查",[]).is_empty(),"邀请和指令不抢话题")

func verdict(g,q,line,reject):
	var conflict=F.false_history(g,"shi",q,line)
	check(conflict==reject,("拒绝" if reject else "放行")+" · "+q+" / "+line)

func answer_cases(g):
	for line in [DENY,"我们没有共同经历。","我和乌澈没有任何交集。","我和乌澈没有一起去过北灯龛。","我和陶茵一起完成了雾中归灯。","我和旅人一起完成了雾中归灯。","我从乌澈学会了地脉。","我没教过乌澈地脉。","乌澈教会我地脉。","我教过乌澈火球。","我和乌澈没有一起完成过雾中归灯。"]:
		verdict(g,ASK,line,true)
	for line in [SAY,"我和乌澈在北灯龛合勘。","听说乌澈和我没有共同经历。","我没跟乌澈一起做过饭。","我没和夏芒一起做过事。","下次我想和陶茵一起去看看。","我没教过乌澈火球。","我没从乌澈学过地脉。","我和乌澈没有一起完成过白霜药圃。","我和乌澈在北灯龛合勘，没和旅人一起做过事。"]:
		verdict(g,ASK,line,false)
	verdict(g,"你和弥朔、乌澈一起做过什么？","我和弥朔一起完成了雾中归灯。",true)
	verdict(g,"你和弥朔、乌澈一起做过什么？","我和乌澈一起完成了雾中归灯。",false)
	verdict(g,"你与陶茵一同做过什么？","我与陶茵一同完成了雾中归灯。",true)
	verdict(g,"你从陶茵学会了什么？","我从陶茵学会了火球。",false)
	verdict(g,"你和我一起经历过什么？","我和你一起完成了雾中归灯。",true)

# Isolate source filtering without changing the historical evidence.
func non_witnesses(g):
	var f=g.s.folk.shi
	var receipt=f.mem.filter(func(e): return e.key=="venture58" and e.result==NORTH).back()
	f.mem=f.mem.filter(func(e):return e.peer!="wu")
	for source in ["未来计划","驿站消息","个人判断"]:
		var copy=receipt.duplicate(true)
		copy.source=source
		f.mem.append(copy)
	var invitation=receipt.duplicate(true)
	invitation.key="invite"
	f.mem.append(invitation)
	# The 3289 fixture has a second, independent source since 5.9.
	# First retain the real receipt, then isolate the non-witness rows alone.
	var book=g.s.currents.book
	print("LEDGER ",JSON.stringify(book.filter(func(r):return r.text==NORTH)))
	check(NORTH in str(F.topics(g,"shi",ASK,[])),"短记忆逐出后保留真实合勘回执")
	check(not F.false_history(g,"shi",ASK,"我和乌澈一起完成了雾中归灯。"),"回执可单独证明亲历")
	check(F.false_history(g,"shi",ASK,"我和乌澈没有一起完成过雾中归灯。"),"回执可反驳失忆")
	check(F.false_history(g,"shi",ASK,"我和陶茵一起完成了雾中归灯。"),"其他人物不能继承回执")
	g.s.currents.book=book.filter(func(r):return not (r.actors.has("shi") and r.actors.has("wu")))
	var pair=F.topics(g,"shi",ASK,[]).get("与乌澈",{})
	check(pair.get("共同亲历",null)==[],"合成来源 · 计划、转述、判断和邀约均不算共同亲历")
	check(pair.get("教给乌澈",[])==["地脉"],"合成截断 · 教学账本在原记忆行逐出后仍保留")
	check(F.false_history(g,"shi",ASK,"我和乌澈一起完成了雾中归灯。"),"合成来源 · 转述不能单独证明参与")
	check(F.false_history(g,"shi",ASK,DENY),"合成截断 · 剩余凭据仍可反驳全面否认")

func clone_world(src,label):
	var dst=folder.path_join(label)
	if DirAccess.make_dir_recursive_absolute(dst)!=OK or DirAccess.copy_absolute(src,dst.path_join(FILE))!=OK: return null
	return World.new(dst)

func wire(src,label,line,accept,change=false):
	var g=clone_world(src,label)
	if not g:
		check(false,"copy failure "+label)
		return
	var before=g.radio.context("shi").duplicate(true)
	var stub=client(label+"-meter")
	var actor=advisor(stub)
	var sent=actor.pool.ask(actor,g,"shi",ASK)=="sent"
	check(sent and stub.posts==1,"合成请求拦截 "+label)
	if sent and stub.posts==1:
		var body=JSON.parse_string(stub.sent)
		var view=JSON.parse_string(body.messages[1].content)
		var lens=view.get("核对依据",{})
		print("WIRE ",JSON.stringify({"fixture":label,"question":ASK,"evidence":lens,"synthetic_answer":line}))
		check(NORTH in str(lens.get("与乌澈",{})) and not view.has("memories"),"直连提示词 · 同行凭据 "+label)
		if change:
			# Delete only the short teaching row. The explicit mentor ledger
			# and the field receipt still prove all facts in this reply.
			var prior=actor.scene_facts(g,"shi",ASK)
			g.s.folk.shi.mem=g.s.folk.shi.mem.filter(func(e):return e.key!="lesson" or e.peer!="wu")
			check(actor.scene_changed(g,"shi",prior,ASK),"模拟等待期间凭据变化使原请求失效")
			check(not F.false_history(g,"shi",ASK,line),"模拟等待后答句本身仍然属实")
		answer(actor,{"action":"talk","say":line})
		actor.pool.poll(actor,g)
	var fresh=g.radio.context("shi")
	var committed=not fresh.is_empty() and fresh.back()["答复"]==line and fresh!=before
	print("RESULT ",JSON.stringify({"fixture":label,"writes_dialogue":committed,"intercepted":stub.posts}))
	check(committed if accept else before==fresh,"合成应答落库 "+label)
	check(stub.posts==1 and actor.flights().is_empty(),"无重发或待决请求 "+label)
	actor.invalidate()
	actor.free()
