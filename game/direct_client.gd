extends "res://direct_meter.gd"
const Prompt=preload("res://direct_prompt.gd")
var config={}
var saved={}
var info=""
var pause_reason=""
var testing=false
var consecutive_invalid=0

static func defaults():
	return {"base":"https://api.deepseek.com","model":"deepseek-flash","key":"","active":true,
		"calls":60,"budget":250000,"input_rate":1000000,"output_rate":2000000}

static func matches(text,pattern):
	var regex=RegEx.new()
	regex.compile(pattern)
	return text is String and not "\n" in text and regex.search(text)!=null

static func valid(cfg):
	if not matches(cfg.get("base",""),"^https://[A-Za-z0-9][A-Za-z0-9.-]*(?::[0-9]{1,5})?(?:/[A-Za-z0-9_~.-]+)*$"): return false
	var host=cfg.base.trim_prefix("https://").get_slice("/",0)
	if ":" in host and not whole(int(host.get_slice(":",1)),1,65535): return false
	if "sk-" in cfg.base.to_lower() or ".." in cfg.base or "/./" in cfg.base or cfg.base.length()>384: return false
	if not matches(cfg.get("model",""),"^[A-Za-z0-9_./:@+-]{1,96}$") or cfg.model.to_lower().begins_with("sk-"): return false
	if not matches(cfg.get("key",""),"^[!-~]{8,512}$") or cfg.key in cfg.base or cfg.key in cfg.model: return false
	if not whole(cfg.get("calls"),1,1000000) or not whole(cfg.get("budget"),1,10000000000): return false
	for field in ["input_rate","output_rate"]:
		if not whole(cfg.get(field),1,1000000000): return false
	return true

static func endpoint(base):
	return base if base.ends_with("/chat/completions") else base+"/chat/completions"

func official():
	return config.base.get_slice("/",2).to_lower()=="api.deepseek.com"

func contains_key(text):
	for c in [saved,config]:
		if c.get("key","")!="" and c.key in text: return true
	return false

func restore(ai,link):
	if not load_meter():
		link.available=Store.available()
		info="无法解锁用量账，直连已停用"
		return
	saved=Store.restore_direct()
	if not saved.is_empty() and not valid(saved):
		saved={}
		info="直连资料无法读取，请重新填写"
	if saved:
		for key in ["calls","budget","input_rate","output_rate"]: saved[key]=int(saved[key])
	if usage.route=="gateway":
		link.setup(ai)
		return
	link.available=Store.available()
	link.saved=link.available and not Store.restore().is_empty()
	if usage.route=="direct" and saved:
		if usage.locked or usage.inflight>0:
			info="上次请求中断，请主动恢复连接"
		else:
			activate(ai,saved)
			info="已恢复加密连接，未额外扣次"

func blocked():
	return fault or pause_reason!="" or config.is_empty() or usage.calls>=config.calls or usage.spent>=config.budget

func hint():
	if fault: return "用量账不可用"
	if pause_reason!="": return pause_reason
	if not config.is_empty() and (usage.calls>=config.calls or usage.spent>=config.budget): return "额度用尽"
	return ""

func activate(ai,cfg):
	config=cfg.duplicate()
	pause_reason=""
	consecutive_invalid=0
	ai.direct=self
	ai.mode="cloud"
	ai.source="configured"
	ai.failure=""
	ai.model_name=config.model
	ai.roster=ai.CAST.keys()
	ai.supports_plans=true
	ai.supports_dialog=true
	ai.supports_agents=true
	ai.supports_goals=true

func freeze(reason):
	pause_reason=reason
	info=reason+" · 暂停直连，请主动恢复"
	if not fault: set_route(usage.route,true)

func cancel(id):
	if not holds.has(id): return
	holds.erase(id)
	freeze("请求中断，已保留预扣")
	if testing:
		testing=false
		config={}

func open(ai,cfg):
	if ai.rate_left()>0: return false
	if testing or not valid(cfg):
		info="检查 HTTPS 地址、密钥、模型和正数限额"
		return false
	if not load_meter() or not set_route("offline"):
		info="用量账无法保存，未发出"
		return false
	ai.configure("","")
	config=cfg.duplicate()
	pause_reason=""
	var payload={"model":cfg.model,"messages":[{"role":"system","content":"仅输出单个 JSON 对象。禁止 Markdown、解释和代码块。"},{"role":"user","content":"连接测试。严格原样返回 {\"ok\":1}"}],"response_format":{"type":"json_object"},"max_tokens":32}
	if official():
		payload.thinking={"type":"disabled"}
		payload.reasoning_effort="low"
	var id=Crypto.new().generate_random_bytes(12).hex_encode()
	var body=JSON.stringify(payload)
	var why=reserve(id,cfg,body,32)
	if why!="":
		info=ai.CAUSES[why]+" · 检查累计上限"
		config={}
		return false
	testing=true
	info="正在测试 · 本次计入额度"
	ai.nonce=id
	ai.direct=self
	ai.source="checking"
	ai.check=ai.make_http(9.0)
	ai.check.request_completed.connect(checked.bind(ai,id))
	if post(ai.check,body)!=OK: checked(-1,0,[],PackedByteArray(),ai,id)
	return true

