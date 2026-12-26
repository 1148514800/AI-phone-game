extends RefCounted
# One account for both lanes and all providers on this installation. Each
# debit is durable BEFORE the POST. Only a verified usage report can reduce it.
const Store=preload("res://secure_link.gd")
var usage={"calls":0,"spent":0,"prompt":0,"completion":0,"uncertain":0,"inflight":0,"route":"gateway","locked":false}
var ledger_path="user://personal-meter-v1"
var loaded=false
var fault=false
var holds={}

func load_meter():
	if loaded: return not fault
	loaded=true
	var row={}
	if OS.get_name()=="Android":
		row=Store.restore_usage()
	elif FileAccess.file_exists(ledger_path):
		row=Store._decode(FileAccess.get_file_as_string(ledger_path))
		if row.is_empty(): row={"error":true}
	if row.is_empty(): return true
	fault=true
	for k in ["calls","spent","prompt","completion","uncertain"]:
		if not whole(row.get(k),0,1000000000000): return false
		row[k]=int(row[k])
	if not whole(row.get("inflight",0),0,2): return false
	row.inflight=int(row.get("inflight",0))
	if row.get("route") not in ["gateway","direct","offline"] or not row.get("locked") is bool or row.uncertain>row.calls: return false
	# Every hold is uncertain, every receipt counted at least one token of
	# each kind and every call has a positive, rounded-up debit.
	var settled=row.calls-row.uncertain
	if row.inflight>row.uncertain or row.spent<row.calls or row.prompt<settled or row.completion<settled: return false
	usage=row
	fault=false
	return true

func commit_meter(row):
	if fault: return false
	var ok=false
	if OS.get_name()=="Android":
		ok=Store.store_usage(row)
	else:
		# Desktop has no saved key. Store counters only.
		var file=FileAccess.open(ledger_path,FileAccess.WRITE)
		if file:
			file.store_string(JSON.stringify(row))
			file.flush()
			ok=file.get_error()==OK
			file.close()
	if ok: usage=row
	else: fault=true
	return ok

static func whole(v,lo,hi):
	return typeof(v) in [TYPE_INT,TYPE_FLOAT] and v>=lo and v<=hi and v==floor(v)

static func cost(cfg,p,c):
	# Rates in micro-USD per million tokens. Always round up to micro-USD.
	return ceili((float(cfg.input_rate)*p+float(cfg.output_rate)*c)/1000000.0)

func reserve(id,cfg,body,limit):
	if not load_meter() or holds.has(id): return "ledger"
	if holds.size()>=2: return "busy"
	# UTF-8 bytes plus room for the two chat frames and provider metadata.
	var amount=cost(cfg,body.to_utf8_buffer().size()+512,limit)
	if usage.calls>=cfg.calls or usage.spent+amount>cfg.budget: return "quota"
	var row=usage.duplicate()
	row.calls+=1
	row.spent+=amount
	row.uncertain+=1
	row.inflight=holds.size()+1
	if not commit_meter(row): return "ledger"
	# Keep only the pricing in force at dispatch. Neither lane may reprice
	# an outstanding call by changing its current configuration.
	holds[id]={"amount":amount,"model":cfg.model,"input_rate":cfg.input_rate,"output_rate":cfg.output_rate}
	return ""

func settle(id,_cfg,data):
	if not holds.has(id): return {}
	var quote=holds[id]
	holds.erase(id)
	if not data is Dictionary: return {}
	var p=data.get("prompt_tokens")
	var c=data.get("completion_tokens")
	if not whole(p,1,10000000) or not whole(c,1,10000000): return {}
	if data.has("total_tokens") and not whole(data.total_tokens,p+c,p+c): return {}
	var hit=data.get("prompt_tokens_details",{})
	var extra=data.get("completion_tokens_details",{})
	var cached=hit.get("cached_tokens",0) if hit is Dictionary else 0
	cached=data.get("prompt_cache_hit_tokens",cached)
	var thinking=extra.get("reasoning_tokens",0) if extra is Dictionary else 0
	if not whole(cached,0,p) or not whole(thinking,0,c): return {}
	var spent=cost(quote,p,c)
	var row=usage.duplicate()
	row.spent+=spent-quote.amount
	row.prompt+=int(p)
	row.completion+=int(c)
	row.uncertain-=1
	row.inflight=holds.size()
	if not commit_meter(row): return {}
	return {"request_id":id,"model":quote.model,"prompt":int(p),"completion":int(c),"cached":int(cached),"reasoning":int(thinking),"charge_nusd":spent*1000}

func set_route(route,locked=false):
	if not load_meter(): return false
	var row=usage.duplicate()
	row.inflight=holds.size()
	row.route=route
	row.locked=locked
	return commit_meter(row)
