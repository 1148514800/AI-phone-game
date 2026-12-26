extends RefCounted
# A remembered endpoint and its game token are an indivisible pair. Never
# refill an editable domain with an old password behind it.
const Store=preload("res://secure_link.gd")
const LOOP="http://127.0.0.1:8787"
const DEMO="mountain-local"
var storage=Store
var available=false
var saved=false
var active=false
var writing=false
var attempt=false
var retry_at=0
var backoff=5
var info=""
var remember=false
var target=""
var restoring=false
var last_source=""

func setup(ai):
	available=storage.available()
	if not available: return
	var data=storage.restore()
	if data.is_empty(): return
	if data.get("error",false):
		info="旧连接无法解锁，请忘记后重新配对"
		saved=true
		return
	var pair=parts(data.get("token",""))
	if pair.size() not in [1,2] or not permitted(data.get("url",""),pair[0]): return
	var ca=null
	if pair.size()==2:
		if not private_host(data.url): return
		ca=usb_anchor(pair[1])
		if ca==null: return
		pin_text=pair[1]
	saved=true
	remember=true
	if begin(ai,data.url,pair[0],false,ca): restoring=true

func permitted(url,key):
	if url==LOOP and key==DEMO: return true
	return url.begins_with("https://") and key.length()>=24 and key.length()<=256 and not key.to_lower().begins_with("sk-")

var anchor=null
var pin_text=""

func private_host(url):
	return preload("res://ai.gd").local_gateway(url)

const USB="https://127.0.0.1:18156"

func usb_anchor(text):
	if text.length()<256 or text.length()>1600 or text.contains(" "): return null
	var encoded=text.replace("-","+").replace("_","/")
	while encoded.length()%4: encoded+="="
	var pem="-----BEGIN CERTIFICATE-----\n"
	for i in range(0,encoded.length(),64): pem+=encoded.substr(i,64)+"\n"
	var cert=X509Certificate.new()
	if cert.load_from_string(pem+"-----END CERTIFICATE-----\n")!=OK: return null
	return cert

func begin(ai,url,token,persist,ca=null):
	if url=="" or token=="" or (ca!=null and url!=USB and not private_host(url)) or not (ai.configure(url,token,ca) if ca!=null else ai.configure(url,token)):
		info="连接码不正确。请使用网关签发的游戏令牌。"
		return false
	restoring=false
	target=ai.url
	anchor=ca
	active=true
	attempt=true
	writing=persist and available and (ca==null or (private_host(url) and pin_text!=""))
	last_source=""
	retry_at=0
	info="正在核对网关…"
	return true

func retry(ai,manual=false):
	if ai.url!="" and not ai.token.is_empty():
		var from_store=restoring
		var history=ai.outcomes.duplicate() if not manual and ai is Node else []
		var started=begin(ai,ai.url,ai.token,remember if manual else writing,anchor)
		if started and history: ai.outcomes.append_array(history)
		restoring=from_store and not manual
		return started
	if saved: setup(ai)
	return attempt

func on_resume(ai):
	# Never resend interrupted proposals. Recheck only an existing connection.
	if active and not attempt and ai.mode=="cloud" and ai.flights().is_empty():
		retry(ai)

func tick(ai,now):
	if ai is Node and ai.direct!=null and ai.direct.recovering:
		ai.direct.poll_recovery(ai,now)
		return
	if not active: return
	if attempt and ai.source!="checking":
		attempt=false
		if ai.source in ["configured","mock","cloud"]:
			backoff=5
			retry_at=0
			if writing:
				var ok=permitted(ai.url,ai.token) and storage.store(ai.url,ai.token+(" "+pin_text if anchor!=null else ""))
				if ok:
					saved=true
					info="已验证并在此设备保存，下次自动连接"
				else: info="已连接，但未能保存新配置。仅本次可用。"
			else: info="USB 加密连接 · 仅本次有效" if anchor!=null and ai.url==USB else "已恢复设备连接" if restoring else "本次验证通过"
			writing=false
		elif ai.failure in ["网关不可用","验证已取消"]:
			retry_at=now+backoff*1000
			info="暂时离线，%d 秒后重试"%backoff
			backoff=mini(90,backoff*2)
		else:
			info=ai.failure+" · 请重新配对"
			retry_at=0
	# Transient transport loss triggers only a free status check. Never
	# replay an old plan or question after connectivity changes.
	if not attempt and ai.mode=="cloud" and ai.get("quota_calls")==0 and ai.flights().is_empty():
		ai.offline("额度用尽")
		info="额度已用尽，已切回本地规则"
	if not attempt and retry_at==0 and ai.source=="fallback" and ai.failure in ["连接中断","等待超时","网关异常","账本不可用"] and ai.mode!="" and ai.flights().is_empty():
		ai.offline("网关不可用")
		retry_at=now+backoff*1000
		info="连接中断，%d 秒后重新验证"%backoff
		backoff=mini(90,backoff*2)
	if ai.source!=last_source:
		if ai.source=="fallback" and ai.mode=="" and not attempt and retry_at==0:
			info="额度已用尽，已切回本地规则" if ai.failure=="额度用尽" else ai.failure+" · 请检查游戏令牌"
		last_source=ai.source
	if retry_at>0 and now>=retry_at and not attempt and ai.flights().is_empty():
		retry(ai)

