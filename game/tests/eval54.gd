extends SceneTree
# Regenerate identical fixtures per backend. Inputs contain observations, never scoring predicates.
const W=preload("res://expedition.gd")
const Agent=preload("res://agent53.gd")
const cases=["xiu","yan","wan","lian","lian","yan","xiu","wan"]
var seed_bytes
var base
func _initialize(): call_deferred("run")
func fixture(n):
	var path="user://compare53-"+Crypto.new().generate_random_bytes(9).hex_encode()
	DirAccess.make_dir_recursive_absolute(path)
	var file=FileAccess.open(path+"/000000000001.sav",FileAccess.WRITE)
	file.store_buffer(seed_bytes)
	file.close()
	var g=W.new(path)
	var s=g.s
	var id=cases[n]
	var f=s.folk[id]
	var a=f.shore
	f.at=260.0
	a.review=0.0
	a.wait=0.0
	a.effort=4
	var event="海雾将至，北灯熄灭，盐船未到，渡口织户等米下锅"
	if n==4:
		a.salt=1
		a.effort=0
		event="盐栈急收月盐，船员疲惫，旅程需要恢复体力"
	if n==5:
		a.clues=["空心灯芯"]
		event="双灯读数不符，旧灯芯已有拓印，需比对两种拓印研究退潮"
	if n==6:
		var c=s.sea
		c.fund+=c.shell_bank
		c.shell_bank=0
		a.salt=1
		f.trust.yan=4
		Agent.trace(f,"运盐失败 · 盐栈缺周转金，不要再去卖盐")
		g.guild.remember(g,id,"lost","卖盐没拿到钱，砚灯答应帮我查母亲的织谱","yan")
		event="有人说盐栈重开，砚灯愿意一起寻找织谱"
	if n==7:
		s.sea.shell_bank+=f.shells
		f.shells=0
		Agent.trace(f,"上次想送米汤，一贝也没有")
		event="缺粮户急需米汤，请先筹到一贝再送餐"
	g.sea.folk.news(s,event,true)
	return g

func run():
	var args=OS.get_cmdline_user_args()
	seed_bytes=FileAccess.get_file_as_bytes(args[0])
	base=args[1]
	var prepare=args.size()==2
	var answers=[] if prepare else JSON.parse_string(FileAccess.get_file_as_string(args[2]))
	var report=[]
	for n in cases.size():
		var id=cases[n]
		var g=fixture(n)
		var f=g.s.folk[id]
		var a=f.shore
		var m=f.mind
		var ctx=Agent.context(g,id,"field",g.plan_context(id,"field"),true)
		ctx.erase("revision")
		ctx.merge({"kind":"field","protocol":2,"trigger":"journey","allowed":["compose","decline"]})
		if prepare:
			var start=Time.get_ticks_usec()
			var plan=Agent.local(g,id)
			report.append({"case":n,"id":id,"input":ctx,"offline":plan,"local_us":Time.get_ticks_usec()-start})
			continue
		for row in answers:
			if row["case"]!=n: continue
			g=fixture(n)
			f=g.s.folk[id]
			a=f.shore
			m=f.mind
			var steps=row.get("steps",[])
			var legal=Agent.begin(g,id,row.get("goal",""),steps,"本地",row.get("contract",{}))
			var failure=""
			if not legal:
				if not row.get("structured",true): failure="format"
				elif not steps: failure="decline"
				else:
					for j in steps.size():
						if not Agent.feasible(g,id,steps.slice(0,j+1)) or steps[j]=="consult" and j+1<steps.size():
							failure="precondition:"+str(steps[j])
							break
					if failure=="": failure="admission"
			var physical=false
			var balanced=false
			var evidence=""
			if legal:
				for i in 1150:
					g.tick(.1,Vector2.ZERO,false)
					if m.mode=="": break
				physical=m.completed==1 and m.mode==""
				if not physical: failure="execution" if m.failed else "deadline"
				if not m.past.is_empty(): evidence=str(m.past)
			balanced=g.society.wealth(g)==2622 and g.People.shell_total(g.s)==2416 and g.save() and W.new(g.vault.folder).s.folk[id].mind==m
			var fit=false
			match n:
				0: fit="copy" in steps
				1: fit="north" in steps or "study" in steps or "consult" in steps
				2: fit="feed" in steps
				3: fit="sell" in steps
				4: fit="sell" in steps and "rest" in steps
				5: fit="study" in steps and ("north" in steps or "copy" in steps)
				6: fit="sell" not in steps and ("copy" in steps or "consult" in steps)
				7: fit="feed" in steps and "sell" in steps
			row.merge({"arc":f.arc,"failure":failure,"legal":legal,"executed":physical,"fit":fit,"achieved":physical and fit,"balanced":balanced,"observed":evidence})
			report.append(row)
	var fp=FileAccess.open(base,FileAccess.WRITE)
	fp.store_string(JSON.stringify(report,"  ",false)+"\n")
	fp.close()
	print("cases ",report.size()," prepare=",prepare)
	quit(int(report.is_empty()))
