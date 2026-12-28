extends "res://tests/ai573.gd"
# Offline only. Copy the historical fixture before any simulation. Answer()
# injects synthetic protocol fixtures; optional replay reads redacted turns.
const F=preload("res://facts58.gd")
const Book=preload("res://parley.gd")
const FIRST="000000002804.sav"

# Headless geometry probe only, not a rendering test.
class Probe:
	var g
	var hits=[]
	var lines=[]
	const PALE=Color.WHITE
	const PAPER=Color.WHITE
	const JADE=Color.WHITE
	func text(_at,word,_size,_tone,_center=false,_shadow=false,_limit=0): lines.append(word)
	func box(_rect,_tone,_radius): pass
	func button(at,w,_title,id,_primary=false,h=65): hits.append([Rect2(at-Vector2(w,h)/2,Vector2(w,h)),id])
	func valid():
		var bounds=Rect2(0,0,940,590)
		var close=Rect2(850,14,72,72)
		for i in hits.size():
			var r=hits[i][0]
			if not bounds.encloses(r) or r.size.y<54 or r.intersects(close): return false
			for j in i:
				if r.intersects(hits[j][0]): return false
		return hits.size()>=4 and lines.size()>1

func copy_world(source,label):
	var dest=folder.path_join(label)
	DirAccess.make_dir_recursive_absolute(dest)
	check(DirAccess.copy_absolute(source.path_join(FIRST),dest.path_join(FIRST))==OK,"copied mature fixture "+label)
	return World.new(dest)

func places(g):
	var ask="What did we discover together in this forest?"
	check(F.focus(ask)==["chime"],"English forest scope")
	check(F.focus("What about there?",[{"旅人":ask}])==["chime"],"English prior")
	check(F.named_peers("xia","What did you find with Shi Yao in this forest?")==["shi"],"English pair")
	check(F.wrong_place(g,ask,"鸣铃林有无声钟，溪谷里还见到了银鱼。"),"off-topic other place")
	check(not F.wrong_place(g,ask,"我在鸣铃林找到了无声钟。"),"accurate answer")

	var q="你在溪谷调查时亲眼见过哪两处痕迹？"
	var prior=[{"旅人":q,"答复":"鱼骨刻痕和逆泉眼。"}]
	var pair=[{"旅人":"白帆渡和鸣铃林各看见了什么？","答复":"各有两处。"}]
	for alias in ["溪谷","溪边","垂藤谷"]:
		check(F.focus(alias+"你目睹过啥？")==["rill"],"regional alias "+alias)
	for word in ["那儿","那里","这地方","那片"]:
		check(F.focus(word+"呢？",prior)==["rill"],"local reference "+word)
	check(F.focus("后者呢？",pair)==["chime"] and F.focus("第一处呢？",pair)==["foam"],"ordered references")
	check("指代" in F.topics(g,"wu","那里呢？",pair),"two possible antecedents need clarification")
	check(not F.focus("那里呢？",prior+[{"旅人":"今天开心吗？","答复":"嗯。"}]),"do not infer across an unrelated turn")
	check(not F.topics(g,"wu","和我去溪谷调查",prior),"orders retain full planning context")
	var list=F.topics(g,"wu",pair[0]["旅人"],[])["逐地核对"]
	check(list.size()==2 and list[0]["亲眼所见"]==["蓝沙脚印","沉船肋骨"] and list[1]["亲眼所见"]==["哑铃树","悬钟桩"],"two sites stay separate")
	check(F.false_history(g,"wu",q,"我见过蓝沙足迹。"),"wrong regional synonym")
	check(F.false_history(g,"wu","后者呢？","逆流泉眼。",pair),"wrong referent")
	check(F.false_history(g,"wu",pair[0]["旅人"],"分别有悬钟桩和沉船肋骨。"),"reversed comparison")
	check(not F.false_history(g,"wu",pair[0]["旅人"],"分别有沉船肋骨和悬钟桩。"),"valid comparison")
	check(not F.false_history(g,"wu",q,"鱼骨纹和倒流泉眼，没见过蓝沙脚印在这儿。"),"true answer with a denial")
	check(F.false_history(g,"wu",q,"我从未见过鱼骨印。"),"denied known observation synonym")
	check(not F.false_history(g,"wu",q,"鱼骨印是我亲眼看到的，改天想去看哑钟树。"),"future investigation is not an observation")
	check(F.false_history(g,"wu","我们在溪谷一起研究过什么？","咱们共研了逆游银鱼。"),"solo research is not a joint receipt")
	check(not F.false_history(g,"xia","我们在溪谷一起研究过什么？","共研了逆游银鱼。"),"shared receipt")
	check(F.false_history(g,"wu",q,"和你一起见过逆泉眼。"),"do not invent a witness")
	check(F.false_history(g,"wu","你我同读过哪些书？","我们同读过听风。"),"do not invent a joint reading")
	var relay=F.topics(g,"xia","修复分流器是亲眼见到还是听说的？",[])["消息来源"]
	check(relay.size()==1 and "水闸公报" in relay[0] and "转述" in relay[0],"one relevant report only")
	check(F.false_history(g,"xia","谁修的？","我亲自修好了分流器。"),"news is not firsthand")
	check(not F.false_history(g,"xia","你亲眼看见了吗？","听水闸公报说修好了分流器，我没有亲眼看见。"),"attribution and uncertainty permitted")
	var common=F.together(g,"xia","我们上次一起做过什么？")
	check("荆棘之王" in common["共同亲历"].back() and common["共研"].size()==3,"recent action plus older study receipts")
	check(F.M.trust(g.s,"xia")==g.s.trust+g.s.folk.xia.trust.player,"one displayed trust total")

