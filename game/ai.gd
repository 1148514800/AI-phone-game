extends Node
# One shared, nonblocking channel. HTTP callbacks cannot mutate gameplay.
const ACTIONS=["decline","follow","hold","retreat","rescue","assist","scout","gather","cover"]
const CAST={"xia":"夏芒","mi":"弥朔","wu":"乌澈","shi":"石遥","tao":"陶茵"}
const TARGETED=["scout","gather","cover"]
const EVENT_COOLDOWN=12000 # Wall time in ms, unaffected by accelerated game clocks.
var url=""
var token=""
var source="local"
var mode=""
var failure=""
var next_auto=0
var pending={}
var candidate=null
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
signal reply(text)
signal plan_resolved(actor,kind,ok)

func status_text():
	match source:
		"checking": return "正在验证网关"
		"mock": return "模拟 Mock"
		"configured": return "云端已配置 · 未调用"
		"cloud": return "真实云端"
		"fallback": return "规则 · "+failure
	return "本地规则"

func ready_for_plan():
	return pending.is_empty() and not mode.is_empty() and Time.get_ticks_msec()>=next_auto

func party_busy():
	return not pending.is_empty() and (pending.context.trigger!="journey" or (pending.actor_id=="xia" and pending.context.get("kind","")=="chat"))

func plan_label():
	if mode=="": return "填域名和令牌，或在下栏粘贴连接码"
	var scope="五人交谈与规划" if supports_dialog else "五人规划" if supports_plans else "仅夏芒"
	var provider="模拟 Mock" if mode=="mock" else model_name
	return scope+(" · "+provider.left(28) if provider!="" else "")

func invalidate():
	var abandoned=pending
	clear_channel()
	if not abandoned.is_empty() and abandoned.context.trigger=="journey":
		plan_resolved.emit(abandoned.actor_id,abandoned.context.get("kind","plan"),false)

func clear_channel():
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
		offline("验证已取消")
	pending={}
	candidate=null

func offline(reason):
	mode=""
	supports_plans=false
	supports_dialog=false
	model_name=""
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

func configure(endpoint,key):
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
	invalidate()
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
	supports_plans=info.get("journey") is Array and CAST.keys().all(func(id):return id in info.journey)
	supports_dialog=supports_plans and info.get("journey_kinds") is Array and ["plan","field","chat"].all(func(k):return k in info.journey_kinds)
	if info.get("model") is String:
		var identifier=RegEx.new()
		identifier.compile("^[A-Za-z0-9_./:@+-]{1,96}$")
		if identifier.search(info.model) and not info.model.begins_with("sk-"):
			model_name=info.model
	mode=info.mode
	source="mock" if mode=="mock" else "configured"

func request_plan(id,g,message="",kind="plan"):
	message=message.strip_edges()
	if message!="": kind="chat"
	if not supports_plans or mode=="" or not CAST.has(id) or kind not in ["plan","field","chat"]: return false
	if kind!="plan" and not supports_dialog: return false
	if kind=="chat":
		if message=="" or message.length()>512 or "sk-" in message.to_lower() or (token!="" and token in message): return false
		# Explicit input can take priority over an automatic request, never a conversation.
		if not pending.is_empty() and (pending.context.trigger=="chat" or pending.context.get("kind")=="chat"): return false
	elif not ready_for_plan():
		return false
	var data=g.plan_context(id,kind,message)
	if data.is_empty() or data.options.is_empty() or data.options.has("decline") or data.name!=CAST[id]: return false
	if data.status.has("conversation"):
		var origin="云端" if mode=="cloud" else "模拟"
		data.status.conversation=data.status.conversation.filter(func(row):return row.get("来源","")==origin)
	if data.options.has("talk")!=(kind=="chat"): return false
	var context={"name":data.name,"traits":data.traits,"goal":data.goal,"status":data.status,
		"memories":data.memories.slice(0,8),"options":data.options,
		"allowed":data.options.keys()+["decline"],"trigger":"journey","protocol":2}
	if supports_dialog: context.kind=kind
	if kind=="chat": context.message=message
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
	if not automatic and token!="" and token in message: return false
	if automatic and (not pending.is_empty() or not ready_for_plan()): return false
	if mode=="":
		if not automatic:
			reply.emit("基础对话 · "+g.local_answer(message))
		return false
	var s=g.s
	var sensed=g.perception().duplicate(true)
	var context={"message":message.left(512),"goal":sensed.get("goal","查清山泉减水，验证后署名"),"memories":companion_memories(g,message,sensed),
		"agreement":s.pledge+"，低于%d提醒撤退"%s.limit,"status":{"area":g.map.area(s.x.pos.y),"hp":s.x.hp,
		"trust":s.trust,"conflict":s.conflict,"mode":s.mode},"allowed":g.allowed().duplicate(),
		"trigger":"event" if automatic else "chat","protocol":2,"perception":sensed}
	return dispatch(g,"xia",str(s.plan),s.events.size(),context)

