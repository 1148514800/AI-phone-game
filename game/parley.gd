extends RefCounted
# Only accepted replies are journalled. Raw input and account credentials never enter a journey.
const Facts=preload("res://facts58.gd")
const SHELVES=["同行","成长","近事"]
var shelf=0
var leaves=[]
var leaf=0
var owner=""

# Snapshot a small selection once per opening, never re-sort while reading.
# Wordless legacy counters and proposals cannot establish a shared adventure.
func collect(g,id):
	var f=g.s.folk[id]
	var p=g.s.annals.people[id]
	var shared=[]
	var growth=[]
	var recent=[]
	var rows=f.mem.duplicate()
	rows.reverse()
	for e in rows:
		var label=Facts.provenance(e)
		if label=="转述": label+=" · "+e.source
		elif g.council.event_source(e)=="旅人视角": label="旅人视角"
		var row=[e.time,label,e.result]
		if Facts.with_player(e): shared.append(row)
		if label=="亲历" and e.key in ["venture58","expedition","inquiry","master","lesson","teach","learn","field56","discovery"]: growth.append(row)
		if recent.size()<8 and not recent.any(func(a):return a[2]==e.result): recent.append(row)
	for turn in p.turns:
		if turn.get("changed",true): growth.append([turn.time,"长期志向  ·  "+turn.source,turn.to])
	var tie=g.Social.tie(g,id,"player")
	for key in ["first_kept","setback"]:
		if key in tie:
			var mark=tie[key]
			shared.append([mark.at,"首次守约" if key=="first_kept" else Facts.M.OUTCOME[mark.result],mark.text])
	# Old co-authorship and teaching receipts have no saved date. Label them
	# explicitly; never assign one from a different encounter.
	var records=Facts.together(g,id,"")
	for field in ["共研","同读","向旅人学会","教给旅人"]:
		for item in records.get(field,[]):
			if not shared.any(func(a):return item in a[2]): shared.append([-1,"同行留痕",field+"  ·  "+item])
	var books=[]
	for group in [shared,growth,recent]:
		group.sort_custom(func(a,b):return a[0]>b[0])
		var keep=[]
		for row in group:
			if not keep.any(func(a):return a[2]==row[2]): keep.append(row)
		books.append(keep)
	return books

func open_book(g,id):
	leaves=collect(g,id)
	owner=id
	shelf=0 if leaves[0] else 1 if leaves[1] else 2
	leaf=0

func journal(ui,o,who):
	if owner!=who or not leaves: open_book(ui.g,who)
	var pages=leaves[shelf]
	var count=ceili(pages.size()/4.0)
	var caption=["和你一起经历过的事","长期志向  ·  "+ui.g.s.annals.people[who].purpose,"计划与传闻还需核实"][shelf]
	ui.text(o+Vector2(132,84),caption,20,ui.PALE,false,false,670)
	for i in SHELVES.size():
		ui.button(o+Vector2(466+145*i,41),135,SHELVES[i],"shelf58_"+str(i),i==shelf,56)
	if not pages: ui.text(o+Vector2(470,300),["还没有记下共同经历。","尚未记下转折或新发现。","还没有记下特别的经历。"][shelf],23,ui.PAPER,true)
	for i in mini(4,pages.size()-leaf):
		var e=pages[leaf+i]
		var at=o+Vector2(42,122+90*i)
		ui.box(Rect2(at,Vector2(856,81)),Color("1e414b"),12)
		var label=("%02d:%02d   ·   "%[int(e[0]/60),int(e[0])%60] if e[0]>=0 else "")+e[1]
		ui.text(at+Vector2(23,22),label,18,ui.JADE)
		ui.text(at+Vector2(23,54),e[2],21,ui.PAPER,false,false,806)
	if count>1:
		ui.text(o+Vector2(868,92),"%d/%d"%[1+int(leaf/4),count],18,ui.PALE,true)
		if leaf>0: ui.button(o+Vector2(170,531),224,"较新","newer58",false)
		if leaf+4<pages.size(): ui.button(o+Vector2(770,531),224,"较早","older58",false)
	ui.button(o+Vector2(470,531),280,"返回传话","exchange",true)

func action(app,id):
	if app.page=="shared575" and leaves:
		if id in ["shelf58_0","shelf58_1","shelf58_2"]:
			shelf=int(id.right(1))
			leaf=0
			return true
		if id in ["newer58","older58"]:
			leaf=clampi(leaf+(4 if id=="older58" else -4),0,4*maxi(0,ceili(leaves[shelf].size()/4.0)-1))
			return true
	if id not in ["follow_up","ask","send_letter","reports","exchange","flip","letter_back","shared575"]: return false
	var who=app.board.current
	var g=app.g
	var s=g.s
	var ai=app.ai
	match id:
		"exchange","reports": app.show_page(id)
		"shared575":
			open_book(g,who)
			app.show_page(id)
		"flip": app.scroll=0 if app.scroll+4>=g.s.dispatch_log.size() else app.scroll+4
		"letter_back": app.show_page("team" if who=="xia" and s.joined else "folk_"+who)
		"follow_up","ask","send_letter":
			var line="你准备去哪儿？" if id=="ask" else preload("res://voice511.gd").question(g,who,g.radio.context(who))[1] if id=="follow_up" else app.fields[0].text.strip_edges()
			if line.is_empty() or line.to_lower().contains("sk-") or app.personal.contains_key(line) or (ai.token!="" and line.contains(ai.token)):
				app.toast("请填写给人物的话，勿输入密钥或令牌。","")
				return true
			if line.trim_suffix("。") in ["我来送粮","我给你送干粮","我想帮忙","需要帮忙吗","需要帮忙吗？"]:
				var t=g.Social.page(g,"meal/"+who)
				if t:
					app.board.stories.cursor=app.board.stories.ordered(g).find(t)
					app.board.stories.offset=0
					app.show_page("story55")
					return true
			var state=ai.pool.ask(ai,g,who,line) if ai.supports_dialog and not (ai.direct!=null and ai.blocked()) else "local"
			if state=="limited":
				app.toast(ai.status_text()+"，请稍后再发。","")
				return true
			if state in ["busy","invalid"]:
				app.toast("还有消息在等候，请稍后再发。" if state=="busy" else "暂时无法发送。","")
				return true
			app.show_page("")
			g.radio.dismiss_message()
			if state=="local": g.council.local_chat(g,who,line)
			elif state=="queued": app.toast("已排队 · "+g.guild.tag(who)+"稍后答复","click")
			else: app.toast("已传给"+g.guild.tag(who)+"，可以继续走。","click")
	return true

