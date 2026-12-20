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
