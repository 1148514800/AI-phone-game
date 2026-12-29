extends RefCounted
# A generation is visible only after readback and rename. No object decoding.
const Apprentice=preload("res://apprentice.gd")
const Voyages=preload("res://voyages512.gd")
const Inquiry=preload("res://inquiry575.gd")
const East=preload("res://roaming.gd")
const Reach=preload("res://reach.gd")
var folder: String
var seq = 0
var recovered = false
var failed = false
var damaged = false

func _init(path = "user://journey"):
	folder = path
	if path=="": return
	DirAccess.make_dir_recursive_absolute(path)

# The previous file format is a SHA-256 prefix and a raw Dictionary Variant.
# New files keep the checksum over their entire body, including the marker
# and decompression size. Larger or incompressible snapshots stay raw.
const PACKED_MAGIC=0x3835544d # little endian "MT58", never a Variant tag
const MAX_PACKED_RAW=16*1024*1024

func _pack(raw:PackedByteArray) -> PackedByteArray:
	if raw.size()>MAX_PACKED_RAW: return raw
	var compressed=raw.compress(FileAccess.COMPRESSION_ZSTD)
	if compressed.is_empty() or compressed.size()+8>=raw.size(): return raw
	var body=PackedByteArray()
	body.resize(8)
	body.encode_u32(0,PACKED_MAGIC)
	body.encode_u32(4,raw.size())
	body.append_array(compressed)
	return body

func _read_payload(path) -> PackedByteArray:
	var bytes = FileAccess.get_file_as_bytes(path)
	if bytes.size() < 40:
		return PackedByteArray()
	var payload = bytes.slice(32)
	if digest(payload) != bytes.slice(0,32):
		return PackedByteArray()
	if payload.decode_u32(0)==PACKED_MAGIC:
		var size=payload.decode_u32(4)
		if size<=payload.size() or size>MAX_PACKED_RAW or payload.size()<=8: return PackedByteArray()
		var raw=payload.slice(8).decompress(size,FileAccess.COMPRESSION_ZSTD)
		if raw.size()!=size: return PackedByteArray()
		return raw
	return payload

func read(path):
	var payload=_read_payload(path)
	return {} if payload.is_empty() else _decode(payload)

func _decode(payload):
	return _checked(bytes_to_var(payload),true)

func _checked(data,normalize=false,parallel_social=false):
	if typeof(data) != TYPE_DICTIONARY or not data.get("schema") in [1,2,3]:
		return {}
	if not data.has_all(["world","clock","mode","food","energy","water","plan","joined","sample","paid","lever","channel","limit","trust","pledge","warned","conflict","upgrade","rank","route","share","roll","dodge","dash","expedition"]):
		return {}
	for key in ["pack","desk","xia_pack","events","monsters","shots"]:
		if not data.get(key) is Array: return {}
	for key in ["done","loot","ice","trough","p","x"]:
		if not data.get(key) is Dictionary: return {}
	for key in ["food","energy","water","clock","trust","limit","plan","channel","roll","dodge"]:
		if typeof(data[key]) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(data[key]): return {}
	for a in [data.p,data.x]+data.monsters:
		if not a is Dictionary or not a.has_all(["pos","hp","cd","cast","swing","look","hurt","walk"]): return {}
		if not a.pos is Vector2 or not a.pos.is_finite() or not a.hp is int or not a.look is Vector2: return {}
		if not valid_focus(a) or not a.look.is_finite(): return {}
		for k in ["cd","cast","swing","hurt"]:
			if typeof(a[k]) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(a[k]): return {}
	for m in data.monsters:
		if not m.has_all(["id","home","warn","aim","wet","frozen","guard","rush","thorn"]): return {}
		if not m.home is Vector2 or not m.home.is_finite() or not m.aim is Vector2 or not m.aim.is_finite(): return {}
		for key in ["warn","wet","frozen","guard","rush"]:
			if typeof(m[key]) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(m[key]): return {}
		if m.get("resist","") not in ["","fire","spike","gale","bolt","quake"]: return {}
		if m.get("ember_who","player") not in OWNERS or not m.get("ember_solo",false) is bool: return {}
	for e in data.events:
		if not e is Dictionary or not e.has_all(["id","pos","time","text","xia"]): return {}
	for shot in data.shots:
		if not shot is Dictionary or not shot.has_all(["pos","v","life"]): return {}
	if data.has("first"):
		if not data.first is Dictionary or not data.first.get("active") is bool: return {}
		for value in data.first.values():
			if not value is bool: return {}
	if not preload("res://tales.gd").valid(data): return {}
	if not preload("res://supply.gd").valid(data): return {}
	if not preload("res://vocation.gd").valid(data): return {}
	if not preload("res://study.gd").valid(data): return {}
	if not preload("res://sea.gd").valid(data): return {}
	if not Reach.valid(data): return {}
	if not preload("res://echo.gd").valid(data): return {}
	if not preload("res://society.gd").valid(data): return {}
	if data.schema==3 and not validate_people(data,normalize,parallel_social): return {}
	if data.schema==3 and data.has("rules21") and not validate_rules(data): return {}
	if data.get("navigation")=="current" and not data.has("currents"): return {}
	if data.has("currents") and (data.schema!=3 or not preload("res://currents58.gd").valid(data)): return {}
	if data.schema>=2:
		if not data.has_all(["power","spell_cd","spell_total","hunt_state","trip","hunt","hunt_target","task_id","ai_cool"]): return {}
		for key in ["skills","missiles","effects"]:
			if not data.get(key) is Array: return {}
		if not "fire" in data.skills or data.spell_total<=0: return {}
		for orb in data.missiles:
			if not valid_orb(orb): return {}
		for e in data.effects:
			if not e is Dictionary or not e.has_all(["pos","span","ttl","kind","ray"]): return {}
	if data.sample and not data.paid and data.pack.count("frost")!=1: return {}
	if data.paid and ("frost" in data.pack or data.desk.count("frost")+data.xia_pack.count("frost")!=1): return {}
	return data

