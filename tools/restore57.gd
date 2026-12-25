extends SceneTree
# Read an existing slot from a new process. All writes go to an isolated copy.
const World=preload("res://expedition.gd")
const AI=preload("res://ai.gd")
const Vault=preload("res://vault.gd")
var failures=0

func _initialize():
	Engine.max_fps=60
	call_deferred("run")

func ask(ai,g,id,line):
	var scene=g.wild.conversation(g,id)
	print("scene ",id," ",JSON.stringify(scene))
	if not ai.request_plan(id,g,line):
		print("FAIL no request ",id)
		failures+=1
		return
	var request=ai.pending.request_id
	while not ai.pending.is_empty():
		await process_frame
		ai.poll(g)
	if ai.last_receipt.get("request_id")!=request or ai.source!="cloud":
		print("FAIL ",request," ",id," ",ai.failure)
		failures+=1
		return
	print("live ",request," ",id," ",ai.last_action," ",ai.last_say)

func run():
	var args=OS.get_cmdline_user_args()
	var vault=Vault.new(args[0])
	var data=vault.restore()
	if data.is_empty() or vault.recovered:
		print("FAIL latest generation unreadable")
		quit(1)
		return
	var path="user://restore57-"+Crypto.new().generate_random_bytes(12).hex_encode()
	var copy=Vault.new(path)
	if not copy.write(data):
		quit(1)
		return
	var g=World.new(path)
	var s=g.s
	for key in ["world","clock","folk","skills","study","reach","wild","annals","sea","done"]:
		if data[key]!=s[key]:
			print("FAIL changed on load ",key)
			failures+=1
	print("generation=",vault.seq," world=",s.world," clock=",s.clock," ledger=",g.society.wealth(g)," shells=",g.People.shell_total(s))
	print("skills=",s.skills," slots=",s.study.slots," gear=",s.reach.gear," power=",s.power," team=",g.party.id(g)," xiu_memory=",s.folk.xiu.mem.size()," trust=",s.folk.xiu.trust," known=",s.folk.xiu.study.skills)
	print("journey ",JSON.stringify(s.wild.trails))
	if not g.save() or World.new(path).s.folk!=s.folk: failures+=1
	if "--live" in args:
		var ai=AI.new()
		root.add_child(ai)
		if not ai.configure("http://127.0.0.1:18155",OS.get_environment("MT_TEST_TOKEN")):
			quit(1)
			return
		var start=Time.get_ticks_msec()
		while ai.source=="checking" and Time.get_ticks_msec()-start<6000: await process_frame
		if ai.source!="configured" or ai.mode!="cloud" or ai.quota_calls<4:
			print("FAIL authorization or insufficient quota")
			quit(1)
			return
		# Matched-location fixture on the copied save, never move an actual player's NPC.
		for id in ["xiu","xia"]:
			g.guild.actor(s,id).pos=s.p.pos
		for id in ["xiu","xia"]:
			await ask(ai,g,id,"说说眼前的情况，你想做什么？")
		await ask(ai,g,"xiu","我们一起研究了什么？蓝沙脚印一定指向盐封织谱吗？")
		await ask(ai,g,"xiu","你准备去哪儿？")
		ai.invalidate()
	print("RESTORE57 failures=",failures)
	quit(int(failures>0))
