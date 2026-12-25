extends SceneTree
# Runs the actual 2D scene in an isolated save folder. A test operator sends
# taps/holds via an atomic JSON file. Never issue world actions directly.
# In Movie Maker a console focus change must not open the pause menu.
# Godot broadcasts notifications to base classes even when subclassed.
# Use an in-memory copy in the test only. No build or save is altered.
func capture_script():
	var script=GDScript.new()
	var source=FileAccess.get_file_as_string("res://main.gd")
	script.source_code=source.replace("func _notification(what):","func _notification(what):\n\tif what==NOTIFICATION_APPLICATION_FOCUS_OUT: return")
	assert(script.reload()==OK)
	return script

var app
var out
var frames=0
var presses=[]
var seen={}
var dispatch_ms=-1
var queue=[]
var until=0
var last=""
var start=0
var real=false
var preview=false
func _initialize(): call_deferred("run")

func touch(id,pos,pressed):
	var e=InputEventScreenTouch.new()
	e.position=pos
	e.index=id
	e.pressed=pressed
	root.push_input(e,true)

func released():
	for i in presses.size(): touch(i,presses[i],false)
	presses.clear()

func apply(row):
	print("input ",frames," ",JSON.stringify(row))
	until=frames+maxi(1,roundi(row[0]*30))
	if row.size()==1: return
	if row[1] is String:
		for hit in app.hud.hits:
			if hit[1]==row[1] or (row[1]=="story_open" and hit[1]=="story_aid"):
				presses.append(hit[0].get_center())
				touch(0,presses[0],true)
				return
		print("missing tap ",row[1])
		if app.page!="" and row[1] not in ["close","watch_end"]:
			queue.push_front([.2,"close"])
		return
	var base=Vector2(row[1],row[2])
	presses.append(base)
	touch(0,base,true)
	if row.size()>=5:
		var e=InputEventScreenDrag.new()
		e.index=0
		e.position=base+Vector2(row[3],row[4])
		root.push_input(e,true)
	if row.size()>=7:
		presses.append(Vector2(row[5],row[6]))
		touch(1,presses[1],true)

func model_choice(id,kind,choice,origin,words):
	var f=app.g.s.folk[id]
	print("choice ",frames," ",origin," ",id," ",kind," ",choice," ",words," goal=",f.mind.goal," queue=",f.mind.todo)

func read_input():
	if not FileAccess.file_exists(out+"/touch.json"): return
	var data=JSON.parse_string(FileAccess.get_file_as_string(out+"/touch.json"))
	DirAccess.remove_absolute(out+"/touch.json")
	if data is Dictionary and data.get("replace") is Array:
		queue=data.replace
		until=frames
	elif data is Array: queue.append_array(data)

func monitor():
	var s=app.g.s
	if s.annals.serial>seen.get("_seq",0):
		for t in s.annals.pages:
			for e in t.events:
				if e.seq>seen.get("_seq",0): print("event55 ",frames," ",JSON.stringify([t.id,t.kind,t.ids,e]))
		seen["_seq"]=s.annals.serial
	# Limit this QA run across both automatic lanes. Player speech keeps priority.
	if real and app.ai.pool and app.ai.pool.plan_times:
		var stamp=app.ai.pool.plan_times.back()
		if dispatch_ms!=stamp:
			dispatch_ms=stamp
			app.ai.pool.quiet_until=maxi(app.ai.pool.quiet_until,stamp+23500)
	for ev in app.ai.outcomes:
		if not ev.id in seen:
			seen[ev.id]=true
			print("http ",frames," ",ev.id," ",ev.actor," ",ev.kind," ",ev.http," ",ev.reason," ",ev.ms,"ms")
	for id in s.folk:
		var f=s.folk[id]
		var m=f.mind
		if f.arc.version!=seen.get(id+"-goal",0):
			seen[id+"-goal"]=f.arc.version
			print("objective ",frames," ",id," ",JSON.stringify(f.arc))
		if m.version==seen.get(id,0): continue
		seen[id]=m.version
		print("step ",frames," ",id," ",m.source," #",m.version," pending=",m.todo," ",m.past.slice(-2)," done=",m.completed," failed=",m.failed)
	if frames%150==0 or last!=app.page:
		last=app.page
		print("view ",frames," sec=",snapped(s.clock,.1)," ",app.page," pos=",s.p.pos," team=",app.g.party.id(app.g)," hp=",s.p.hp," food=",s.food," credit=",s.reach.credit)
		if frames%900==0:
			print("ledger ",app.g.society.wealth(app.g)," shells ",app.g.People.shell_total(s))

