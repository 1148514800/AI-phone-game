extends RefCounted
# Only accepted replies are journalled. Raw input and account credentials never enter a journey.
func action(app,id):
	if id not in ["follow_up","ask","send_letter","reports","exchange","flip","letter_back","shared575"]: return false
	var who=app.board.current
	var g=app.g
	var s=g.s
	var ai=app.ai
	match id:
		"exchange","reports","shared575": app.show_page(id)
		"flip": app.scroll=0 if app.scroll+4>=g.s.dispatch_log.size() else app.scroll+4
		"letter_back": app.show_page("team" if who=="xia" and s.joined else "folk_"+who)
		"follow_up","ask","send_letter":
			var line="你准备去哪儿？" if id=="ask" else g.wild.question(g,who,g.radio.context(who))[1] if id=="follow_up" else app.fields[0].text.strip_edges()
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
	ui.text(o+Vector2(44 if listing else 132,43),"公会   /   行程动态" if listing else "传话   /   "+ui.g.guild.tag(who),29,ui.GOLD)
	if game.page=="shared575":
		ui.text(o+Vector2(132,84),"行旅手记   ·   按经历时间排列，来自实际发生的事件",20,ui.PALE)
		var rows=[]
		for e in f.mem:
			rows.append([e.weight+int(e.peer=="player")*8+int(e.key in ["field56","water","discover"])*3,e])
		var memories=preload("res://memory575.gd").select(rows,"",4)
		memories.sort_custom(func(a,c): return a.time<c.time)
		if not memories: ui.text(o+Vector2(470,300),"还没有记下特别的经历。",23,ui.PAPER,true)
		for i in memories.size():
			var e=memories[i]
			var at=o+Vector2(42,122+90*i)
			ui.box(Rect2(at,Vector2(856,81)),Color("1e414b"),12)
			var label="%02d:%02d   ·   %s"%[int(e.time/60),int(e.time)%60,ui.g.council.event_source(e)]
			if e.peer=="player": label+="   ·   与你有关"
			ui.text(at+Vector2(23,22),label,18,ui.JADE)
			ui.text(at+Vector2(23,54),e.result,21,ui.PAPER,false,false,806)
		ui.button(o+Vector2(470,531),280,"返回传话","exchange",true)
		return
	if not listing: ui.button(o+Vector2(740,46),174,"行旅手记","shared575",false,52)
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
		var has_prior=not ui.g.radio.context(who).is_empty()
		ui.button(o+Vector2(752,531),266,ui.g.wild.question(ui.g,who,thread)[0],"follow_up" if has_prior else "ask",true)
	elif records.size()>4: ui.button(o+Vector2(752,531),266,"更早" if game.scroll+4<records.size() else "最新","flip",true)
