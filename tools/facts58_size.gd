extends "res://tests/ai573.gd"
# Prompt measurements only. No transport. Run against the same mature snapshot on each revision.
func run():
	DirAccess.make_dir_recursive_absolute(folder)
	var args=OS.get_cmdline_user_args()
	var g=World.new(args[0])
	var prompts=[]
	for pair in [["xia","还记得我们在溪谷一起研究过什么吗？只说亲历，不记得就直说。"],["wu","你在溪谷调查时亲眼见过哪两处痕迹？不确定就直说。"],["wu","白帆渡和鸣铃林各看见了什么？"],["tao","你还缺物资吗？"],["xia","我们上次一起做过什么？"],["xia","修复分流器是你亲眼见到还是听说的？"],["xia","能帮我去开绞盘吗？"],["xiu","你在白帆渡亲眼见过哪些痕迹？"]]:
		var p=client("measure"+str(prompts.size()))
		var ai=advisor(p)
		var result=ai.pool.ask(ai,g,pair[0],pair[1])
		check(result=="sent" and p.posts==1 and not ai.pending.is_empty(),"mock capture")
		if not ai.pending.is_empty():
			var body=JSON.parse_string(p.sent)
			var n=0
			for row in body.messages: n+=row.content.to_utf8_buffer().size()
			print("INPUT ",pair[0]," ",n," ",pair[1])
			prompts.append(ai.pending.context.duplicate(true))
		ai.free()
	if args.size()>1:
		var f=FileAccess.open(args[1],FileAccess.WRITE)
		f.store_string(JSON.stringify(prompts))
		f.close()
	quit(int(errors>0 or prompts.size()!=8))
