extends Node
# One nonblocking channel per in-flight actor. Only the main loop applies replies.
const ACTIONS=["decline","follow","hold","retreat","rescue","assist","scout","gather","cover"]
const CAST=preload("res://registry.gd").CAST
var roster=[]
var supports_agents=false
var supports_goals=false
var handshake_quota=""
const TARGETED=["scout","gather","cover"]
const EVENT_COOLDOWN=12000 # Wall time in ms, unaffected by accelerated game clocks.
const SHIFT_MARGIN=1.5 # Game seconds. A shore shift updates stock and household needs.
const HTTP_GRACE_MS=500 # Time reserved for final main-loop validation.
const RATE_COOLDOWN=30000
var direct=null
var url=""
var token=""
var source="local"
var mode=""
var failure=""
var next_auto=0
var pending={}
var candidate=null
# A reload of the same slot can have the same world, agenda and event count.
# Bind the flight to its live Expedition too. Never send this ID to the gateway.
var origin_id=0
var epoch=Crypto.new().generate_random_bytes(10).hex_encode()
var deadline=0
var http:HTTPRequest
var check:HTTPRequest
var nonce=""
var code=0
var last_receipt={}
var last_action=""
var last_actor=""
var last_kind=""
var last_say=""
var last_request_id=""
var supports_plans=false
var supports_dialog=false
var model_name=""
# In-memory only. No URL, token, prompt, response body or server-provided prose.
const CAUSES={"ok":"已采纳","cancelled":"取消请求","replaced":"改为新请求","world_changed":"旅程切换","action_changed":"现场目标改变","plan_changed":"人物计划已变","invalid_action":"动作无效","invalid_text":"回复不合规","bad_envelope":"回执不符","bad_receipt":"用量不符","bad_source":"来源不符","timeout":"等待超时","network":"连接中断","save_failed":"存档失败","commit_failed":"现场未执行","auth":"令牌无效","busy":"网关繁忙","duplicate":"重复请求","too_large":"消息过长","bad_request":"请求格式错误","quota":"额度用尽","ledger":"账本不可用","expired":"提议过期","upstream_timeout":"模型超时","upstream_auth":"模型授权失败","upstream_rate":"模型限流","upstream_http":"模型服务异常","upstream_network":"模型连接中断","bad_usage":"用量异常","bad_response":"响应格式异常","model_truncated":"回复截断","model_format":"模型格式错误","model_action":"模型动作无效","model_text":"模型文本不合规","gateway":"网关异常","refused":"人物暂不接受",
	"facts_changed":"所问情况已变","fact_conflict":"答复与人物记录不符","background":"切至后台"}
var outcomes=[]
var started=0
var server_reason=""
var trouble=0
var chat_serial=-1
var transport_result=-1
var provider_http=0
var validation_detail=""

func detail(reason):
	match reason:
		"ok","cancelled","background","replaced","refused","save_failed","commit_failed","quota","ledger","busy","duplicate": return reason
		"world_changed","action_changed","plan_changed","facts_changed": return "state_changed"
		"timeout","expired","upstream_timeout": return "timeout"
		"network","upstream_network": return "transport"
		"upstream_auth","upstream_rate","upstream_http": return "provider"
		"gateway","auth": return "gateway"
		"invalid_action","model_format": return validation_detail if validation_detail!="" else "protocol"
	return "protocol"

func layer(reason):
	match reason:
		"timeout": return "local" if code==200 and transport_result==HTTPRequest.RESULT_SUCCESS else "transport"
		"expired": return "gateway" if server_reason=="expired" else "local"
		"network","upstream_network": return "transport"
		"upstream_timeout","upstream_auth","upstream_http","bad_usage","bad_response": return "provider"
		"upstream_rate": return "gateway" if direct==null and code==429 and provider_http==0 else "provider"
		"auth","gateway","busy","duplicate","too_large","bad_envelope","bad_source": return "gateway"
		"quota","ledger": return "local" if direct!=null else "gateway"
		"bad_request": return "provider" if direct!=null else "gateway"
		"model_format","model_truncated","model_action","model_text","invalid_action","invalid_text","fact_conflict": return "model"
	return "local"

func note_result(q,reason):
	var now=Time.get_ticks_msec()
	outcomes.append({"id":q.request_id,"actor":q.actor_id,"kind":q.context.get("kind","plan" if q.context.trigger=="journey" else q.context.trigger),
		"http":code,"ms":maxi(0,now-started),"reason":reason,"mode":mode,"channel":"direct" if direct!=null else "gateway",
		"detail":detail(reason),"layer":layer(reason),"survey":q.context.get("status",{}).has("inquiry"),"transport":transport_result,"provider_http":provider_http})
	if outcomes.size()>24: outcomes.pop_front()

func summary():
	if outcomes.is_empty(): return ""
	var e=outcomes.back()
	var ok=outcomes.filter(func(item):return item.reason=="ok").size()
	var issue=""
	for i in range(outcomes.size()-1,-1,-1):
		if outcomes[i].reason!="ok":
			issue="    上次未采纳 · "+CAUSES[outcomes[i].reason]
			break
	return "近 %d 次采纳 %d 次    最近 · %s  %.1f 秒"%[outcomes.size(),ok,CAST.get(e.actor,""),e.ms/1000.0]+issue

signal reply(text)
signal plan_resolved(actor,kind,ok)

var pool
var peer
var rate_until=0

func rate_left():
	return maxi(rate_until,peer.rate_until if peer!=null else 0)-Time.get_ticks_msec()

func limit_rate(headers):
	var wait=RATE_COOLDOWN
	for line in headers:
		if not line.to_lower().begins_with("retry-after:"): continue
		var value=line.substr(12).strip_edges()
		if value.length()<=9 and value.is_valid_int():
			wait=maxi(wait,mini(86400,int(value))*1000)
	rate_until=maxi(rate_until,Time.get_ticks_msec()+wait)

func account_error():
	return not pending.is_empty() and server_reason in ["quota","auth","upstream_auth"]

func blocked():
	if direct!=null and direct.blocked(): return true
	return (mode=="cloud" and quota_calls==0) or rate_left()>0 or account_error() or (peer!=null and peer.account_error())

func start_pool():
	if pool==null:
		pool=preload("res://request_pool.gd").new()
		pool.setup(self)

