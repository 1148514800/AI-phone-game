extends Node
# One authenticated endpoint, one companion. HTTP callbacks cannot mutate gameplay.
const ACTIONS=["decline","follow","hold","retreat","rescue","assist","scout","gather","cover"]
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
signal reply(text)

func status_text():
	match source:
		"checking": return "正在验证网关"
		"mock": return "模拟 Mock"
		"configured": return "云端已配置 · 未调用"
		"cloud": return "真实云端"
		"fallback": return "规则 · "+failure
	return "本地规则"

func ready_for_plan():
	return not mode.is_empty() and Time.get_ticks_msec()>=next_auto

func invalidate():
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
	endpoint=endpoint.strip_edges().trim_suffix("/")
	if endpoint.ends_with("/v1/plan"): endpoint=endpoint.trim_suffix("/v1/plan")
	elif endpoint.ends_with("/v1/status"): endpoint=endpoint.trim_suffix("/v1/status")
	elif endpoint.ends_with("/v1"): endpoint=endpoint.trim_suffix("/v1")
	key=key.strip_edges()
	if endpoint!="":
		if not legal_endpoint(endpoint) or key=="" or key.length()>256 or key.begins_with("sk-"): return false
		for c in key.to_utf32_buffer().to_int32_array():
			if c<33 or c>126: return false
	invalidate()
	url=endpoint
	token=key if url!="" else ""
	mode=""
	failure=""
	last_receipt={}
	last_action=""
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
	mode=info.mode
	source="mock" if mode=="mock" else "configured"

func request(g,message,automatic=false):
	if not g.s.joined or g.s.x.hp<=0: return false
	if automatic and (not pending.is_empty() or not ready_for_plan()): return false
	if mode=="":
		if not automatic:
			reply.emit("基础对话 · "+g.local_answer(message))
		return false
	invalidate()
	var s=g.s
	if automatic: next_auto=Time.get_ticks_msec()+EVENT_COOLDOWN
	var memories=[]
	for e in s.events:
		if e.xia: memories.append(e.text)
	var sensed=g.perception().duplicate(true)
	var context={"message":message.left(512),"goal":sensed.get("goal","查清山泉减水，验证后署名"),"memories":memories.slice(-5),
		"agreement":s.pledge+"，低于%d提醒撤退"%s.limit,"status":{"area":g.map.area(s.x.pos.y),"hp":s.x.hp,
		"trust":s.trust,"conflict":s.conflict,"mode":s.mode},"allowed":g.allowed().duplicate(),
		"trigger":"event" if automatic else "chat","protocol":2,"perception":sensed}
	pending={"world_id":s.world,"actor_id":"xia","request_id":Crypto.new().generate_random_bytes(12).hex_encode(),
		"plan_id":str(s.plan),"save_epoch":epoch,"version":s.events.size(),"ttl":8,"context":context}
	deadline=Time.get_ticks_msec()+8000
	code=0
	http=make_http(7.5)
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
	if not g.s.joined or g.s.x.hp<=0 or g.s.world!=pending.world_id or epoch!=pending.save_epoch: return false
	if str(g.s.plan)!=pending.plan_id or g.s.events.size()!=pending.version: return false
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
	if not safe_line(r.say): return false
	if not r.action in ACTIONS or not r.action in pending.context.allowed or not r.action in g.allowed(): return false
	if r.action in TARGETED:
		var key=r.action+"_target"
		var target=pending.context.perception.get(key,"")
		if not target is String or target=="" or g.perception().get(key)!=target: return false
	return true

func poll(g):
	if get_tree().paused or pending.is_empty() or (candidate==null and Time.get_ticks_msec()<deadline): return
	var automatic=pending.context.trigger=="event"
	var r=candidate
	var accept=valid(g,r)
	invalidate()
	if accept:
		next_auto=Time.get_ticks_msec()+EVENT_COOLDOWN
		source=r.source
		last_action=r.action
		last_receipt=r.get("receipt",{}).duplicate()
		if r.action!="decline":
			g.order(r.action)
		elif automatic:
			g.s.ai_cool=maxf(g.s.ai_cool,g.s.clock+8.0)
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
	if not automatic: reply.emit("请求失效 · 继续本地行动")