func stock(g):
	var q="你还缺物资吗？"
	var items=F.topics(g,"tao",q,[])["随身"]
	check(items["干粮"]==21 and items["矿石"]==9 and not items.has("药草") and not items.has("疗伤药"),"personal and station stocks separate")
	for line in ["干粮足够，只是缺些灯油。","我带着三瓶月露。","我还缺些绷带。","身上有一包药草。","我带了六瓶疗伤药。","我有十份行粮。","口粮二十份。","驿站还有五瓶疗伤药。"]:
		check(F.false_stock(g,"tao",q,line),"reject unsupported stock · "+line)
	for line in ["干粮二十一份，矿九块；驿站药草没了，疗伤药六瓶。","我有二十一份干粮，驿站有六瓶疗伤药。","灯油有没有我不确定。","我打算去买两包药草。","我有一个打算。","旅人你有一份干粮吗？","我不缺干粮。"]:
		check(not F.false_stock(g,"tao",q,line),"allow factual or non-claim · "+line)
	check(not F.false_stock(g,"tao","上次卖了几份？","我有两份干粮。"),"old transaction is not today's inventory")
	check(not F.topics(g,"tao","跟我换干粮吗？",[]),"trade retains full context")

func excursions(g):
	var who="wu"
	var f=g.s.folk[who]
	var q="上次白霜药圃的异象是我们一起处理的吗？"
	var probe=Advisor.new()
	var stock_before=probe.scene_facts(g,"tao","你手头缺物资吗？")
	g.s.market.medicine+=1
	check(probe.scene_changed(g,"tao",stock_before,"你手头缺物资吗？"),"changed counter invalidates pending inventory")
	g.s.market.medicine-=1
	probe.free()
	check(F.false_history(g,who,"你亲眼见过哪些线索？","见过倒流泉眼。"),"fresh actor cannot claim a second mark")
	g.guild.remember(g,who,"discovery","旅人解开沉钟合唱席","player",0,"驿站消息")
	check(F.false_history(g,who,"谁破解的？","我亲自解开沉钟合唱席。"),"hearsay does not credit the listener")
	check(not F.false_history(g,who,"谁破解的？","听说旅人解开沉钟合唱席。"),"attributed hearsay remains possible")
	var empty=F.topics(g,who,"最近调查过哪些异象？",[])
	check("白霜药圃" not in str(empty),"unknown adventure names not exposed")
	g.guild.remember(g,who,"route","决定调查逆泉眼")
	g.guild.remember(g,who,"review","我认为溪谷会再结霜")
	g.guild.remember(g,who,"field56","邀旅人查逆游的银鱼，准备同行","player")
	check(F.provenance(f.mem[-3])=="计划" and F.provenance(f.mem[-2])=="判断" and F.provenance(f.mem[-1])=="提议","plan, opinion and proposal are distinct")
	check("判断" in str(F.topics(g,who,"上次你是怎么判断的？",[])),"personal judgment labeled")
	check(not F.with_player(f.mem[-1]),"invitation is not a joint event")
	g.guild.remember(g,who,"field58","在回水铜管辨出顺着暖流，打开东闸")
	var lens=F.topics(g,who,q,[])["异象调查"]["白霜药圃"]
	check(not lens["完成"] and "辨纹" in lens and not lens.has("亲历"),"reading one sign does not finish the adventure")
	check(F.false_history(g,who,q,"我完成了白霜药圃。"),"no claim without completion")
	# Deliberate receipt fixtures exercise provenance. Full causal chains run separately.
	f.rounds.field58_dew=1
	g.guild.remember(g,who,"venture58","白霜药圃 · 乌澈在西桥药圃施术，渠水流回药圃","",1)
	check(F.false_history(g,who,q,"我们一起完成了白霜药圃。"),"solo outcome is not a joint one")
	var actor=Advisor.new()
	var pending_scene=actor.scene_facts(g,who,q)
	f.rounds.field58_dew=2
	var words="白霜药圃 · 旅人、乌澈在逆泉眼合勘，渠水流回药圃"
	g.guild.remember(g,who,"venture58",words,"player",1)
	var after=F.topics(g,who,q,[])["异象调查"]["白霜药圃"]
	check(after["完成"] and after["亲历"].size()==2 and after["亲历"].back()==words,"two different outcomes retained")
	check(actor.scene_changed(g,who,pending_scene,q),"new receipt invalidates stale reply")
	check(not F.false_history(g,who,q,"我们一起完成了白霜药圃。"),"joint result allowed")
	check(not F.topics(g,who,"在吗？",[]),"casual chat has no expedition lens")
	check("白霜药圃" not in str(g.council.detail(g,who,"chat","早安").memories),"unrelated dialogue skips field receipts")
	for i in 180: g.guild.remember(g,who,"buy","买到干粮"+str(i))
	check(f.mem.size()==32 and f.mem.any(func(e):return e.result==words),"joint receipt survives 180 ordinary entries")
	var book=Book.new()
	var pages=book.collect(g,who)
	check(words in str(pages[0]) and words in str(pages[1]) and "准备同行" not in str(pages[0]),"journal separates participation from proposal")
	var mirror=g.s.saga.links
	mirror["player_wu"]={"mentor":["fire"]}
	mirror["wu_player"]={"mentor":["gale"]}
	var lessons=F.together(g,who,"我们教过什么？")
	check(lessons["教给旅人"]==[g.study.NAMES.fire] and lessons["向旅人学会"]==[g.study.NAMES.gale],"teacher and student not swapped")
	actor.free()
	var older=f.mem.back().result
	for i in 512:
		g.guild.remember(g,who,"route","决定折返驿站"+str(i%3))
	check(older!=f.mem.back().result and f.mem.size()==32 and f.mem.any(func(e):return e.result==words),"bounded archive after another 512 plans")