func dispatch(g,id,plan,version,context):
	invalidate()
	if context.trigger!="chat" and context.get("kind")!="chat": next_auto=Time.get_ticks_msec()+EVENT_COOLDOWN
	# The gateway may spend eight seconds on a decision. Leave room for
	# transport on mobile. Combat events still use the original deadline.
	var ttl=10 if context.trigger=="journey" and mode=="cloud" else 8
	pending={"world_id":g.s.world,"actor_id":id,"request_id":Crypto.new().generate_random_bytes(12).hex_encode(),
		"plan_id":plan,"save_epoch":epoch,"version":version,"ttl":ttl,"context":context.duplicate(true)}
	deadline=Time.get_ticks_msec()+ttl*1000
	code=0
	http=make_http(ttl-0.5)
	http.request_completed.connect(receive.bind(pending.request_id))
	var err=http.request(url+"/v1/plan",["Authorization: Bearer "+token,"Content-Type: application/json"],HTTPClient.METHOD_POST,JSON.stringify(pending))
	if err!=OK: candidate={}
	return true

func receive(result,status,_headers,body,rid):
	if pending.get("request_id")!=rid: return
	code=status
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
	if line.length()<2 or line.length()>80: return false
	# Mirror the gateway. Reject markup and controls before considering a full question.
	var rx=RegEx.new()
	rx.compile("[\\x00-\\x1f\\x7f\\[\\]{}<>\\x{200b}-\\x{200f}\\x{2028}-\\x{202e}]|://")
	if rx.search(line): return false
	rx.compile("[㐀-鿿]")
	if not rx.search(line): return false
	rx.compile("\\s+")
	var compact=rx.sub(line,"",true)
	rx.compile("^(?:请问[，,]?|之前|刚才|上次|先前)?(?:你们?|我们|咱们)(?:不是|是不是|是否|有没有)?"+
		"(?:已经?|刚刚?|刚才|之前)?(?:拿到|获得|找到|收到|领到|完成|采到)了?"+
		"(?:(?:什么|哪些|多少)(?:线索|证据|补给|干粮|矿石)?呢?"+
		"|(?:[一二三四五六七八九十两0-9]{1,2}[份颗枚个])?"+
		"(?:干粮|补给|山莓|证据|线索|水样|矿石|霜晶|样本|勘察|调查|侦察|采集|任务)了?(?:吗|么|没|没有))[？?]?$")
	if rx.search(compact): return true
	rx.compile("(?:已(?:经)?|刚刚?|成功)(?:帮你|给你|把.{1,8})?(?:完成|结算|交付|交接|发放|入库|到账|领取|领到|开通|升起|获得|拿到)"+
		"|(?:^|[。！？?!；;，,])完成(?:了)?交接|任务完成|(?:结算|交付|交接)成功|奖励(?:已经?)?(?:到账|入账|发放)"+
		"|(?:完成|交付|交接|发放|领取|获得|拿到|捡到|收到|解锁)了(?:\\d+份?)?(?:霜晶|样本|奖励|干粮|矿石|新魔法|宝箱)"+
		"|(?:浮桥|绞盘|宝箱|任务|奖励|样本|霜晶)(?:已经?|刚刚?)?(?:升起|转好|打开|开启|完成|到账|入库|交付|交接)了")
	return rx.search(compact)==null

