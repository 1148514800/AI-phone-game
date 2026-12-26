extends Node
# Independent package used only for the Android bridge smoke test.
const Link=preload("res://secure_link.gd")
const URL="https://example.invalid/valley"
const TOKEN="fixture-only-android-no-account"
const DIRECT={"base":URL,"key":TOKEN,"model":"fixture","calls":8,"budget":24000,"input_rate":80,"output_rate":900,"active":true}
const USAGE={"calls":2,"spent":1040,"reserved":1060}

func check(ok, caption):
	print("GATEWAY_PROBE ", "PASS " if ok else "FAIL ",caption)
	if not ok: get_tree().quit(1)
	return ok

func _ready():
	if not check(Link.available(),"Android Java bridge"): return
	var ctx=Engine.get_singleton("AndroidRuntime").getApplicationContext()
	if not check(ctx.getPackageName()=="org.mountaintraveler.snowgarden.phase2.linkprobe","isolated test package"): return
	var config=Link.restore()
	var file_path="user://probe_step"
	if not FileAccess.file_exists(file_path):
		if not check(config.is_empty(),"empty first install"): return
		if not check(Link.restore_direct().is_empty() and Link.restore_usage().is_empty(),"empty direct records"): return
		if not check(Link.protect_input(true) and Link.protect_input(false),"queue sensitive input protection"): return
		if not check(Link.store_direct(DIRECT) and Link.store_usage(USAGE),"store direct and ledger independently"): return
		var invalid=DIRECT.duplicate()
		invalid.base="http://example.invalid"
		if not check(not Link.store_direct(invalid) and not Link.store_usage(DIRECT),"reject insecure config and misplaced key"): return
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
		var direct=Link.restore_direct()
		if not check(direct.get("key")==TOKEN and direct.get("base")==URL and direct.get("active")==true,"direct survived process restart"): return
		if not check(Link.restore_usage().get("reserved")==1060,"reservation survived process restart"): return
		if not check(Link.store("http://127.0.0.1:8787","mountain-local"),"store loopback demo pair"): return
		if not check(Link.restore().get("token")=="mountain-local","replace old pair"): return
		if not check(Link.forget() and Link.restore().is_empty(),"forget removes current pair"): return
		if not check(Link.restore_direct().get("key")==TOKEN,"forget gateway preserves direct"): return
		if not check(Link.store(URL,TOKEN) and Link.forget_direct() and Link.restore_direct().is_empty(),"forget direct removes key"): return
		if not check(Link.restore().get("token")==TOKEN and Link.forget(),"forget direct preserves gateway"): return
		if not check(Link.restore_usage().get("spent")==1040 and Link.store_usage({"calls":3,"spent":1170}),"ledger retained and updated"): return
		var f=FileAccess.open(file_path,FileAccess.WRITE)
		f.store_string("2")
		f.close()
		print("GATEWAY_PROBE DONE SECOND")
	else:
		if not check(config.is_empty(),"forget survived process restart"): return
		if not check(Link.restore_direct().is_empty() and Link.restore_usage().get("calls")==3,"ledger survives both forget operations and restart"): return
		# Corrupt only this dedicated fixture package's test ledger.
		var path=ctx.getNoBackupFilesDir().getAbsolutePath()+"/usage.v1"
		var f=FileAccess.open(path,FileAccess.WRITE)
		if not check(f!=null,"access isolated test ledger"): return
		f.store_string("invalid")
		f.close()
		if not check(Link.restore_usage().get("error")==true and not Link.store_usage(USAGE),"damaged ledger fails closed"): return
		if not check(DirAccess.remove_absolute(path)==OK and Link.restore_usage().get("error")==true,"missing ledger with live alias fails closed"): return
		print("GATEWAY_PROBE DONE THIRD")