func flights():
	var items=[]
	if not pending.is_empty(): items.append(pending)
	if pool!=null and not pool.second.pending.is_empty(): items.append(pool.second.pending)
	return items

func cancel_actor(id):
	if pending.get("actor_id","")==id: cancel_current("cancelled")
	if pool!=null:
		if pool.second.pending.get("actor_id","")==id: pool.second.invalidate()
		pool.queue=pool.queue.filter(func(e):return e.actor!=id)

func origin_label():
	if mode=="mock": return "模拟"
	return "云端"

func status_text():
	if direct!=null:
		if direct.recovering: return "检查 TLS · 不计费"
		if source=="checking": return "正在测试直连"
		if rate_left()>0: return "模型限流 %d秒"%ceili(rate_left()/1000.0)
		if direct.manual_first and not direct.blocked(): return "直连 · 请先手动传话"
		if not blocked() and direct.letters_only(): return "云端传话余%d次 · 本地行动"%direct.left_calls()
		if direct.hint()!="": return "规则 · "+direct.hint()
		return "模型直连 · "+model_name.left(20)
	var wait=rate_left()
	if mode=="cloud" and quota_calls==0: return "本地规则 · 网关额度已用完"
	if mode!="" and wait>0: return "模型限流 %d秒"%ceili(wait/1000.0)
	if mode!="" and source=="fallback" and failure==CAUSES.upstream_rate: return "限流结束，可重试"
	match source:
		"checking": return "正在验证网关"
		"mock": return "模拟 Mock"
		"configured": return origin_label()+"已配置 · 未调用"
		"cloud": return "真实"+origin_label()
		"fallback": return "规则 · "+failure
	return "本地规则"

func ready_for_plan():
	if direct!=null and direct.manual_first: return false
	return pending.is_empty() and not mode.is_empty() and not blocked() and Time.get_ticks_msec()>=next_auto

func party_busy():
	return flights().any(func(q):return q.context.trigger!="journey" or (q.actor_id=="xia" and q.context.get("kind","")=="chat"))

func plan_label():
	if mode=="" and failure=="额度用尽": return "本地规则 · "+model_name.left(23)+handshake_quota
	if mode=="": return "填域名和令牌，或在下栏粘贴连接码"
	var scope="%d 人交谈与规划"%roster.size() if supports_dialog else "%d 人规划"%roster.size() if supports_plans else "仅夏芒"
	var provider="模拟 Mock" if mode=="mock" else model_name
	return scope+(" · "+provider.left(23) if provider!="" else "")+handshake_quota

func invalidate(reason="cancelled"):
	if pool!=null: pool.reset(reason)
	cancel_current(reason)

func cancel_current(reason):
	var abandoned=pending
	if not abandoned.is_empty(): note_result(abandoned,reason)
	clear_channel(reason)
	if not abandoned.is_empty() and abandoned.context.trigger=="journey":
		plan_resolved.emit(abandoned.actor_id,abandoned.context.get("kind","plan"),false)

func clear_channel(reason="cancelled"):
	if direct!=null and direct.recovering: offline("恢复已取消")
	if direct!=null: direct.cancel(pending.get("request_id",nonce),reason)
	epoch=Crypto.new().generate_random_bytes(10).hex_encode()
	if is_instance_valid(http):
		http.cancel_request()
		http.queue_free()
	http=null
	if not nonce.is_empty():
		nonce=""
		if is_instance_valid(check):
			check.cancel_request()
			check.queue_free()
		check=null
		direct=null
		offline("验证已取消")
	pending={}
	candidate=null
	origin_id=0

func offline(reason):
	mode=""
	supports_plans=false
	supports_dialog=false
	if reason!="额度用尽": model_name=""
	source="fallback"
	failure=reason

func legal_endpoint(endpoint):
	var validator=RegEx.new()
	validator.compile("^https://[A-Za-z0-9][A-Za-z0-9.-]*(?::([0-9]{1,5}))?(?:/[A-Za-z0-9_.~-]+)*$|^http://127\\.0\\.0\\.1:([0-9]{1,5})$")
	var result=validator.search(endpoint)
	if result==null or "\n" in endpoint or "\r" in endpoint: return false
	for i in [1,2]:
		var p=result.get_string(i)
		if p!="" and (int(p)<1 or int(p)>65535): return false
	return true

const USB_ENDPOINT="https://127.0.0.1:18156"
var session_ca=null
var quota_calls=-1
var quota_revision=-1

static func local_gateway(endpoint):
	if not endpoint.begins_with("https://") or not endpoint.ends_with(":18157"): return false
	var host=endpoint.trim_prefix("https://").trim_suffix(":18157")
	if not host.is_valid_ip_address() or ":" in host: return false
	var octets=host.split(".")
	if octets.size()!=4: return false
	for octet in octets:
		if str(int(octet))!=octet: return false
	return host.begins_with("10.") or host.begins_with("192.168.") or (octets[0]=="172" and int(octets[1])>=16 and int(octets[1])<=31)

func meter(headers):
	if mode!="cloud": return
	var revision=-1
	for line in headers:
		if line.to_lower().begins_with("x-mountain-revision:"):
			var value=line.get_slice(":",1).strip_edges()
			if not value.is_valid_int() or int(value)<0 or int(value)>2000000: return
			revision=int(value)
	for line in headers:
		if not line.to_lower().begins_with("x-mountain-left:"): continue
		var pair=line.get_slice(":",1).strip_edges().split("/")
		if pair.size()!=2 or not pair[0].is_valid_int() or not pair[1].is_valid_int(): continue
		var left=int(pair[0])
		if left<0 or left>1000000 or int(pair[1])<0 or int(pair[1])>1000000000: continue
		for lane in [self,peer]:
			if lane==null or revision<lane.quota_revision: continue
			if lane.quota_calls<0 or left<lane.quota_calls or (left==lane.quota_calls and revision>lane.quota_revision):
				lane.quota_revision=revision
				lane.quota_calls=left
				lane.handshake_quota=" · 余 %d 次 / $%.4f"%[left,int(pair[1])/1000000.0]