const OWNERS=preload("res://registry.gd").OWNERS
func valid_focus(a):
	if a.has("evade_end") and (not a.get("evade") is Vector2 or not a.evade.is_finite() or a.evade.length_squared()>1.01): return false
	for key in ["focus31","spell_ready31","shell_ready","recover32","meal32","evade_cd","evade_end"]:
		if a.has(key) and (typeof(a[key]) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(a[key]) or a[key]<0 or (key=="focus31" and a[key]>100.0)): return false
	return true

func valid_orb(orb):
	if not orb is Dictionary or not orb.has_all(["kind","pos","dir","age","passed","target","power","range"]): return false
	if orb.kind not in ["fire","gale","arc","spike","quake","cinder","echo"]: return false
	if not orb.pos is Vector2 or not orb.pos.is_finite() or not orb.dir is Vector2 or not orb.dir.is_finite(): return false
	if not orb.passed is Array or not orb.target is String or not orb.power is int: return false
	for id in orb.passed:
		if not id is String: return false
	for key in ["age","range"]:
		if typeof(orb[key]) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(orb[key]) or orb[key]<-0.001: return false
	if orb.kind not in ["fire","gale"] and not orb.has_all(["who","solo"]): return false
	if orb.kind in ["spike","echo","cinder","quake"] and not orb.has("advanced"): return false
	if orb.get("who","player") not in OWNERS: return false
	for flag in ["advanced","solo","spent","practiced","returning"]:
		if flag in orb and not orb[flag] is bool: return false
	if orb.kind=="cinder" and (not orb.get("next_pulse") is float or not orb.next_pulse>0 or orb.next_pulse>3.75): return false
	if orb.kind=="spike":
		if not orb.get("rays") is Array or orb.rays.is_empty() or orb.rays.size()>3: return false
		for ray in orb.rays:
			if not ray is Dictionary or not ray.get("pos") is Vector2 or not ray.pos.is_finite() or not ray.get("dir") is Vector2 or not ray.dir.is_finite(): return false
	return true

func validate_rules(d):
	if d.get("navigation") not in ["auto","story","person","team","hunt","quest","east","study","saga","freight","echo","sea","wild","current","voyage"]: return false
	for k in ["meal_cd","recover_delay","round_turn","camp_stock"]:
		if typeof(d.get(k)) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(d[k]) or d[k]<0: return false
	if not d.market.get("medicine") is int or not d.get("dispatch_log") is Array or d.dispatch_log.size()>18: return false
	for e in d.dispatch_log:
		if not e is Dictionary or not e.has_all(["who","when","line","action","source"]) or not d.folk.has(e.who) or not e.line is String or not e.when is int: return false
	for id in d.folk:
		var f=d.folk[id]
		if not f is Dictionary or not f.get("rounds") is Dictionary or not f.get("dialog") is Array: return false
		if not f.has_all(["decision","brief","last_plan","stance","agenda","clouds"]): return false
		for k in ["turn","refuse","until","agenda","clouds","delivery","aid_deadline"]:
			if typeof(f.get(k)) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(f[k]): return false
		if "invite_until" in f and (not f.invite_until is float or not is_finite(f.invite_until)): return false
		if "retry_route" in f and not f.retry_route is bool: return false
		if "dialog_version" in f and not f.dialog_version is int: return false
		if "met" in f and not f.met is int: return false
		if f.dialog.size()>6: return false
		if "meet" in f.jobs and (not f.get("meet_deadline") is float or not is_finite(f.meet_deadline) or f.jobs.count("meet")>1): return false
		for item in f.dialog:
			if not item is Dictionary or not item.has_all(["text","time","who","action"]) or not item.text is String or not item.time is int: return false
		for n in f.rounds.values():
			if not n is int: return false
	return true