func still():
	root.get_texture().get_image().save_png(out+"/next.png")
	DirAccess.rename_absolute(out+"/next.png",out+"/view.png")
	var buttons=[]
	for hit in app.hud.hits: buttons.append(str(hit[1])+str(hit[0].get_center()))
	var f=FileAccess.open(out+"/buttons.txt",FileAccess.WRITE)
	f.store_string(str(frames)+" "+app.page+" "+" ".join(buttons))
	f.close()

func run():
	var args=OS.get_cmdline_user_args()
	out=args[1]
	real="model" in args
	preview="preview" in args
	var total=int(args[2])*30
	var path="user://play55-"+Crypto.new().generate_random_bytes(9).hex_encode()
	DirAccess.make_dir_recursive_absolute(path)
	if args[0]!="fresh":
		var file=FileAccess.open(path+"/000000000001.sav",FileAccess.WRITE)
		file.store_buffer(FileAccess.get_file_as_bytes(args[0]))
		file.close()
	# main.tscn is a single scripted Node2D. Install the capture script
	# before allocating any of main.gd's owned nodes.
	app=capture_script().new()
	app.name="SnowGarden"
	app.snapshot_path=path
	root.add_child(app)
	app.g.council.applied.connect(model_choice)
	if real:
		# Let the desktop focus events settle before opening the socket.
		for warmup in 12:
			await process_frame
			OS.delay_msec(28)
		app.link.begin(app.ai,"http://127.0.0.1:18155",OS.get_environment("MT_TEST_TOKEN"),false)
		while app.ai.source=="checking": await process_frame
		if not app.ai.supports_agents or not app.ai.supports_goals or app.ai.model_name!="deepseek-flash":
			print("cannot connect ",app.ai.status_text())
			app.free()
			quit(2)
			return
	print("play backend=",app.ai.model_name if real else "offline"," preview=",preview)
	var initial_clock=app.g.s.clock
	start=Time.get_ticks_usec()
	while frames<total:
		await process_frame
		if "focus" in args and app.paused:
			print("simulate desktop focus in ",frames)
			app._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
		if frames>=until: released()
		monitor()
		if (preview and frames>=until and not queue) or (not preview and frames%45==0):
			still()
		read_input()
		while preview and frames>=until and not queue:
			OS.delay_msec(80)
			DisplayServer.process_events()
			read_input()
		if frames>=until and queue:
			var row=queue.pop_front()
			if row.size()==0: break
			apply(row)
		frames+=1
		if not preview:
			var gap=start+int(frames*1000000.0/30)-Time.get_ticks_usec()
			if gap>0 and "fast" not in args: OS.delay_usec(gap)
	released()
	var g=app.g
	var archive=FileAccess.open(out+"/society.json",FileAccess.WRITE)
	archive.store_string(JSON.stringify(g.s.annals,"  "))
	archive.close()
	var ok=g.save()
	print("annals55 ",g.s.annals.serial," valid=",g.Social.valid(g.s))
	var reload=preload("res://expedition.gd").new(path)
	print("player_events ",g.s.done.keys())
	print("finish56 ",JSON.stringify(g.s.get("wild",{})))
	print("end frames=",frames," wall_ms=",(Time.get_ticks_usec()-start)/1000," world_sec=",g.s.clock," ledger=",g.society.wealth(g)," shells=",g.People.shell_total(g.s)," save=",ok," reload=",reload.s.folk==g.s.folk)
	ok=ok and reload.s.annals==g.s.annals and g.s.clock>initial_clock and reload.s.folk==g.s.folk
	app.ai.invalidate()
	root.remove_child(app)
	app.free()
	await process_frame
	quit(int(not ok))