func configure(endpoint,key,ca=null):
	endpoint=endpoint.strip_edges()
	key=key.strip_edges()
	# A pairing code is a domain and a game token separated by whitespace.
	# Never put a token in a URL, query string, deep link or player snapshot.
	if endpoint=="" and key!="":
		var fields=key.replace("\t"," ").replace("\n"," ").split(" ",false)
		if fields.size()!=2: return false
		endpoint=fields[0]
		key=fields[1]
	elif endpoint!="" and key=="":
		var fields=endpoint.replace("\t"," ").replace("\n"," ").split(" ",false)
		if fields.size()!=2: return false
		endpoint=fields[0]
		key=fields[1]
	endpoint=endpoint.strip_edges().trim_suffix("/")
	if endpoint!="" and not "://" in endpoint and "." in endpoint.get_slice("/",0):
		endpoint="https://"+endpoint
	if endpoint.ends_with("/v1/plan"): endpoint=endpoint.trim_suffix("/v1/plan")
	elif endpoint.ends_with("/v1/status"): endpoint=endpoint.trim_suffix("/v1/status")
	elif endpoint.ends_with("/v1"): endpoint=endpoint.trim_suffix("/v1")
	if endpoint!="":
		if not legal_endpoint(endpoint) or key=="" or key.length()>256 or key.to_lower().begins_with("sk-"): return false
		for c in key.to_utf32_buffer().to_int32_array():
			if c<33 or c>126: return false
	if ca!=null and ((endpoint!=USB_ENDPOINT and not local_gateway(endpoint)) or not ca is X509Certificate): return false
	invalidate()
	direct=null
	session_ca=ca
	handshake_quota=""
	quota_calls=-1
	quota_revision=-1
	outcomes.clear()
	trouble=0
	# A mode change or quick reconnect must not reset either lane's 429.
	url=endpoint
	token=key if url!="" else ""
	mode=""
	supports_plans=false
	supports_dialog=false
	model_name=""
	failure=""
	last_receipt={}
	last_action=""
	last_actor=""
	last_kind=""
	last_say=""
	last_request_id=""
	next_auto=0
	if url=="":
		source="local"
		return true
	source="checking"
	nonce=Crypto.new().generate_random_bytes(12).hex_encode()
	check=make_http(4.5)
	check.request_completed.connect(connected.bind(nonce))
	var err=check.request(url+"/v1/status",["Authorization: Bearer "+token,"X-Mountain-Nonce: "+nonce])
	if err!=OK: connected(-1,0,[],PackedByteArray(),nonce)
	return true

func make_http(timeout):
	var h=HTTPRequest.new()
	add_child(h)
	h.timeout=timeout
	if session_ca!=null and (url==USB_ENDPOINT or local_gateway(url)):
		h.set_tls_options(TLSOptions.client(session_ca,"localhost"))
	h.max_redirects=0
	h.body_size_limit=8192
	h.process_mode=Node.PROCESS_MODE_ALWAYS
	return h

func decoded(result,status,body):
	if result==HTTPRequest.RESULT_SUCCESS and status==200:
		var parser=JSON.new()
		if parser.parse(body.get_string_from_utf8())==OK and parser.data is Dictionary:
			return parser.data
	return {}

func connected(result,status,_headers,body,sent):
	if nonce=="" or sent!=nonce: return
	nonce=""
	check.queue_free()
	check=null
	var info=decoded(result,status,body)
	if status==401 or status==403: return offline("令牌无效")
	if status!=200: return offline("网关不可用")
	if not typeof(info.get("protocol")) in [TYPE_FLOAT,TYPE_INT] or info.protocol!=2:
		return offline("请更新网关")
	if not info.get("nonce") is String or info.nonce!=sent or not info.get("mode") in ["mock","cloud"]:
		return offline("验证失败")
	if not info.get("actions") is Array or not ACTIONS.all(func(a):return a in info.actions):
		return offline("网关缺少行动")
	roster=info.journey if info.get("journey") is Array else []
	supports_plans=preload("res://registry.gd").LEGACY.all(func(id):return id in roster)
	supports_dialog=supports_plans and info.get("journey_kinds") is Array and ["plan","field","chat"].all(func(k):return k in info.journey_kinds)
	if info.get("model") is String:
		var identifier=RegEx.new()
		identifier.compile("^[A-Za-z0-9_./:@+-]{1,96}$")
		if identifier.search(info.model) and not info.model.begins_with("sk-"):
			model_name=info.model
	if info.mode=="cloud" and model_name.to_upper().begins_with("MLX-"):
		return offline("旧本机模型已停用，请连接云端网关")
	var quota=info.get("quota")
	if info.mode=="cloud" and quota is Dictionary and typeof(quota.get("calls")) in [TYPE_FLOAT,TYPE_INT] and typeof(quota.get("micro_usd")) in [TYPE_FLOAT,TYPE_INT]:
		quota_calls=int(quota.calls)
		handshake_quota=" · 连接时余 %d 次 / $%.4f"%[quota.calls,quota.micro_usd/1000000.0]
	supports_goals=info.get("goals54",false)==true and info.mode=="cloud"
	supports_agents=info.get("agent53",false)==true and info.mode=="cloud"
	mode=info.mode
	source="mock" if mode=="mock" else "configured"

const Facts58=preload("res://facts58.gd")

func wrong_place(g,line,answer):
	return Facts58.wrong_place(g,line,answer)