func valid(g,r):
	if not r is Dictionary or pending.is_empty() or Time.get_ticks_msec()>=deadline: return false
	if g.s.world!=pending.world_id or epoch!=pending.save_epoch: return false
	for k in pending:
		if k=="context": continue
		if k in ["ttl","version"]:
			if not typeof(r.get(k)) in [TYPE_FLOAT,TYPE_INT]: return false
		elif not r.get(k) is String: return false
		if r[k]!=pending[k]: return false
	if not r.get("source") is String or not r.get("action") is String or not r.get("say") is String: return false
	if r.source!=mode or not mode in ["mock","cloud"]: return false
	if mode=="mock" and r.size()!=10: return false
	if mode=="cloud" and (r.size()!=11 or not valid_receipt(r.get("receipt"))): return false
	if not safe_line(r.say) or "sk-" in r.say.to_lower() or (token.length()>=8 and token in r.say) or not r.action in pending.context.allowed: return false
	if pending.context.trigger=="journey":
		# Other travellers may have advanced while this character was deciding.
		# Recheck only this traveller's revision and the selected destination.
		var live=g.plan_context(pending.actor_id,pending.context.get("kind","plan"),pending.context.get("message",""))
		if live.is_empty() or live.revision!=pending.version or live.name!=pending.context.name: return false
		return r.action=="decline" or (live.options.has(r.action) and live.options[r.action]==pending.context.options[r.action])
	if not g.s.joined or g.s.x.hp<=0 or str(g.s.plan)!=pending.plan_id: return false
	if g.s.events.size()!=pending.version and g.s.events.slice(pending.version).any(func(e):return e.xia):
		return false
	if not r.action in ACTIONS or not r.action in g.allowed(): return false
	if r.action in TARGETED:
		var key=r.action+"_target"
		var target=pending.context.perception.get(key,"")
		if not target is String or target=="" or g.perception().get(key)!=target: return false
	return true

func poll(g):
	if get_tree().paused or pending.is_empty() or (candidate==null and Time.get_ticks_msec()<deadline): return
	var journey=pending.context.trigger=="journey"
	var kind=pending.context.get("kind","plan") if journey else pending.context.trigger
	var automatic=kind!="chat"
	var actor=pending.actor_id
	var question=pending.context.get("message","")
	var rid=pending.request_id
	var r=candidate
	var accept=valid(g,r)
	clear_channel()
	if accept and journey:
		accept=g.accept_plan(actor,r.action,r.say,"模拟" if r.source=="mock" else "云端",kind)
	if accept:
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
				g.remember_turn(actor,question,g.s.folk[actor].dialog.back().text,"模拟" if source=="mock" else "云端")
			plan_resolved.emit(actor,kind,true)
			return
		if r.action!="decline":
			g.order(r.action)
		else:
			# Both manual refusals and autonomous decisions outlast the offer window.
			g.s.decline_until=g.s.clock+32.0
			g.s.ai_cool=maxf(g.s.ai_cool,g.s.decline_until)
			g.scout.offer_until=g.s.clock
			g.save_next=true
		reply.emit(("模拟提议" if source=="mock" else "云端提议")+" · "+r.say)
		return
	if code==401 or code==403: offline("令牌失效")
	elif code==429: offline("额度用尽")
	elif code==0 or code>=500:
		source="fallback"
		failure="连接超时" if code==0 or code==504 else "网关异常"
		next_auto=Time.get_ticks_msec()+30000
	elif code==200 and r is Dictionary and (not r.get("source") is String or r.source!=mode):
		offline("请重新验证")
	elif code!=200:
		source="fallback"
		failure="网关拒绝请求"
		next_auto=Time.get_ticks_msec()+30000
	if journey: plan_resolved.emit(actor,kind,false)
	if not automatic: reply.emit("请求失效 · 继续本地行动")