func draw(ui):
	var game=ui.game
	var b=game.board
	var who=b.current
	var s=ui.g.s
	var f=s.folk[who]
	var listing=game.page=="reports"
	var o=(ui.center-Vector2(470,295)).round()
	ui.draw_rect(Rect2(Vector2.ZERO,ui.size),Color("051624b8"))
	ui.box(Rect2(o,Vector2(940,590)),ui.PANEL,23,Color("8cc3b673"))
	ui.round_btn(o+Vector2(886,50),31,"close",ui.TEAL)
	if not listing: b.portrait(ui,who,o+Vector2(69,62),39)
	ui.text(o+Vector2(44 if listing else 132,43),"公会   /   行程动态" if listing else ("手记   /   " if game.page=="shared575" else "传话   /   ")+ui.g.guild.tag(who),29,ui.GOLD)
	if game.page=="shared575":
		journal(ui,o,who)
		return
	if not listing: ui.button(o+Vector2(740,46),174,"行旅手记","shared575",false,56)
	var caption="按收到时间排列，点一条可查看人物。" if listing else ui.g.guild.state(ui.g,who)+"     ·     "+game.ai.status_text()
	ui.text(o+Vector2(44 if listing else 132,84),caption,20,ui.PALE,false,false,711 if listing else 508)
	var records=s.dispatch_log if listing else f.dialog
	var thread=ui.g.radio.context(who)
	if not listing:
		var field=game.fields[0]
		field.position=o+Vector2(44,123)
		field.size=Vector2(647,61)
		ui.button(o+Vector2(802,154),188,"发送","send_letter",true,61)
		var example="可以问「到哪一步了」「你为什么去」，或商量「慢一点」「给我送干粮」。"
		if game.ai.supports_dialog: example="请用自己的话商量。对方可能拒绝，答应的事仍要到现场完成。"
		if game.ai.direct!=null and not game.ai.blocked() and game.ai.direct.letters_only(): example="自动行动由本地规则处理，余下云端额度仅用于你主动发出的传话。"
		elif ui.g.Social.page(ui.g,"meal/"+who): example="对方正在求粮。发送「我来送粮」查看约定，再决定是否答应。"
		elif thread.size()>0: example="你刚才说   "+thread.back()["旅人"].left(38)
		ui.text(o+Vector2(46,215),example,19,ui.PALE,false,false,844)
	var count=4 if listing else 2
	for i in range(count):
		var idx=records.size()-1-i-game.scroll
		if idx<0: break
		var e=records[idx]
		var actor=e.who if listing else who
		var source=e.source if listing else e.who
		var v=o+Vector2(43,120+i*88 if listing else 245+i*118)
		var rect=Rect2(v,Vector2(854,80 if listing else 108))
		ui.box(rect,Color("1e414b"),13)
		if listing:
			b.portrait(ui,actor,v+Vector2(44,40),27)
			ui.hits.append([rect,"folk_"+actor])
		var sec=e.when if listing else e.time
		var at=v+Vector2(94 if listing else 23,23)
		var label="%02d:%02d   %s   ·   %s   /   %s"%[int(sec/60),sec%60,ui.g.guild.tag(actor),source,e.action]
		ui.text(at,label,19,ui.GOLD if source=="云端" else ui.JADE)
		var line=e.line if listing else e.text
		ui.text(at+Vector2(0,32),line.left(35)+("…" if listing and line.length()>35 else ""),21,ui.PAPER,false,false,735)
		if not listing and line.length()>35: ui.text(at+Vector2(0,61),line.substr(35),20,ui.PAPER,false,false,806)
	if records.is_empty():
		ui.text(o+Vector2(470,306),"还没有传话记录" if listing else ui.g.guild.PEOPLE[who][2],25,ui.PAPER,true)
		ui.text(o+Vector2(470,354),"模型决策和本地传话会在这里留档。" if listing else "可以先问问对方打算去哪里。",20,ui.PALE,true)
	ui.button(o+Vector2(180,531),266,"返回公会" if listing else "查看行程","guild" if listing else "letter_back")
	ui.button(o+Vector2(466,531),266,"伙伴连接","direct")
	if not listing:
		var prompt=preload("res://voice511.gd").question(ui.g,who,thread)
		ui.button(o+Vector2(752,531),266,prompt[0],"follow_up" if thread or prompt[1]!="你准备去哪儿？" else "ask",true)
	elif records.size()>4: ui.button(o+Vector2(752,531),266,"更早" if game.scroll+4<records.size() else "最新","flip",true)