func scene_facts(g,id,question="",thread=[]):
	var scene=g.wild.conversation(g,id)
	var reports=g.voyages.dispatch(g,id)
	if reports: scene["实地调查"]=reports
	var road=g.currents.road
	scene["表达习惯"]=road.VOICE.get(id,"按自己的性格说话")+" 不要照念习惯。"
	scene["近期身手"]=road.TRAIN.get(road.style(g.s,id),"尚未定型")
	# A second imprint requires seeing the first. Recover both from the saved rank.
	var sites=[]
	for key in g.s.wild.notes.get(id,{}):
		for rank in g.s.wild.notes[id][key]:
			sites.append("亲见"+g.wild.SITE[key][rank])
	for fact in scene["个人线索"]:
		if fact not in sites: sites.append(fact)
	scene["个人线索"]=sites
	scene["同路亲历"]=g.s.folk[id].mem.filter(func(e):return e.key in ["field56","inquiry","venture58","experiment59"] and Facts58.with_player(e)).slice(-3).map(func(e):return e.result)
	# A public notice is not proof of participation. Use the archived
	# outcome even after the short personal journal has rotated.
	for row in g.s.currents.book.slice(-36):
		if row.get("player",false) and id in row.get("actors",[]) and row.text not in scene["同路亲历"]:
			scene["同路亲历"].append(row.text)
	scene["同路亲历"]=scene["同路亲历"].slice(-4)
	if question!="": scene["刚说过"]=thread.slice(-3).map(func(e):return e["答复"].left(48))
	scene["对旅人信任"]=g.guild.Memory.trust(g.s,id)
	var lens=Facts58.topics(g,id,question,thread)
	if lens:
		scene["核对依据"]=lens
		if lens.has("本次只问此地"):
			var place=lens["本次只问此地"]
			scene["本次只问此地"]=place
			scene["个人线索"]=place["亲眼所见"].map(func(v):return "亲见"+v)
			scene["同路亲历"]=place.get("同路亲历",[])
	return scene

func scene_changed(g,id,prior,line="",thread=[]):
	var fresh=scene_facts(g,id,line,thread)
	for key in ["近期身手","人在","周围","同行","同行调查","同路亲历","个人线索","对旅人信任","会用"]:
		if fresh.get(key)!=prior.get(key): return true
	return line!="" and fresh.get("核对依据")!=prior.get("核对依据")

# Offer short, executable examples instead of a list of final tools that
# omits prerequisites. These are prompt hints only. The model still chooses
# the goal and steps, and the full proposal is revalidated on receipt.
func shore_examples(g,id,state):
	var examples={}
	var stage=state.stage
	var ongoing=stage.state in g.Agent.Goals.OPEN
	var effects=preload("res://direct_prompt.gd").EFFECTS
	var tools=state.tools
	var clues=state["拓印"]
	var study=[]
	for tool in g.Agent.CLUES:
		if clues.size()+study.size()>=2: break
		if tool in tools and g.Agent.CLUES[tool] not in clues: study.append(tool)
	for metric in state.metrics:
		var keep=ongoing and metric==stage.metric
		if not keep and not state.caps.has(metric): continue
		var contract={"metric":metric,"amount":stage.amount if keep else 1,
			"decision":"continue" if keep else "revise" if ongoing else "start","reason":"核对可行性"}
		var routes=[]
		for action in effects.get(metric,[]):
			if action not in tools: continue
			var prefixes=[[]]
			if action=="sell" and state["随身盐"]==0: prefixes=[["salt"]]
			elif action=="feed" and state["盐贝"]==0: prefixes=[["labor"],["sell"],["salt","sell"]]
			elif action in ["study","practice"]: prefixes=[study]
			for prefix in prefixes:
				for prep in [[],["rest"]]:
					var steps=prep+prefix+[action]
					if not steps.all(func(k):return k in tools): continue
					if not g.Agent.Goals.admissible(contract,stage,state.metrics,steps): continue
					if not g.Agent.feasible(g,id,steps) or not g.Social.reaches(g,id,contract,steps): continue
					routes.append(steps)
					break
				if routes and routes.back().back()==action: break
		if routes: examples[metric]=routes
	return examples

func request_plan(id,g,message="",kind="plan"):
	message=message.strip_edges()
	if message!="": kind="chat"
	if not supports_plans or mode=="" or (roster and id not in roster) or not CAST.has(id) or kind not in ["plan","field","chat"]: return false
	if kind!="plan" and not supports_dialog: return false
	if kind=="chat":
		if message=="" or message.length()>512 or "sk-" in message.to_lower() or (token!="" and token in message) or (direct!=null and direct.config.get("key","") in message): return false
		# Explicit input can take priority over an automatic request, never a conversation.
		if not pending.is_empty() and (pending.context.trigger=="chat" or pending.context.get("kind")=="chat"): return false
	elif not ready_for_plan():
		return false
	var data=g.plan_context(id,kind,message)
	if supports_agents and g.s.has("folk"): data=g.Agent.context(g,id,kind,data,supports_goals)
	if data.is_empty() or data.options.is_empty() or data.options.has("decline") or data.name!=CAST[id]: return false
	# Avoid buying a plan against the outgoing shift. A subsequent scan uses
	# fresh facts if still eligible. Dialogue and invitations are never held.
	if kind=="field" and mode=="cloud" and data.status.get("agent53",false) and data.status.get("shore",false):
		if minf(g.s.sea.shift,g.s.folk[id].at)<=g.s.clock+SHIFT_MARGIN: return false
		if data.status.get("agent54",false) and data.status.has("caps"):
			var routes=shore_examples(g,id,data.status)
			# Open goals can still be put on hold or abandoned.
			if not routes and data.status.stage.state not in g.Agent.Goals.OPEN: return false
			data.status["路线示例"]=routes
	if supports_goals and g.s.has("annals"):
		data.goal=g.s.annals.people[id].purpose
		if not data.status.has("horizon") and not data.status.has("social55"): data.status.social55=g.Social.context(g,id,message)
	if data.status.has("conversation"):
		var origin=origin_label()
		data.status.conversation=data.status.conversation.filter(func(row):return row.get("来源","")==origin)
	preload("res://voice511.gd").describe(g,id,data,kind)
	if data.options.has("talk")!=(kind=="chat"): return false
	if g.s.has("sea") and (g.council.important(g,id) or (kind=="chat" and g.s.sea.headline!="" and ("海" in message or "船" in message or "盐" in message))):
		data.status["潮绫传闻"]=g.s.sea.headline.left(52)
	var context={"name":data.name,"traits":data.traits,"goal":data.goal,"status":data.status,
		"memories":data.memories.slice(0,8),"options":data.options,
		"allowed":data.options.keys()+["decline"],"trigger":"journey","protocol":2}
	if supports_dialog: context.kind=kind
	if kind=="chat":
		context.message=message
		if supports_goals and g.s.has("wild"):
			context.status["同行现场"]=scene_facts(g,id,message,context.status.get("conversation",[]))
	return dispatch(g,id,str(data.revision),int(data.revision),context)

