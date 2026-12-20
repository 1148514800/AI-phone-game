extends RefCounted
# A generation is visible only after readback and rename. No object decoding.
const East=preload("res://roaming.gd")
const Reach=preload("res://reach.gd")
var folder: String
var seq = 0
var recovered = false
var failed = false
var damaged = false

func _init(path = "user://journey"):
	folder = path
	DirAccess.make_dir_recursive_absolute(path)

func read(path):
	var bytes = FileAccess.get_file_as_bytes(path)
	if bytes.size() < 40:
		return {}
	var payload = bytes.slice(32)
	if digest(payload) != bytes.slice(0,32):
		return {}
	var data = bytes_to_var(payload)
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
	for m in data.monsters:
		if not m.has_all(["id","home","warn","aim","wet","frozen","guard","rush","thorn"]): return {}
	for e in data.events:
		if not e is Dictionary or not e.has_all(["id","pos","time","text","xia"]): return {}
	for shot in data.shots:
		if not shot is Dictionary or not shot.has_all(["pos","v","life"]): return {}
	if not Reach.valid(data): return {}
	if data.schema==3 and not validate_people(data): return {}
	if data.schema==3 and data.has("rules21") and not validate_rules(data): return {}
	if data.schema>=2:
		if not data.has_all(["power","spell_cd","spell_total","hunt_state","trip","hunt","hunt_target","task_id","ai_cool"]): return {}
		for key in ["skills","missiles","effects"]:
			if not data.get(key) is Array: return {}
		if not "fire" in data.skills or data.spell_total<=0: return {}
		for orb in data.missiles:
			if not orb is Dictionary or not orb.has_all(["kind","pos","dir","age","passed","target","power","range"]): return {}
		for e in data.effects:
			if not e is Dictionary or not e.has_all(["pos","span","ttl","kind","ray"]): return {}
	if data.sample and not data.paid and data.pack.count("frost")!=1: return {}
	if data.paid and ("frost" in data.pack or data.desk.count("frost")+data.xia_pack.count("frost")!=1): return {}
	return data

func validate_rules(d):
	if d.get("navigation") not in ["auto","story","person","team","hunt","quest","east"]: return false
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

func validate_people(d):
	if not d.get("folk") is Dictionary or not d.get("market") is Dictionary or not d.get("garden") is Dictionary: return false
	if d.garden.get("mode") not in ["","flow","keep","split"] or not d.garden.has_all(["lost","charted","clamp","mended","seal","route","relic","seed","switches"]): return false
	if d.garden.get("seed") not in ["","cut","full"] or d.garden.get("route") not in ["","seed","repair"] or not d.garden.switches is int: return false
	for k in ["lost","charted","clamp","mended","seal","relic"]:
		if not d.garden[k] is bool: return false
	for mob in d.monsters:
		if mob.id=="briar" and (not mob.has_all(["root_cd","root_warn","patch"]) or not mob.patch is Vector2 or not mob.root_cd is float or not mob.root_warn is float): return false
	var m=d.market
	if not m.has_all(["herbs","patch","owner","orders","commission","pocket","elixir","team","track","seq","season","due"]): return false
	if m.team!="" and (not m.team in ["shi","mi","wu","xia","tao"] or d.joined): return false
	if not m.pocket is Array or not m.patch is int or m.patch<0 or not m.herbs is int: return false
	for id in ["shi","mi","wu","xia","tao"]:
		var f=d.folk.get(id)
		if not f is Dictionary or not f.has_all(["actor","jobs","mission","at","revision","mem","known","bag","trust","trips","xp","tool","rations","coin","last","origin","phrase","mate","work","stuck","lost"]): return false
		if f.mission not in East.MISSIONS and f.mission not in ["","decline","sleep","survey","pipe","note","forage","supplies","watch","bridge","seed","botany","garden","supply","remedy"]: return false
		if not f.trust is Dictionary or not f.mate in ["","shi","mi"]: return false
		for k in ["mem","known","bag","jobs"]:
			if not f[k] is Array: return false
		if not East.valid(id,f,d.has("reach")): return false
		for j in f.jobs:
			if j not in East.MISSIONS and j not in East.JOBS and j not in ["meet","aid","buy","sleep","pair","cook","report","survey","pipe","note","forage","supplies","watch","bridge","seed","botany","garden","supply","remedy"]: return false
		for e in f.mem:
			if not e is Dictionary or not e.has_all(["place","serial","key","peer","time","result","source","weight"]) or not e.place is Vector2: return false
		for key in ["work","stuck","at","coin","xp","rations","revision","trips","harvest"]:
			if not f.has(key) or typeof(f[key]) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(f[key]): return false
		if id=="xia": continue
		var a=f.actor
		if not a is Dictionary or not a.has_all(["pos","hp","walk","look","hurt","swing","cast","cd"]): return false
		if not a.pos is Vector2 or not a.pos.is_finite() or not a.hp is int or not a.look is Vector2: return false
	return true

func digest(payload):
	var ctx = HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(payload)
	return ctx.finish()

func versions():
	var files = Array(DirAccess.get_files_at(folder)).filter(func(f): return f.ends_with(".sav"))
	files.sort()
	files.reverse()
	return files

func restore():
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

func write(state):
	failed = true
	if damaged:
		return false
	var tmp = folder.path_join("pending")
	var file = FileAccess.open(tmp,FileAccess.WRITE)
	if file == null:
		return false
	var payload = var_to_bytes(state)
	var ok=file.store_buffer(digest(payload)) and file.store_buffer(payload)
	file.close()
	if not ok or read(tmp).is_empty() or FileAccess.get_file_as_bytes(tmp).slice(32)!=payload:
		return false
	var dest = folder.path_join("%012d.sav" % (seq+1))
	if DirAccess.rename_absolute(tmp,dest) != OK:
		return false
	seq += 1
	failed = false
	var files = versions()
	for i in range(5, files.size()):
		DirAccess.remove_absolute(folder.path_join(files[i]))
	return true