func validate_people(d,normalize=false,parallel_social=false):
	if not d.get("folk") is Dictionary or not d.get("market") is Dictionary or not d.get("garden") is Dictionary: return false
	if d.garden.get("mode") not in ["","flow","keep","split"] or not d.garden.has_all(["lost","charted","clamp","mended","seal","route","relic","seed","switches"]): return false
	if d.garden.get("seed") not in ["","cut","full"] or d.garden.get("route") not in ["","seed","repair"] or not d.garden.switches is int: return false
	for k in ["lost","charted","clamp","mended","seal","relic"]:
		if not d.garden[k] is bool: return false
	for mob in d.monsters:
		if mob.id=="briar" and (not mob.has_all(["root_cd","root_warn","patch"]) or not mob.patch is Vector2 or not mob.root_cd is float or not mob.root_warn is float): return false
	var m=d.market
	if not m.has_all(["herbs","patch","owner","orders","commission","pocket","elixir","team","track","seq","season","due"]): return false
	if m.team!="" and (not m.team in d.folk or d.joined): return false
	if not m.pocket is Array or not m.patch is int or m.patch<0 or not m.herbs is int: return false
	if not preload("res://relics56.gd").valid(d): return false
	if not parallel_social and not preload("res://social55.gd").valid(d): return false
	if not d.folk.has_all(preload("res://registry.gd").LEGACY): return false
	if d.has("roster") and (not d.roster is Array or d.roster.size()!=d.folk.size() or not d.roster.all(func(k):return k in d.folk and d.roster.count(k)==1)): return false
	for id in d.folk:
		if id not in preload("res://registry.gd").IDS: return false
		var f=d.folk.get(id)
		if not f is Dictionary or not preload("res://agent53.gd").valid(f) or not f.has_all(["actor","jobs","mission","at","revision","mem","known","bag","trust","trips","xp","tool","rations","coin","last","origin","phrase","mate","work","stuck","lost"]): return false
		for queued in f.get("mind",{}).get("todo",[]):
			if f.mind.mode=="guild" and queued not in Apprentice.ACTIONS and queued not in East.MISSIONS and queued not in ["sleep","survey","pipe","note","forage","supplies","watch","bridge","seed","botany","garden","supply","remedy"]: return false
		if f.mission not in Apprentice.ACTIONS and f.mission not in Voyages.START and f.mission not in Inquiry.TRIPS and f.mission not in East.MISSIONS and f.mission not in ["","decline","sleep","survey","pipe","note","forage","supplies","watch","bridge","seed","botany","garden","supply","remedy"]: return false
		if not f.trust is Dictionary or not f.mate in ["","shi","mi"]: return false
		for k in ["mem","known","bag","jobs"]:
			if not f[k] is Array: return false
		if not Apprentice.valid(id,f,d.has("reach")) or not East.valid(id,f,d.has("reach")): return false
		if not Inquiry.valid(f,d.get("wild",{}),id): return false
		for j in f.jobs:
			if j not in Apprentice.ACTIONS and j not in East.MISSIONS and j not in East.JOBS and j not in Voyages.START and j not in Voyages.END and j!="read_mirror" and j not in Inquiry.TRIPS and j not in Inquiry.VISITS and j not in ["meet","aid","buy","sleep","pair","cook","report","survey","pipe","note","forage","supplies","watch","bridge","seed","botany","garden","supply","remedy"]: return false
		for e in f.mem:
			if not e is Dictionary or not e.has_all(["place","serial","key","peer","time","result","source","weight"]) or not e.place is Vector2 or not e.place.is_finite(): return false
			# Old route keys (notably &"supply") can use Godot's interned
			# string representation. No other types are coerced.
			if normalize and e.key is StringName: e.key=str(e.key)
			if not (e.key is String or e.key is StringName) or not e.peer is String or not e.result is String or not e.source is String: return false
			if not e.serial is int or typeof(e.time) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(e.time): return false
			if typeof(e.weight) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(e.weight): return false
		for key in ["work","stuck","at","coin","xp","rations","revision","trips","harvest"]:
			if not f.has(key) or typeof(f[key]) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(f[key]): return false
		if id=="xia": continue
		var a=f.actor
		if not a is Dictionary or not a.has_all(["pos","hp","walk","look","hurt","swing","cast","cd"]): return false
		if not a.pos is Vector2 or not a.pos.is_finite() or not a.hp is int or not a.look is Vector2: return false
		if not valid_focus(a): return false
	return Voyages.valid(d)