func companion_memories(g,message,sensed):
	# Reserve places for older matching facts as well as the latest two observations.
	var recent=[]
	var selected=[]
	var topics=[]
	for term in ["署名","约定","撤","救","山泉","铜管","绞盘","种园","水尺","兽王","霜晶","采集","干粮"]:
		if term in message or term in sensed.goal: topics.append(term)
	if g.s.conflict!="": topics.append("署名")
	if g.s.retreat_dispute: topics.append("撤")
	for i in range(g.s.events.size()-1,-1,-1):
		var event=g.s.events[i]
		if not event.xia: continue
		if recent.size()<2: recent.append(event.text)
		elif topics.any(func(term): return term in event.text): selected.append(event.text)
		if selected.size()==3: break
	var facts=recent+selected
	facts.reverse()
	return facts

func request(g,message,automatic=false):
	if not g.s.joined or g.s.x.hp<=0: return false
	if automatic and g.s.has("folk") and g.council.blocked(g,"xia"): return false
	if not automatic and token!="" and token in message: return false
	if automatic and (not pending.is_empty() or not ready_for_plan()): return false
	if mode=="":
		if not automatic:
			reply.emit("基础对话 · "+g.local_answer(message))
		return false
	if pool!=null and (blocked() or not pending.is_empty() or pool.active(self,"xia") or pool.queued("xia")):
		if not automatic: reply.emit("未发出 · "+(status_text() if rate_left()>0 else "还有协商在等候"))
		return false
	var s=g.s
	var sensed=g.perception().duplicate(true)
	var context={"message":message.left(512),"goal":sensed.get("goal","查清山泉减水，验证后署名"),"memories":companion_memories(g,message,sensed),
		"agreement":s.pledge+"，低于%d提醒撤退"%s.limit,"status":{"area":g.map.area(s.x.pos),"hp":s.x.hp,
		"trust":s.trust,"conflict":s.conflict,"mode":s.mode},"allowed":g.allowed().duplicate(),
		"trigger":"event" if automatic else "chat","protocol":2,"perception":sensed}
	return dispatch(g,"xia",str(s.plan),s.events.size(),context)

func dispatch(g,id,plan,version,context):
	if blocked(): return false
	if direct!=null and direct.manual_first:
		if context.trigger!="chat" and context.get("kind")!="chat": return false
		if not pending.is_empty() or (peer!=null and not peer.pending.is_empty()): return false
	# Standalone legacy clients can supersede an automatic request. Pooled
	# requests must never replace another actor or overlap their other lane.
	if peer!=null and (not pending.is_empty() or peer.pending.get("actor_id","")==id): return false
	cancel_current("replaced")
	server_reason=""
	chat_serial=g.s.folk[id].get("dialog_version",0) if context.get("kind","")=="chat" and g.s.has("folk") else -1
	started=Time.get_ticks_msec()
	if context.trigger!="chat" and context.get("kind")!="chat": next_auto=Time.get_ticks_msec()+EVENT_COOLDOWN
	# Bound slow decisions. Tactical choices have the shortest useful life.
	var ttl=8
	if context.trigger=="journey" and mode=="cloud": ttl=6 if context.get("kind")=="field" else 9
	pending={"world_id":g.s.world,"actor_id":id,"request_id":Crypto.new().generate_random_bytes(12).hex_encode(),
		"plan_id":plan,"save_epoch":epoch,"version":version,"ttl":ttl,"context":context.duplicate(true)}
	origin_id=g.get_instance_id()
	deadline=started+ttl*1000
	code=0
	transport_result=-1
	provider_http=0
	validation_detail=""
	http=make_http(ttl-HTTP_GRACE_MS/1000.0)
	if direct!=null:
		var why=direct.send(self)
		if why!="":
			server_reason=why
			candidate={}
		return true
	http.request_completed.connect(receive.bind(pending.request_id))
	var err=http.request(url+"/v1/plan",["Authorization: Bearer "+token,"Content-Type: application/json"],HTTPClient.METHOD_POST,JSON.stringify(pending))
	if err!=OK: candidate={}
	return true

func receive(result,status,_headers,body,rid):
	if pending.get("request_id")!=rid or candidate!=null: return
	transport_result=result
	for header in _headers:
		if header.to_lower().begins_with("x-mountain-upstream:"):
			var value=header.get_slice(":",1).strip_edges()
			if value.length()==3 and value.is_valid_int() and int(value)>=100 and int(value)<=599: provider_http=int(value)
	if result==HTTPRequest.RESULT_TIMEOUT or (status==200 and Time.get_ticks_msec()>=deadline-HTTP_GRACE_MS):
		code=0
		server_reason="timeout"
		candidate={}
		return
	meter(_headers)
	code=status
	if status!=200:
		var parsed=decoded(result,200,body)
		var why=parsed.get("code","")
		if why is String and why in ["auth","busy","duplicate","too_large","bad_request","quota","ledger","expired","upstream_timeout","upstream_auth","upstream_rate","upstream_http","upstream_network","bad_usage","bad_response","model_truncated","model_format","model_action","model_text"]:
			server_reason=why
		if status in [401,403]: server_reason="auth"
		if status==429 and server_reason!="upstream_rate": server_reason="quota"
		if server_reason=="upstream_rate": limit_rate(_headers)
	candidate=decoded(result,status,body)

func valid_receipt(receipt):
	if not receipt is Dictionary or receipt.size()!=7: return false
	if not receipt.get("request_id") is String or receipt.request_id!=pending.request_id: return false
	if not receipt.get("model") is String or receipt.model.strip_edges()=="": return false
	if mode=="cloud" and model_name!="" and receipt.model!=model_name: return false
	for k in ["prompt","completion","cached","reasoning","charge_nusd"]:
		if not typeof(receipt.get(k)) in [TYPE_FLOAT,TYPE_INT]: return false
		if receipt[k]<0 or receipt[k]!=floor(receipt[k]): return false
	return receipt.prompt>0 and receipt.completion>0 and receipt.cached<=receipt.prompt and receipt.reasoning<=receipt.completion and receipt.charge_nusd>0

func safe_line(line):
	return preload("res://direct_prompt.gd").safe_line(line)

func valid(g,r):
	return invalid_reason(g,r)==""

