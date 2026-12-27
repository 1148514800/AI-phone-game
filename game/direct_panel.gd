extends RefCounted
const Store=preload("res://secure_link.gd")
const Client=preload("res://direct_client.gd")
const LABELS=["服务地址","API Key","模型名称","次数上限","预算 USD","输入单价","输出单价"]
const LIMITS=[385,512,96,7,12,12,12]
var edits=[]
var limit={"calls":0,"budget":0}
var last_limit=[]

func page(app,id):
	for f in edits:
		f.release_focus()
		f.clear()
		f.visible=false
		f.queue_free()
	edits.clear()
	Store.protect_input(id in ["network","direct"])
	if id!="direct": return
	var p=app.personal
	p.load_meter()
	var cfg=p.config if p.config else p.saved if p.saved else Client.defaults()
	var values=[cfg.base,"",cfg.model,str(int(cfg.calls)),usd(cfg.budget),usd(cfg.input_rate),usd(cfg.output_rate)]
	for i in LABELS.size():
		var f=LineEdit.new()
		f.z_index=6
		f.add_theme_font_override("font",app.hud.font)
		f.add_theme_font_size_override("font_size",22)
		f.max_length=LIMITS[i]
		f.secret=i==1
		f.context_menu_enabled=i!=1
		f.drag_and_drop_selection_enabled=i!=1
		f.clear_button_enabled=true
		f.text=values[i]
		if i==1:
			f.placeholder_text="留空沿用此地址已存的密钥" if p.saved else "只填模型服务的密钥，输入后隐藏"
			f.virtual_keyboard_type=LineEdit.KEYBOARD_TYPE_PASSWORD
		elif i==0: f.virtual_keyboard_type=LineEdit.KEYBOARD_TYPE_URL
		elif i>=3: f.virtual_keyboard_type=LineEdit.KEYBOARD_TYPE_NUMBER_DECIMAL
		f.text_submitted.connect(func(_t): app.hide_keyboard())
		app.add_child(f)
		edits.append(f)

static func usd(n):
	return ("%.6f"%(n/1000000.0)).trim_suffix("000").trim_suffix("00").trim_suffix("0").trim_suffix(".")

static func micros(s):
	if not Client.matches(s,"^[0-9]{1,5}(?:[.][0-9]{1,6})?$"): return 0
	return roundi(float(s)*1000000)

func fields(p):
	var v=edits.map(func(f):return f.text.strip_edges())
	var c=Client.defaults()
	c.base=v[0].trim_suffix("/")
	c.key=v[1]
	if c.key=="" and p.saved.get("base","")==c.base: c.key=p.saved.key
	c.model=v[2]
	c.calls=int(v[3]) if Client.matches(v[3],"^[0-9]{1,7}$") else 0
	c.budget=micros(v[4])
	c.input_rate=micros(v[5])
	c.output_rate=micros(v[6])
	return c

func stop(app):
	app.link.drop_link(app.ai,false)
	app.personal.config={}
	app.g.radio.clear()
	app.ai_line=""

func action(app,id):
	if id not in ["paste_key","offline","test_direct","forget_direct","restore_direct"]: return false
	if app.page!="direct" or edits.size()!=7: return true
	var p=app.personal
	var ai=app.ai
	for f in edits: f.release_focus()
	app.hide_keyboard()
	match id:
		"paste_key":
			if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
				var value=DisplayServer.clipboard_get().strip_edges()
				if Client.matches(value,"^[!-~]{8,512}$"):
					edits[1].text=value
					p.info="已粘贴到隐藏输入框，请核对服务域名"
				else: p.info="剪贴板中没有可用的密钥"
		"test_direct":
			if p.testing or p.recovering: return true
			if p.recovery_left()>0:
				p.info=p.recovery_note()
				return true
			if ai.rate_left()>0:
				p.info="服务限流，请稍候"
				return true
			var c=fields(p)
			var gw=Store.restore().get("token","").get_slice(" ",0)
			if not Client.valid(c) or c.key==ai.token or c.key==gw:
				p.info="请检查 HTTPS 地址、模型、正数限额和单价。改地址后请重填密钥"
				return true
			stop(app)
			edits[1].clear()
			p.open(ai,c)
		"restore_direct":
			if p.testing or p.recovering: return true
			if p.recovery_left()>0:
				p.info=p.recovery_note()
				return true
			if ai.rate_left()>0:
				p.info="服务限流，请稍候"
				return true
			var c=fields(p)
			if p.config and edits[1].text=="" and c.base==p.config.base: c.key=p.config.key
			if not Client.valid(c) or (c!=p.saved and c!=p.config):
				p.info="没有相同的已验证配置，请先测试连接"
				return true
			stop(app)
			p.recover(ai,c)
			edits[1].clear()
		"offline","forget_direct":
			stop(app)
			var ok=p.set_route("offline")
			p.info="已断开 · 本地规则，保留已存配置" if ok else "仅本次离线，关闭前请再试"
			if id=="forget_direct":
				p.saved={}
				p.info="已清除直连密钥和配置 · 用量保留" if Store.forget_direct() else "已离线，清除失败请重试"
			app.show_page("direct")
	return true

