extends RefCounted
# A generation is visible only after readback and rename. No object decoding.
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
	if typeof(data) != TYPE_DICTIONARY or data.get("schema") != 1:
		return {}
	if not data.has_all(["world","p","x","pack","events","done","clock","monsters","mode"]):
		return {}
	return data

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
	file.store_buffer(digest(payload))
	file.store_buffer(payload)
	file.close()
	if read(tmp).is_empty():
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
