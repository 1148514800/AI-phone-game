extends Node
# One companion, one request. Only a live local plan can consume an intent.
var url=""
var token=""
var pending={}
var candidate=null
var epoch=Crypto.new().generate_random_bytes(10).hex_encode()
var deadline=0
var http:HTTPRequest
signal reply(text)

func invalidate():
	epoch=Crypto.new().generate_random_bytes(10).hex_encode()
	if is_instance_valid(http):
		http.cancel_request()
		http.queue_free()
	pending={}
	candidate=null

func configure(endpoint,key):
	endpoint=endpoint.strip_edges().trim_suffix("/")
	if endpoint!="" and not (endpoint.begins_with("https://") or endpoint.begins_with("http://127.0.0.1:") and endpoint.substr(17).is_valid_int()):
		return false
	if "\n" in key or "\r" in key or "@" in endpoint: return false
	invalidate()
	url=endpoint
	token=key.strip_edges()
	return true

func request(g,message):
	invalidate()
	if not g.s.joined or g.s.x.hp<=0: return
	if url=="" or token=="":
		reply.emit("基础对话 · "+g.local_answer(message))
		return
	var s=g.s
	var memories=[]
	for e in s.events:
		if e.xia: memories.append(e.text)
	var context={"message":message.left(512),"goal":"查清山泉减水，验证后署名","memories":memories.slice(-5),
	"agreement":s.pledge+"，低于%d撤退"%s.limit,"status":{"area":g.map.area(s.x.pos.y),"hp":s.x.hp,
	"trust":s.trust,"conflict":s.conflict,"mode":s.mode},"allowed":g.allowed()}
	pending={"world_id":s.world,"actor_id":"xia","request_id":Crypto.new().generate_random_bytes(12).hex_encode(),
	"plan_id":str(s.plan),"save_epoch":epoch,"version":s.events.size(),"ttl":8,"context":context}
	deadline=Time.get_ticks_msec()+8000
	http=HTTPRequest.new()
	add_child(http)
	http.timeout=7.5
	http.max_redirects=0
	http.body_size_limit=8192
	http.request_completed.connect(receive.bind(pending.request_id))
	var result=http.request(url+"/v1/plan",["Authorization: Bearer "+token,"Content-Type: application/json"],HTTPClient.METHOD_POST,JSON.stringify(pending))
	if result!=OK: candidate={}

func receive(result,code,_headers,body,rid):
	if pending.get("request_id")!=rid: return
	var value=null
	if result==HTTPRequest.RESULT_SUCCESS and code==200:
		var parser=JSON.new()
		if parser.parse(body.get_string_from_utf8())==OK: value=parser.data
	candidate=value if value is Dictionary else {}

func valid(g,r):
	if not g.s.joined or g.s.x.hp<=0 or g.s.world!=pending.world_id or epoch!=pending.save_epoch: return false
	if str(g.s.plan)!=pending.plan_id or g.s.events.size()!=pending.version: return false
	for k in pending:
		if k=="context": continue
		if k in ["ttl","version"]:
			if not typeof(r.get(k)) in [TYPE_FLOAT,TYPE_INT]: return false
		elif not r.get(k) is String: return false
		if r[k]!=pending[k]: return false
	if not r.get("source") is String or not r.get("action") is String: return false
	if r.size()!=10 or not r.get("source") in ["mock","cloud"] or not r.get("say") is String: return false
	if r.say.length()<2 or r.say.length()>80 or "\n" in r.say: return false
	for word in ["已交","已完成","已给","拿到了","交付了","获得了","已经","收到了"]:
		if word in r.say: return false
	return r.get("action") in pending.context.allowed and r.action in g.allowed() and Time.get_ticks_msec()<deadline

func poll(g):
	if pending.is_empty() or (candidate==null and Time.get_ticks_msec()<deadline): return
	if candidate!=null and valid(g,candidate):
		var r=candidate
		invalidate()
		if r.action!="decline": g.order(r.action)
		reply.emit(("模拟提议" if r.source=="mock" else "云端提议")+" · "+r.say)
	else:
		invalidate()
		reply.emit("请求失效或网络不可用 · 继续基础行动")
