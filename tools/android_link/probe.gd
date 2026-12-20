extends Node
# Independent package used only for the Android bridge smoke test.
const Link=preload("res://secure_link.gd")
const URL="https://example.invalid/valley"
const TOKEN="fixture-only-android-no-account"

func check(ok, caption):
	print("GATEWAY_PROBE ", "PASS " if ok else "FAIL ",caption)
	if not ok: get_tree().quit(1)
	return ok

func _ready():
	if not check(Link.available(),"Android Java bridge"): return
	var config=Link.restore()
	var file_path="user://probe_step"
	if not FileAccess.file_exists(file_path):
		if not check(config.is_empty(),"empty first install"): return
		if not check(not Link.store("http://example.invalid",TOKEN),"reject remote HTTP"): return
		if not check(not Link.store("https://example.invalid/?bad=1",TOKEN),"reject query parameters"): return
		if not check(not Link.store(URL,"sk-"+TOKEN),"reject provider key format"): return
		if not check(not Link.store("http://127.0.0.1:8787",TOKEN),"reject unrecognized loopback credential"): return
		if not check(Link.store(URL,TOKEN),"write HTTPS test pair"): return
		var f=FileAccess.open(file_path,FileAccess.WRITE)
		f.store_string("1")
		f.close()
		print("GATEWAY_PROBE DONE FIRST")
	elif FileAccess.get_file_as_string(file_path)=="1":
		if not check(config.get("url")==URL and config.get("token")==TOKEN,"HTTPS pair survived process restart"): return
		if not check(Link.store("http://127.0.0.1:8787","mountain-local"),"store loopback demo pair"): return
		if not check(Link.restore().get("token")=="mountain-local","replace old pair"): return
		if not check(Link.forget() and Link.restore().is_empty(),"forget removes current pair"): return
		var f=FileAccess.open(file_path,FileAccess.WRITE)
		f.store_string("2")
		f.close()
		print("GATEWAY_PROBE DONE SECOND")
	else:
		if not check(config.is_empty(),"forget survived process restart"): return
		print("GATEWAY_PROBE DONE THIRD")
