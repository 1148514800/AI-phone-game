extends RefCounted
# Platform bridge only. Connection policy and handshake belong to the caller.
const JAVA_CLASS="org.mountaintraveler.link.SecureLink"

static func available() -> bool:
	return OS.get_name()=="Android" and Engine.has_singleton("JavaClassWrapper") and Engine.has_singleton("AndroidRuntime") and Engine.get_singleton("JavaClassWrapper").wrap(JAVA_CLASS)!=null

static func restore() -> Dictionary:
	if not available(): return {}
	var java=Engine.get_singleton("JavaClassWrapper").wrap(JAVA_CLASS)
	var raw=java.readLink(Engine.get_singleton("AndroidRuntime").getApplicationContext())
	if raw=="": return {}
	if not raw is String or raw.count("\n")!=1: return {"error":true}
	return {"url":raw.get_slice("\n",0),"token":raw.get_slice("\n",1)}

static func store(url:String,token:String) -> bool:
	if not available(): return false
	var java=Engine.get_singleton("JavaClassWrapper").wrap(JAVA_CLASS)
	var status=java.writeLink(Engine.get_singleton("AndroidRuntime").getApplicationContext(),url,token)
	return status is String and status=="stored"

static func forget() -> bool:
	if not available(): return OS.get_name()!="Android"
	var java=Engine.get_singleton("JavaClassWrapper").wrap(JAVA_CLASS)
	var status=java.forgetLink(Engine.get_singleton("AndroidRuntime").getApplicationContext())
	return status is String and status=="forgotten"

# An empty dictionary means a first install. Never print malformed records or
# report a locked ledger as empty. JSON.parse_string logs on malformed input.
static func _decode(raw) -> Dictionary:
	if not raw is String: return {"error":true}
	if raw=="": return {}
	var parser=JSON.new()
	if parser.parse(raw)!=OK or not parser.data is Dictionary or parser.data.is_empty() or parser.data.has("error"):
		return {"error":true}
	return parser.data

static func restore_direct() -> Dictionary:
	if not available(): return {"error":true} if OS.get_name()=="Android" else {}
	var java=Engine.get_singleton("JavaClassWrapper").wrap(JAVA_CLASS)
	return _decode(java.readDirect(Engine.get_singleton("AndroidRuntime").getApplicationContext()))

static func store_direct(config:Dictionary) -> bool:
	if not available() or config.is_empty() or config.has("error"): return false
	var java=Engine.get_singleton("JavaClassWrapper").wrap(JAVA_CLASS)
	var status=java.writeDirect(Engine.get_singleton("AndroidRuntime").getApplicationContext(),JSON.stringify(config))
	return status is String and status=="stored"

static func forget_direct() -> bool:
	if not available(): return OS.get_name()!="Android"
	var java=Engine.get_singleton("JavaClassWrapper").wrap(JAVA_CLASS)
	var status=java.forgetDirect(Engine.get_singleton("AndroidRuntime").getApplicationContext())
	return status is String and status=="forgotten"

static func restore_usage() -> Dictionary:
	if not available(): return {"error":true} if OS.get_name()=="Android" else {}
	var java=Engine.get_singleton("JavaClassWrapper").wrap(JAVA_CLASS)
	return _decode(java.readUsage(Engine.get_singleton("AndroidRuntime").getApplicationContext()))

static func store_usage(usage:Dictionary) -> bool:
	if not available() or usage.is_empty() or usage.has("error"): return false
	var java=Engine.get_singleton("JavaClassWrapper").wrap(JAVA_CLASS)
	var status=java.writeUsage(Engine.get_singleton("AndroidRuntime").getApplicationContext(),JSON.stringify(usage))
	return status is String and status=="stored"

# Only request the secure window while entering sensitive text. Success means
# the change was queued on the Android UI thread.
static func protect_input(enabled:bool) -> bool:
	if not available(): return false
	var java=Engine.get_singleton("JavaClassWrapper").wrap(JAVA_CLASS)
	var status=java.protectInput(Engine.get_singleton("AndroidRuntime").getActivity(),enabled)
	return status is String and status=="queued"