# A conversation can span a walk or a completed job. Compare only what the
# question and answer refer to, independently of the current route revision.
const TOPICS={
	"food":["口粮","行粮","干粮","粮食","吃的","物资","库存"],
	"coins":["铜钱","钱币","盘缠","库存"],
	"inventory":["背包","行囊","物资","库存","随身","包里","身上有"],
	"gear":["工具","装备","带着","拿着","手上"],
	"bonds":["关系","信任","好感","交情"],
	"last_team":["结伴","同行","同伴","搭伙","组队","队友"],
	"checked_sites":["去过","调查过","查过","听说","亲眼","知晓","见闻"],
	"place":["在哪","位置","身处"],
}

func facts_changed(g,prior,live,text):
	var c=g.council
	if prior.get("shipment")!=live.get("shipment"): return true
	if prior.get("motive")!=live.get("motive") and c.mentions(text,["志向","目标","心念","打算","计划","生涯","职业","长期","传闻","听说","发现","遗物","归灯台","逆水镜","风弦树","合唱席"]): return true
	if prior.get("career")!=live.get("career") and c.mentions(text,["志向","生涯","职业","长期","商贸","冒险","研究"]): return true
	if prior.get("society")!=live.get("society") and c.mentions(text,["货运","运单","行会","佣金","运费","交货"]): return true
	if c.mentions(text,["队友","师徒","领队","结伴","团队","队长","合作","竞争","传授","同行"]):
		for field in ["team_history","company","relationships"]:
			if prior.get(field)!=live.get(field): return true
	if prior.get("last_trade")!=live.get("last_trade") or prior.get("exchange")!=live.get("exchange"): return true
	for key in TOPICS:
		if prior[key]!=live[key] and c.mentions(text,TOPICS[key]): return true
	if prior.inventory!=live.inventory and c.mentions(text,prior.inventory.keys()+live.inventory.keys()): return true
	if prior.gear!=live.gear and c.mentions(text,[prior.gear,live.gear]): return true
	var a=prior.growth
	var b=live.growth
	if a==b: return false
	if a["灯铢"]!=b["灯铢"] and c.mentions(text,["灯铢","钱","盘缠"]): return true
	if a["法术"]!=b["法术"] or a["笔记"]!=b["笔记"]:
		if c.mentions(text,["魔法","法术","法书","技能","进阶","笔记","掌握","学会","会用","练习","熟练","教我"]+g.study.NAMES.values()+g.study.FORMS.values()): return true
	for key in ["武器","护甲","饰品","备用装备"]:
		if a[key]!=b[key] and c.mentions(text,["装备","穿","佩戴","武器","护甲","饰品","备用"]+g.study.GEAR.values()): return true
	return false

func contradicts(g,status,question,line):
	# Deliberately narrow checks for explicit present-tense statements.
	# Never use a fragment of a question, a plan or a recollection as proof.
	if line.contains("？") or line.contains("?"): return false
	if g.council.mentions(question,["上次","当时","以前","那次","之前","过去"]) and not g.council.mentions(line,["现在","当前","眼下","目前"]): return false
	if status.actual_partner!="无" and g.council.mentions(line,["我现在独行","我现在没有同伴","我目前独自一人"]): return true
	if status.last_team!="无结伴记录" and g.council.mentions(line,["我从没组过队","我从未结伴","我一直独自过西桥"]): return true
	var rx=RegEx.new()
	rx.compile("^(?:我)?(?:现在|目前|眼下|此刻|正)?(?:与|跟|和)(夏芒|弥朔|石遥|乌澈|陶茵|岚铎|铃禾|旅人|你)(?:一起走|同行|结伴|组队)(?:呢|中)?[，。！]?$")
	var pair=rx.search(line)
	if pair:
		var name_=pair.get_string(1)
		return ("旅人" if name_=="你" else name_) not in status.actual_partner.split("、")
	rx.compile("^我(?:现在|目前|眼下|手上|手里|身上)?(?:还|只)?(?:有|剩下?|带着)([0-9]+|[零一二两三四五六七八九十])份(?:干粮|口粮|行粮)(?:[，。！]|$)")
	var count=rx.search(line.replace(" ",""))
	if count:
		var value=count.get_string(1).replace("两","二")
		return status.food!=(int(value) if value.is_valid_int() else "零一二三四五六七八九十".find(value))
	for skill in g.study.NAMES.values():
		if skill in status.growth["法术"]: continue
		for prefix in ["我会","我掌握了","我能施展"]:
			if line.begins_with(prefix+skill): return true
	for item in g.study.GEAR:
		var title=g.study.GEAR[item]
		if not line.begins_with("我现在穿戴的是"+title) and not line.begins_with("我装备着"+title): continue
		var slot={"weapon":"武器","armor":"护甲","charm":"饰品"}[g.study.SLOT[item]]
		return title!=status.growth[slot]
	return false

func same_world(g):
	return g.s.world==pending.world_id and (origin_id==0 or origin_id==g.get_instance_id())

# Re-evaluate the tools actually requested. A change of candidate partner
# matters for collaboration and named motives, never for a solo salt sale.
func same_program_facts(prior,live,r):
	for k in ["人生志向","方向","承诺记录","尚未解决","上一次转折","实地见闻"]:
		if live.get("social55",{}).get(k)!=prior.get("social55",{}).get(k): return false
	var contract=r.get("contract",{})
	var stated=r.say+contract.get("reason","")
	var solo=contract.get("metric","") in ["cash","sale","tide","practice","field"] and not "consult" in r.steps and r.steps.size()>0
	if solo and (["合校","邀请","同伴","共勘","一起"]+CAST.values()).any(func(word):return word in stated): solo=false
	for key in ["caps","metrics","tools"]:
		var before=prior.get(key,{}).duplicate()
		var after=live.get(key,{}).duplicate()
		if solo:
			before.erase("consult" if key=="tools" else "pact")
			after.erase("consult" if key=="tools" else "pact")
		if before!=after: return false
	if not solo and live.get("共勘对象")!=prior.get("共勘对象"): return false
	for field in ["退潮熟练度","stage","船社会费","搬货轮休","version","盐栈库存","缺粮户","盐贝","体力","随身盐","法术","拓印","生命","关系","所在","行粮","铜钱","周转金","天气"]:
		if live.get(field)!=prior.get(field): return false
	return true

func invalid_action(cause):
	validation_detail=cause
	return "invalid_action"