func drop_link(ai,erase):
	anchor=null
	pin_text=""
	ai.configure("","")
	active=false
	attempt=false
	writing=false
	retry_at=0
	backoff=5
	target=""
	if erase:
		if storage.forget():
			info="已清除设备上的连接"
			saved=false
			remember=false
		else: info="本次已断开，设备记录删除失败，请再试一次"
	else: info="已离线，重新连接可恢复已存网关" if saved else "当前使用本地规则"

func parts(code):
	return code.strip_edges().replace("\t"," ").replace("\n"," ").replace("\r"," ").split(" ",false)

func action(app,id):
	if id not in ["connect","local","forget_link","remember_link","test_link","retry_link"]: return false
	if app.page!="network": return true
	var ai=app.ai
	var field=app.fields[1]
	match id:
		"connect":
			if attempt: return true
			var code=parts(field.text)
			var ca=null
			if Array(code).any(func(piece):return piece.to_lower().begins_with("sk-")):
				field.clear()
				info="不能填写供应商密钥，请使用网关签发的连接码"
				return true
			if code.size()==3 and (code[0]==USB or private_host(code[0])):
				ca=usb_anchor(code[2])
				if ca==null:
					info="连接证书无效，重新获取连接码"
					return true
			elif code.size()!=2:
				info="需要一行连接码，格式为域名、空格、游戏令牌"
				return true
			var addr=code[0]
			if not "://" in addr: addr="https://"+addr
			if not permitted(addr,code[1]) or not ai.legal_endpoint(addr.trim_suffix("/")):
				info="请检查 HTTPS 域名和游戏令牌，不能填写供应商密钥"
				return true
			backoff=5
			var previous=pin_text
			pin_text=code[2] if ca!=null and addr!=USB else ""
			if begin(ai,addr,code[1],remember,ca):
				field.clear()
				app.g.radio.clear()
				app.ai_line=""
				field.release_focus()
				app.hide_keyboard()
			else: pin_text=previous
		"test_link":
			field.text=LOOP+" "+DEMO
			info="本机模拟仅连接测试服务，不调用真实模型"
		"retry_link":
			if not attempt and not retry(ai,true): info="请先粘贴连接码"
		"remember_link":
			if anchor!=null and ai.url==USB:
				info="USB 连接只在本次旅途中有效"
			elif available and not attempt:
				remember=not remember
				if not remember: writing=false
				info="下次验证通过后将安全保存" if remember else "新连接仅本次有效。清除旧记录请点忘记。"
			elif not available: info="此设备不支持安全保存，仅本次连接"
		"local","forget_link":
			app.g.radio.clear()
			drop_link(ai,id=="forget_link")
			app.ai_line=""
			field.clear()
			if id=="local": app.show_page("pause")
	return true

func draw(ui):
	var app=ui.game
	var ai=app.ai
	var o=(ui.center-Vector2(475,295)).round()
	ui.draw_rect(Rect2(Vector2.ZERO,ui.size),Color("061b29b8"))
	ui.box(Rect2(o,Vector2(950,590)),ui.PANEL,24,Color("9be0d174"))
	ui.text(o+Vector2(42,50),"游戏网关",32,ui.GOLD)
	ui.button(o+Vector2(325,42),219,"切换到模型直连","direct",false,54)
	ui.round_btn(o+Vector2(896,52),31,"close",ui.TEAL)
	ui.text(o+Vector2(744,51),ai.status_text(),20,ui.JADE,true,false,177)
	var f=app.fields[1]
	var pair=parts(f.text)
	var host=ai.url
	if pair.size() in [2,3] and ai.legal_endpoint(pair[0] if "://" in pair[0] else "https://"+pair[0]) and not "sk-" in pair[0].to_lower():
		host=pair[0]
	ui.text(o+Vector2(44,106),"网关   "+host.left(65) if host!="" else "粘贴一行连接码，核对网关后点连接",22,ui.PAPER,false,false,844)
	f.position=o+Vector2(44,137)
	f.size=Vector2(632,62)
	ui.button(o+Vector2(801,168),209,"验证中…" if attempt else "连接并验证","connect",true,62)
	ui.button(o+Vector2(213,254),338,("✓  记住连接" if remember else "○  记住连接") if available else "仅本次连接","remember_link",remember,60)
	ui.button(o+Vector2(512,254),224,"重新连接","retry_link",false,60)
	ui.button(o+Vector2(790,254),232,"本机模拟","test_link",false,60)
	ui.box(Rect2(o+Vector2(44,309),Vector2(862,132)),Color("1a4048"),15)
	var explain=info if info!="" else "连接码由网关提供。不要填供应商密钥。"
	if not ai.outcomes.is_empty() and not attempt and ai.mode!="" and f.text=="" and info in ["USB 加密连接 · 仅本次有效","本次验证通过","已恢复设备连接","已验证并在此设备保存，下次自动连接"]:
		explain=ai.summary()
	ui.text(o+Vector2(64,337),explain,21,ui.JADE,false,false,813)
	ui.text(o+Vector2(64,376),ai.plan_label() if ai.mode!="" else "格式    网关域名  空格  游戏令牌",21,ui.PAPER,false,false,803)
	ui.text(o+Vector2(64,413),"验证免费。联网发送现场与对话，规划和交谈可能计费。可随时离线。",18,ui.PALE)
	ui.button(o+Vector2(175,515),262,"离线模式","local")
	ui.button(o+Vector2(475,515),270,"忘记已存连接" if saved else "清除连接","forget_link")
	ui.button(o+Vector2(774,515),264,"回到旅途","close",true)
