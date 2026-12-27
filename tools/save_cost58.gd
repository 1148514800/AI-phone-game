extends SceneTree
# Instrumented costs on one mature data fixture, separate from the world run.
const Vault=preload("res://vault.gd")
var samples={}
var warming=true

func put(label,start):
	if warming: return
	var elapsed=Time.get_ticks_usec()-start
	if not label in samples: samples[label]=[]
	samples[label].append(elapsed)

func stats():
	var out={}
	for key in samples:
		var a=samples[key]
		a.sort()
		var n=a.size()
		var total=a.reduce(func(p,q): return p+q)
		out[key]={"count":n,"mean_us":snappedf(float(total)/n,.1),"p50_us":a[ceili(n*.50)-1],
			"p95_us":a[ceili(n*.95)-1],"p99_us":a[ceili(n*.99)-1],"max_us":a[-1]}
	return out

func full_cycle(v,s,i):
	s.clock+=.25
	var start=Time.get_ticks_usec()
	var success=v.write(s)
	put("write",start)
	if not success: return false
	if i%32==0 and v.restore()!=s: return false
	return true

func parts(v,s):
	var start=Time.get_ticks_usec()
	var raw=var_to_bytes(s)
	put("encode",start)
	start=Time.get_ticks_usec()
	var data=bytes_to_var(raw)
	put("decode",start)
	start=Time.get_ticks_usec()
	var equal=data==s
	put("compare",start)
	if not equal: return false
	start=Time.get_ticks_usec()
	data=null
	put("release",start)
	start=Time.get_ticks_usec()
	var valid=not v._decode(raw).is_empty()
	put("decode_check_release",start)
	if not valid: return false
	var body=raw
	if v.has_method("_pack"):
		start=Time.get_ticks_usec()
		body=v.call("_pack",raw)
		put("pack",start)
		start=Time.get_ticks_usec()
		var accepted=not v.call("_checked",s).is_empty()
		put("check_source",start)
		if not accepted: return false
	start=Time.get_ticks_usec()
	var sha=v.digest(body)
	put("checksum",start)
	var tmp=v.folder.path_join("probe")
	start=Time.get_ticks_usec()
	var file=FileAccess.open(tmp,FileAccess.WRITE)
	var ok=file.store_buffer(sha) and file.store_buffer(body)
	file.close()
	put("create_write_close",start)
	start=Time.get_ticks_usec()
	var match_raw=v._read_payload(tmp)==raw
	put("read_check_unpack",start)
	return ok and match_raw

func _initialize():
	var args=OS.get_cmdline_user_args()
	var v=Vault.new(args[1])
	var s=v.read(args[0])
	if s.is_empty():
		print("FAIL empty")
		quit(1)
		return
	var rounds=int(args[2])
	for i in rounds+8:
		warming=i<8
		if not full_cycle(v,s,i):
			print("FAIL write")
			quit(1)
			return
		if not parts(v,s):
			print("FAIL instrumented")
			quit(1)
			return
	var newest=v.folder.path_join(v.versions()[0])
	var disk=FileAccess.get_file_as_bytes(newest)
	var raw=var_to_bytes(s)
	var report={"raw_bytes":raw.size(),"file_bytes":disk.size(),"timings":stats(),
		"digest":v.digest(raw).hex_encode(),"match":v.restore()==s,"generation":v.seq}
	print("COST58 ",JSON.stringify(report))
	quit(int(not report.match))