func transport(g):
	var p=client("intercept")
	var a=advisor(p)
	var pair="白帆渡和鸣铃林各看见了什么？"
	check(a.pool.ask(a,g,"wu",pair)=="sent","intercept comparative question")
	answer(a,{"action":"talk","say":"白帆渡有蓝沙足迹，鸣铃林有悬钟桩。"})
	a.pool.poll(a,g)
	check(g.radio.context("wu").size()==1,"controller accepted first reply")
	check(a.pool.ask(a,g,"wu","后者呢？")=="sent","intercept follow-up")
	var body=JSON.parse_string(p.sent)
	var view=JSON.parse_string(body.messages[1].content)
	check(view["核对依据"]["本次只问此地"]["地名"]=="鸣铃林" and not view.has("memories"),"same-origin pronoun and bounded wire payload")
	answer(a,{"action":"talk","say":"蓝砂脚印就是我亲眼看见的。"})
	a.pool.poll(a,g)
	check(g.radio.context("wu").size()==1 and p.posts==2,"bad grounded claim neither committed nor resent")
	a.invalidate()
	a.free()

func journal_app(source):
	var app=load("res://main.tscn").instantiate()
	app.snapshot_path=folder.path_join("APP")
	DirAccess.make_dir_recursive_absolute(app.snapshot_path)
	check(DirAccess.copy_absolute(source.path_join(FIRST),app.snapshot_path.path_join(FIRST))==OK,"private UI fixture")
	root.add_child(app)
	app.action("begin")
	app.board.current="xia"
	app.action("exchange")
	app.action("shared575")
	var book=app.conversation
	check(app.page=="shared575" and book.shelf==0 and book.leaves[0].size()>4,"journal opens on shared history")
	app.action("older58")
	check(book.leaf==4,"older entries")
	app.action("newer58")
	check(book.leaf==0,"newer entries")
	app.action("shelf58_1")
	check(book.shelf==1 and book.leaves[1],"growth shelf")
	app.action("shelf58_2")
	check(book.shelf==2 and book.leaves[2].size()<=8,"bounded recent shelf")
	app.action("exchange")
	check(app.page=="exchange","return to conversation")
	app.free()

func replay(g,path):
	var data=JSON.parse_string(FileAccess.get_file_as_string(path))
	var threads={}
	for row in data.turns:
		var history=threads.get(row.actor,[])
		var reply=row.reply
		check(not F.false_history(g,row.actor,row.question,reply,history) and not F.false_stock(g,row.actor,row.question,reply),"offline replay "+row.actor+" #"+str(history.size()+1))
		history.append({"旅人":row.question,"答复":reply})
		threads[row.actor]=history

func run():
	if DisplayServer.get_name()!="headless":
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(folder)
	var args=OS.get_cmdline_user_args()
	var g=copy_world(args[0],"history")
	var before=var_to_bytes(g.s)
	places(g)
	stock(g)
	if args.size()>1: replay(g,args[1])
	for who in g.s.folk:
		var book=Book.new()
		book.open_book(g,who)
		var valid=book.leaves.size()==3
		for i in 3:
			book.shelf=i
			for j in range(0,maxi(1,book.leaves[i].size()),4):
				var p=Probe.new()
				p.g=g
				book.leaf=j
				book.journal(p,Vector2.ZERO,who)
				valid=valid and p.valid()
		check(valid,"journal action bounds, all pages "+who)
		var bag=F.topics(g,who,"你随身的物资有哪些？",[])["随身"]
		check(bag["干粮"]==g.s.folk[who].rations,"personal food "+who)
	check(before==var_to_bytes(g.s),"reading history and inventory leaves world byte-identical")
	excursions(World.new(folder.path_join("staged")))
	transport(copy_world(args[0],"thread"))
	journal_app(args[0])
	print("FACTS58 checks=",checks," failures=",errors," provider_calls=0")
	quit(int(errors>0))