func row_y(i):
	return 89+64*i if i<3 else 281+64*int((i-3)/2.0)

func draw(ui):
	var app=ui.game
	var p=app.personal
	var o=(ui.center-Vector2(518,332)).round()
	# Keep the active numeric row and its label above a landscape keyboard.
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		var keyboard=DisplayServer.virtual_keyboard_get_height()
		if keyboard>0:
			var usable=ui.size.y*(1.0-float(keyboard)/maxi(1,DisplayServer.window_get_size().y))
			for i in edits.size():
				if edits[i].has_focus():
					o.y-=maxf(0,o.y+row_y(i)+62-usable)
	ui.draw_rect(Rect2(Vector2.ZERO,ui.size),Color("061b29ba"))
	ui.box(Rect2(o,Vector2(1036,664)),ui.PANEL,24,Color("9be0d174"))
	ui.text(o+Vector2(38,52),"模型直连",32,ui.GOLD)
	ui.text(o+Vector2(202,49),app.ai.status_text(),20,ui.JADE,false,false,386)
	ui.button(o+Vector2(674,45),164,"游戏网关","network",false,56)
	ui.button(o+Vector2(854,45),162,"离线模式","offline",false,56)
	ui.round_btn(o+Vector2(983,45),29,"close",ui.TEAL)
	for i in edits.size():
		var x=38 if i<3 or i%2==1 else 530
		var y=row_y(i)
		ui.text(o+Vector2(x,y+35),LABELS[i],22,ui.PAPER)
		var f=edits[i]
		f.position=o+Vector2(x+136,y)
		f.size=Vector2(687 if i==1 else 824 if i<3 else 332,52)
		if i==1: ui.button(o+Vector2(937,y+26),119,"粘贴","paste_key",false,52)
		if i==1 and p.saved and not p.testing: f.placeholder_text="已加密保存 · 地址相同时可留空"
	ui.text(o+Vector2(40,431),"单价为美元 / 百万 Token。自动规划预留末段额度给传话，不能替代供应商限额。",19,ui.PALE)
	ui.box(Rect2(o+Vector2(36,447),Vector2(964,118)),Color("1a4048"),16)
	var u=p.usage
	var inputs=[edits[3].text.strip_edges(),edits[4].text.strip_edges()]
	if inputs!=last_limit:
		last_limit=inputs
		limit.calls=int(inputs[0]) if Client.matches(inputs[0],"^[0-9]{1,7}$") else 0
		limit.budget=micros(inputs[1])
	var detail="累计 %d 次 · $%.6f    按填写上限余 %d 次 · $%.6f    待确认 %d"%[u.calls,u.spent/1000000.0,maxi(0,limit.calls-u.calls),maxi(0,limit.budget-u.spent)/1000000.0,u.uncertain]
	ui.text(o+Vector2(56,478),detail,21,ui.GOLD,false,false,920)
	var note=p.recovery_note() if p.recovering or p.recovery_left()>0 else p.info if p.info!="" else "仅连接可信服务。测试会计费，游戏时发送人物处境和对话。"
	var stats=("输入 %d · 输出 %d   "%[u.prompt,u.completion])+app.ai.summary() if app.ai.direct!=null else ""
	if app.ai.direct!=null and p.letters_only() and not app.ai.blocked() and not p.recovering: stats="仅为手动传话保留余量，日常决定交由本地规则。用完即停。"
	ui.text(o+Vector2(56,514),note,21,ui.JADE,false,false,920)
	ui.text(o+Vector2(56,546),stats if stats!="" else "测试通过后 Android 加密保存并自动恢复。切换模型、忘记或重启不重置用量。",18,ui.PALE,false,false,914)
	ui.button(o+Vector2(163,612),248,"测试中…" if p.testing else "测试并连接 · 1 次","test_direct",true,64)
	ui.button(o+Vector2(414,612),218,"检查中…" if p.recovering else "恢复连接","restore_direct",false,64)
	ui.button(o+Vector2(653,612),220,"忘记直连","forget_direct",false,64)
	ui.button(o+Vector2(891,612),210,"回到旅途","close",false,64)