func digest(payload):
	var ctx = HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(payload)
	return ctx.finish()

func versions():
	var files = Array(DirAccess.get_files_at(folder)).filter(func(f): return f.length()==16 and f.ends_with(".sav") and f.left(12).is_valid_int() and str(int(f.left(12))).pad_zeros(12)==f.left(12) and int(f.left(12))>0)
	files.sort()
	files.reverse()
	return files

func restore():
	if folder=="": return {}
	var files = versions()
	if not files.is_empty():
		seq = int(files[0].get_basename())
	for f in files:
		var state = read(folder.path_join(f))
		if not state.is_empty():
			return state
		recovered = true
	damaged = not files.is_empty()
	return {}

# Workers see only the immutable bytes. The main thread checks the source
# state while the serializer output is decoded and storage verified in parallel.
# Nothing can be published or acknowledged before both checks have passed.
func _stage(tmp:String,payload:PackedByteArray,result:Dictionary):
	var body=_pack(payload)
	var file = FileAccess.open(tmp,FileAccess.WRITE)
	if file == null: return
	var ok=file.store_buffer(digest(body)) and file.store_buffer(body)
	file.close()
	result.ok=ok and _read_payload(tmp)==payload

func _parse(raw:PackedByteArray,decoded:Dictionary):
	decoded.data=bytes_to_var(raw)
	decoded.social=decoded.data is Dictionary and (decoded.data.get("schema")!=3 or (decoded.data.get("folk") is Dictionary and preload("res://social55.gd").valid(decoded.data)))

var timings=[0,0,0,0,0]
func write(state):
	var start59=Time.get_ticks_usec()
	var answer=_write59(state)
	timings[0]+=Time.get_ticks_usec()-start59
	return answer

func _write59(state):
	if folder=="": return true # Isolated, non-persistent rehearsal.
	failed = true
	if damaged:
		return false
	var tmp = folder.path_join("pending")
	var mark59=Time.get_ticks_usec()
	var payload = var_to_bytes(state)
	timings[1]+=Time.get_ticks_usec()-mark59
	if payload.is_empty(): return false
	var result={"ok":false}
	var task=WorkerThreadPool.add_task(_stage.bind(tmp,payload,result),true,"Journey readback")
	var valid=false
	if OS.get_processor_count()>=3:
		# During validation the live world stays on this thread and cannot tick.
		# Require a full native decode equal to the validated world as well as
		# a byte-identical decompressed readback. Never publish a stale result.
		var decoded={}
		var check=WorkerThreadPool.add_task(_parse.bind(payload,decoded),true,"Journey decode")
		mark59=Time.get_ticks_usec()
		var accepted=not _checked(state,false,true).is_empty()
		timings[2]+=Time.get_ticks_usec()-mark59
		mark59=Time.get_ticks_usec()
		valid=WorkerThreadPool.wait_for_task_completion(check)==OK and accepted and decoded.get("social",false) and decoded.get("data")==state
		timings[3]+=Time.get_ticks_usec()-mark59
	else:
		valid=not _decode(payload).is_empty()
	mark59=Time.get_ticks_usec()
	if WorkerThreadPool.wait_for_task_completion(task)!=OK or not result.ok or not valid:
		return false
	timings[4]+=Time.get_ticks_usec()-mark59
	var dest = folder.path_join("%012d.sav" % (seq+1))
	if DirAccess.rename_absolute(tmp,dest) != OK:
		return false
	seq += 1
	failed = false
	var files = versions()
	for i in range(5, files.size()):
		DirAccess.remove_absolute(folder.path_join(files[i]))
	return true