func invalid_reason(g,r):
	validation_detail=""
	if pending.is_empty() or Time.get_ticks_msec()>=deadline: return "expired"
	if not r is Dictionary: return "bad_envelope"
	if not same_world(g) or epoch!=pending.save_epoch: return "world_changed"
	for k in pending:
		if k=="context": continue
		if k in ["ttl","version"]:
			if not typeof(r.get(k)) in [TYPE_FLOAT,TYPE_INT]: return "bad_envelope"
		elif not r.get(k) is String: return "bad_envelope"
		if r[k]!=pending[k]: return "bad_envelope"
	if not r.get("source") is String or r.source!=mode or not mode in ["mock","cloud"]: return "bad_source"
	if mode=="mock" and r.size()!=10: return "bad_envelope"
	var program=pending.context.get("status",{}).get("agent53",false) and r.get("action")=="compose"
	var enhanced=program and pending.context.status.get("agent54",false)
	if program:
		if mode!="cloud" or not r.get("steps") is Array or (not enhanced and not r.steps) or r.steps.size()>5: return "invalid_action"
		if enhanced:
			var state=pending.context.status
			if not g.Agent.Goals.admissible(r.get("contract"),state.stage,state.metrics,r.steps): return invalid_action("protocol")
			var why=r.contract.reason
			if not safe_line(why) or "sk-" in why.to_lower() or (token.length()>=8 and token in why): return "invalid_text"
		for k in r.steps:
			if not k is String or not k in pending.context.status.tools or r.steps.count(k)!=1: return invalid_action("protocol")
	if mode=="cloud" and (r.size()!=(13 if enhanced else 12 if program else 11) or not valid_receipt(r.get("receipt"))): return "bad_receipt"
	if not r.get("action") is String or r.action not in pending.context.allowed: return "invalid_action"
	if not r.get("say") is String or not safe_line(r.say) or "sk-" in r.say.to_lower() or (token.length()>=8 and token in r.say): return "invalid_text"
	if pending.context.trigger=="journey":
		var who=pending.actor_id
		var kind=pending.context.get("kind","plan")
		var live=g.plan_context(who,kind,pending.context.get("message",""))
		if pending.context.status.get("agent53",false):
			live=g.Agent.context(g,who,kind,live,pending.context.status.get("agent54",false))
			if not live.get("status",{}).get("agent53",false) or live.revision!=pending.version: return "plan_changed"
			if not same_program_facts(pending.context.status,live.status,r): return "facts_changed"
			if enhanced and r.steps and live.status.has("caps"):
				var c=r.contract
				if c.decision in ["start","revise"] and c.amount>live.status.caps.get(c.metric,0): return invalid_action("unreachable")
				if not g.Social.reaches(g,who,c,r.steps):
					if c.metric=="cash" and ("sell" in r.steps or "labor" in r.steps): return invalid_action("unreachable")
					return invalid_action("goal_step_mismatch")
			if program and r.steps and g.s.folk[who].has("shore") and not g.Agent.feasible(g,who,r.steps):
				if "consult" in r.steps and r.steps.back()!="consult": return invalid_action("goal_step_mismatch")
				return invalid_action("insufficient_resources")
		if live.is_empty() or live.name!=pending.context.name: return "action_changed"
		# Ordinary speech has no authority over the route. The same conversation
		# can survive a task completing, but never a newer reply or another world.
		var prior=pending.context.status
		if kind=="chat" and prior.has("同行现场"):
			var line=pending.context.message
			var thread=prior.get("conversation",[])
			if scene_changed(g,who,prior["同行现场"],line,thread): return "facts_changed"
			if Facts58.false_history(g,who,line,r.say,thread) or Facts58.false_stock(g,who,line,r.say): return "fact_conflict"
		if prior.get("shore",false)!=live.status.get("shore",false): return "action_changed"
		if prior.get("shore",false):
			for k in ["同伴提议","与旅人结伴","随身盐","灯铢","食物","旅人已查书房","船员信已寄","同行目的地","已掌握的线索"]:
				if live.status.get(k)!=prior.get(k): return "facts_changed"
			if r.action=="sail_with" and not g.council.Intents.invited(pending.context.message): return "invalid_action"
			if r.action=="ration" and pending.context.message.strip_edges() not in ["买一份行粮","我想买一份行粮","一灯铢买一份行粮"]: return "invalid_action"
		# A strategic decision cannot fall through to an unrelated field
		# refusal or apply to a new career cycle after a delayed response.
		if prior.has("异象调查") or live.status.has("异象调查"):
			if kind!="field" or not live.status.has("异象调查") or not prior.has("异象调查"): return "action_changed"
			# Only an invitation depends on the traveller's changing area.
			var old_case=prior["异象调查"].duplicate()
			var now_case=live.status["异象调查"].duplicate()
			if r.action in ["solo_test","solo_trace","solo_ward"] and "旅人" not in r.say:
				for details in [old_case,now_case]:
					if details.has("旅人"):
						details["旅人"]=details["旅人"].trim_prefix(details["旅人"].get_slice(" · ",0))
			if old_case!=now_case: return "facts_changed"
			for key in ["food","life","实际搭档","提议中"]:
				if prior.get(key)!=live.status.get(key): return "facts_changed"
			if not g.currents.consistent(g,who,r.action,r.say): return "fact_conflict"
		if prior.has("inquiry") or live.status.has("inquiry"):
			if kind!="field" or not prior.has("inquiry") or not live.status.has("inquiry"): return "action_changed"
			for key in ["inquiry","life","food","with_player"]:
				if live.status.get(key)!=prior.get(key): return "facts_changed"
			if prior.inquiry.has("个人调查"):
				if pending.context.options!=live.options: return "action_changed"
				if not g.voyages.valid_speech(g,who,r.action,r.say): return "fact_conflict"
			elif not g.wild.inquiry.consistent(g,who,r.action,r.say): return "fact_conflict"
		if prior.has("horizon") or live.status.has("horizon"):
			if kind!="field" or not prior.has("horizon") or not live.status.has("horizon"): return "action_changed"
			for key in ["horizon","life","growth","food","coins","society"]:
				if live.status.get(key)!=prior.get(key): return "facts_changed"
			if live.options!=pending.context.options: return "action_changed"
		if prior.has("negotiation") or live.status.has("negotiation"):
			# Bind even a decline to both people, incident, split, original words and assets.
			for key in ["negotiation","life","growth","coins","food"]:
				if live.status.get(key)!=prior.get(key): return "facts_changed"
		if live.status.get("actual_partner","")!=prior.get("actual_partner",""): return "plan_changed"
		if (live.status.get("life",1)<=0)!=(prior.get("life",1)<=0): return "plan_changed"
		if chat_serial>=0 and g.s.folk[who].dialog_version!=chat_serial: return "plan_changed"
		if kind=="chat" and r.action=="talk" and prior.has("growth"):
			if facts_changed(g,prior,live.status,pending.context.message+r.say): return "facts_changed"
			if contradicts(g,live.status,pending.context.message,r.say): return "fact_conflict"
		if not (kind=="chat" and r.action=="talk" and chat_serial>=0):
			if live.revision!=pending.version: return "plan_changed"
			if live.status.get("destination","")!=prior.get("destination",""): return "plan_changed"
			if live.status.get("route",[]).slice(0,1)!=prior.get("route",[]).slice(0,1): return "plan_changed"
		if r.action=="decline":
			if g.s.has("folk") and g.council.blocked(g,who): return "refused"
			return ""
		if not live.options.has(r.action) or live.options[r.action]!=pending.context.options[r.action]: return "action_changed"
		if r.action.begins_with("invite_") or r.action=="meet_up":
			if live.status.traveller.task!=pending.context.status.traveller.task: return "action_changed"
		if r.action in ["screen","break"] and live.status.get("engagement",{}).get("enemy","")!=prior.get("engagement",{}).get("enemy",""): return "action_changed"
		return ""
	if not g.s.joined or g.s.x.hp<=0 or str(g.s.plan)!=pending.plan_id: return "plan_changed"
	if g.s.events.size()!=pending.version and g.s.events.slice(pending.version).any(func(e):return e.xia):
		return "plan_changed"
	if not r.action in ACTIONS or not r.action in g.allowed(): return "action_changed"
	if r.action in TARGETED:
		var key=r.action+"_target"
		var target=pending.context.perception.get(key,"")
		if not target is String or target=="" or g.perception().get(key)!=target: return "action_changed"
	return ""