func post(h,body):
	h.body_size_limit=65536
	h.accept_gzip=false
	return h.request(endpoint(config.base),["Authorization: Bearer "+config.key,"Content-Type: application/json"],HTTPClient.METHOD_POST,body)

static func transport(result,status):
	if result==HTTPRequest.RESULT_TIMEOUT: return "timeout"
	if status in [401,403]: return "upstream_auth"
	if status==429: return "upstream_rate"
	if status in [400,404,422]: return "bad_request"
	if status!=200 and status>0: return "upstream_http"
	if result!=HTTPRequest.RESULT_SUCCESS or status!=200: return "upstream_network"
	return ""

func checked(result,status,_headers,body,ai,id):
	if ai.nonce!=id or not testing: return
	ai.nonce=""
	ai.check.queue_free()
	ai.check=null
	testing=false
	var data=ai.decoded(result,status,body)
	var receipt=settle(id,config,data.get("usage"))
	var why=transport(result,status)
	if why=="" and receipt.is_empty(): why="bad_usage"
	if why=="":
		var choices=data.get("choices")
		var parser=JSON.new()
		if not choices is Array or not choices or not choices[0] is Dictionary or not choices[0].get("message") is Dictionary:
			why="bad_response"
		else:
			var answer=choices[0].message.get("content")
			if not answer is String or parser.parse(answer)!=OK or not parser.data is Dictionary or not whole(parser.data.get("ok"),1,1) or not choices[0].get("finish_reason") is String or choices[0].finish_reason!="stop": why="model_format"
	if why!="":
		# A failed probe is no longer in flight. Keep the full debit if no
		# usage could be verified, including on a cold start.
		if receipt.is_empty(): set_route("offline",true)
		if why=="upstream_rate": ai.rate_until=Time.get_ticks_msec()+ai.RATE_COOLDOWN
		info=ai.CAUSES[why]+" · 未连接，核对地址、密钥或模型"
		ai.direct=null
		ai.offline(ai.CAUSES[why])
		config={}
		return
	var kept=OS.get_name()=="Android" and Store.store_direct(config)
	if kept: saved=config.duplicate()
	if not set_route("direct" if kept else "offline"):
		ai.direct=null
		ai.offline("账本不可用")
		info=ai.failure
		config={}
		return
	activate(ai,config)
	info="已验证并加密保存 · 重启自动连接" if kept else "已验证 · 仅本次连接，未保存密钥"

func send(ai):
	var q=ai.pending
	var payload=Prompt.build(q.context,config.model,official())
	var body=JSON.stringify(payload)
	if config.key in body: return "invalid_text"
	var why=reserve(q.request_id,config,body,payload.max_tokens)
	if why!="":
		freeze(ai.CAUSES[why])
		return why
	ai.http.request_completed.connect(receive.bind(ai,q.request_id))
	if post(ai.http,body)!=OK: receive(-1,0,[],PackedByteArray(),ai,q.request_id)
	return ""

func receive(result,status,_headers,body,ai,id):
	if ai.pending.get("request_id")!=id or ai.candidate!=null: return
	var q=ai.pending
	var data=ai.decoded(result,status,body)
	var receipt=settle(id,config,data.get("usage"))
	var why=transport(result,status)
	if why=="" and receipt.is_empty(): why="bad_usage"
	if why!="":
		freeze(ai.CAUSES[why])
	elif Time.get_ticks_msec()>=ai.deadline-ai.HTTP_GRACE_MS:
		why="timeout"
	else:
		var proposal=Prompt.parse(q.context,data)
		if proposal.has("code"): why=proposal.code
		elif config.key in JSON.stringify(proposal): why="model_text"
		else:
			var envelope=q.duplicate()
			envelope.erase("context")
			envelope.source="cloud"
			envelope.receipt=receipt
			envelope.merge(proposal)
			ai.candidate=envelope
	if why in ["model_format","model_truncated","model_text","model_action"]:
		consecutive_invalid+=1
		if consecutive_invalid>=3: freeze("连续三次回复无效")
	elif why=="": consecutive_invalid=0
	ai.code=status
	if why!="":
		if why=="upstream_rate": ai.rate_until=Time.get_ticks_msec()+ai.RATE_COOLDOWN
		ai.server_reason=why
		ai.candidate={}