func poll(g):
	if get_tree().paused or pending.is_empty(): return
	if not same_world(g):
		# Do not deliver even a failure or a release signal to the new council.
		note_result(pending,"world_changed")
		clear_channel()
		return "world_changed"
	if candidate==null and Time.get_ticks_msec()<deadline-HTTP_GRACE_MS: return
	var journey=pending.context.trigger=="journey"
	var kind=pending.context.get("kind","plan") if journey else pending.context.trigger
	var automatic=kind!="chat"
	var actor=pending.actor_id
	var question=pending.context.get("message","")
	var rid=pending.request_id
	var r=candidate
	var q=pending
	var reason=""
	if (code!=200 or server_reason!="") and (not candidate is Dictionary or candidate.is_empty()):
		reason=server_reason if server_reason!="" else {0:"timeout" if candidate==null else "network",401:"auth",403:"auth",429:"quota",504:"upstream_timeout"}.get(code,"gateway")
	else: reason=invalid_reason(g,r)
	var accept=reason==""
	clear_channel(reason)
	if accept and journey:
		if r.action=="compose" and q.context.status.get("agent53",false):
			accept=g.Agent.begin(g,actor,r.say,r.steps,origin_label(),r.get("contract",{}))
		else: accept=g.accept_plan(actor,r.action,r.say,origin_label(),kind)
		if not accept:
			reason="save_failed" if g.s.has("folk") and g.vault.failed else "commit_failed"
	if accept and not journey and r.action!="decline" and not g.order(r.action):
		accept=false
		reason="commit_failed"
	note_result(q,"ok" if accept else reason)
	if accept and journey:
		# Only the validated option id. Never copy free text or model payloads.
		outcomes.back()["choice"]=r.action if r.action=="decline" or q.context.get("allowed",[]).has(r.action) else "compose"
	if accept:
		if direct!=null: direct.accepted(kind)
		trouble=0
		if automatic and not journey: next_auto=Time.get_ticks_msec()+EVENT_COOLDOWN
		source=r.source
		failure=""
		last_actor=actor
		last_action=r.action
		last_say=r.say
		last_kind=kind
		last_request_id=rid
		last_receipt=r.get("receipt",{}).duplicate()
		if journey:
			if kind=="chat" and g.has_method("remember_turn"):
				g.remember_turn(actor,question,g.s.folk[actor].dialog.back().text,origin_label())
			plan_resolved.emit(actor,kind,true)
			return
		if r.action=="decline":
			# An automatic pass defers the event, an explicit refusal also blocks orders.
			if not automatic: g.s.decline_until=maxf(g.s.get("decline_until",0.0),g.s.clock+32.0)
			g.s.ai_cool=maxf(g.s.ai_cool,g.s.clock+32.0)
			g.scout.offer_until=g.s.clock
			g.save_next=true
		reply.emit((origin_label()+"提议")+" · "+r.say)
		return
	if reason=="auth": offline("令牌失效")
	elif reason=="quota": offline("额度用尽")
	elif reason=="upstream_rate":
		source="fallback"
		failure=CAUSES[reason]
		next_auto=maxi(next_auto,rate_until)
	elif code==0 or code>=500:
		source="fallback"
		failure=CAUSES.get(reason,"网关异常")
		trouble=mini(trouble+1,4)
		next_auto=Time.get_ticks_msec()+[0,12000,24000,48000,60000][trouble]
		if reason=="upstream_auth": offline(failure)
	elif direct!=null:
		source="fallback"
		failure=CAUSES.get(reason,"未采纳")
	elif code==200 and r is Dictionary and (not r.get("source") is String or r.source!=mode):
		offline("请重新验证")
	elif code!=200:
		source="fallback"
		failure=CAUSES.busy if reason=="busy" else "网关拒绝请求"
		next_auto=Time.get_ticks_msec()+30000
	if journey: plan_resolved.emit(actor,kind,false)
	if not automatic: reply.emit("请求失效 · "+CAUSES.get(reason,"未执行")+"，继续本地行动")
	return reason
