extends RefCounted
const C=preload("res://coast.gd")
const F=preload("res://tidefolk.gd")
const BACK=["回海图","sea_book"]
const CLOSE=["回到旅途","close"]
const PLOT=["空船归港","取一撮月盐","为帆染色","点亮南灯","追上北潮","天仪与螯母","报平安","潮声还在"]
static func copy(g,id):
	var s=g.s
	var c=s.sea
	var r=g.sea
	var op=id.trim_prefix("sea_")
	var pursue=["追踪委托","sea_pin",1]
	var options=[pursue,["追踪渡船","sea_pin"+("port" if s.p.pos.x>76 else "ship")],["灯河盐栈","sea_pintrade"],["岛上来信","sea_log"],["船社人物","sea_crew"],["行装与航线","sea_gear"]]
	match op:
		"book":
			return ["潮绫海图   /   "+PLOT[c.stage]+"   ·   "+F.WEATHER[F.weather(s)],["“雪从海上来，信却寄往山顶。”","折枝驿南渡船往返白帆渡，灯河盐栈有步行栈桥。",r.hint(g) if c.pin=="" else "已标记"+C.SITES[c.pin][1]+"，点追踪委托恢复。","月盐 × %d    灯河收价 %d 灯铢    已运 %d 包"%[c.salt,r.price(g),c.sales]],options]
		"gear":
			var opts=[BACK,["跟随雪园主线","sea_off"],["沉书礁","sea_pincache"],["潮汐志","sea_codex"]]
			if c.cape: opts.append(["卸下披肩" if c.wear else "穿上披肩","sea_wear",1])
			return ["海风行装",["退潮  ·  18 精力，冷却 %d 秒。震住小怪并浸湿敌人。"%(3 if s.done.has("sea_codex") else 4) if c.stage>=3 else "祭织屋的人知道让海水退去的方法。",("潮绫披肩   /   "+("穿戴中" if c.wear else "已收起")+"   ·   飞刺伤害减 4，可配护甲。") if c.cape else "潮绫披肩   /   完成祭织屋的委托可得。","灯河修泵后，盐船能多运一包，盐价也会改变。","白帆渡向东有米汤摊，能恢复生命与精力。"],opts]
		"codex":
			var lines=[]
			var parts={"空心灯芯":"灯火曾为潜水的孩子送气。","双潮刻度":"天仪每转一次，山顶就落一场雪。","盐封织谱":"先人把航道织在帆上，以免大雾吞船。"}
			for key in parts:
				lines.append(F.CREW[c.known[key]][0]+"抄录 · "+parts[key] if c.known.has(key) else "缺页 · 等待岛民勘察"+key)
			var bound=s.done.has("sea_codex")
			lines.append("已合订 · 退潮冷却三秒" if bound else "集齐三页、救出船员并领到披肩，即可合订。")
			return ["潮汐志   /   旅人与岛民合著",lines,[BACK]+([["合订潮汐志","sea_bind",1]] if not bound and c.archive and c.stage==7 and c.known.size()==3 else [])]
		"log":
			var rows=c.journal.slice(r.history,r.history+5)
			return ["岛上来信   /   第 %d 页"%(1+r.history/5),rows,[["较早","sea_older"],BACK,["较新","sea_newer"]]]
		"crew":
			var i=r.index
			var a=g.People.island(s,i)
			var t=F.CREW[i]
			var j=a.trust.find(a.trust.max())
			var loc=g.map.area(s.folk[a.identity].actor.pos) if not g.People.on_duty(g,a.identity) else C.SITES[a.dest][1]
			var friend=F.CREW[j][0]+" · "+str(a.trust[j]) if a.trust[j] else "暂无"
			return ["%s   /   %s   ·   %d / 4"%[t[0],a.job,i+1],[t[1]+"。想"+t[2]+"。","行踪 · "+loc+"    历练 %d   盐贝 %d   好友 "%[s.folk[a.identity].xp,a.coin]+friend,("退潮术已学会" if a.skill else "正在研习")+"   ·   "+("、".join(a.clues) if a.clues else "还没有线索"),"近况    "+(a.memory[0] if a.memory else t[5]),"船社    "+(c.name+"  %d 人  公款 %d 贝"%[c.club.size(),c.fund] if c.name else "来往两次、彼此信任后会合资"),"织校 %d/12 户   ·   盐栈 %d 包   船队到港 %d 次"%[c.pupils,c.stock,c.ships]],[BACK,["岛上来信","sea_log"],["下一位","sea_next",1]]]
		"ship","port":
			return ["白帆渡   /   "+("出海" if op=="ship" else "归山"),["这里的人不把死者的名字刻上石头。","他们把名字织在帆上，等风带着帆回家。",{"beacon":"风旗台又亮了。守渡人正照着你的灯信练习回灯。","chart":"你摹下的暗流线，守渡人已记在出海图上。"}.get(g.voyages.done(s,"post"),"三艘船空着回来。白帆上结了雪，水手却没了踪影。"),"渡船免费，同行伙伴请一起靠岸。"],[["海图","sea_book"],["前往白帆渡" if op=="ship" else "返回折枝驿","sea_board",1]]]
		"loom":
			match c.stage:
				0: return ["祭织屋   /   帆上的空白",["一位老妇把一块帆布举到窗前。没有名字。","“我女儿在船上。还有两个孩子。你看，布是干的。”","“山上拦住了水，潮也开始倒着走。”","“带包东边的月盐回来。染过盐，白布才肯说话。”"],[CLOSE,["我去找月盐","sea_begin",1]]]
				2: return ["祭织屋   /   显影",["盐粒化开，三个人的笔迹浮到帆上。","“我们去了沉书礁。别派船来。先让天仪停下！”","“古人用双灯校准潮汐。第一盏在盐田北边。”","在南灯前施「退潮」，22 秒内北行，对北灯再施一次。","退潮消耗 18 精力，能破盐甲。"],[["染帆学退潮","sea_learn",1]]]
				6: return ["祭织屋   /   来自书房的火光",["礁上点起了三盏火。一大两小，都还活着。","“天仪重新走动了。这是我们织给你的披肩。”", "今后织校会教大家读潮。" if c.ending=="school" else "今后船队会把多晒的盐送到灯河。","海图的行装页里，可以合订潮汐志了。" if c.archive else "想知道他们为何离船？去东边的沉书礁看看。"],[["披上潮绫","sea_award",1]]]
			return ["祭织屋   /   旧织机",["“第一根经线通雪山，最后一根落在海里。”",r.hint(g)],[CLOSE,pursue]]
		"pool":
			var left=ceili(c.harvest-s.clock)
			return ["月盐田",["退潮留下了半透明的结晶。妇人用小竹耙拢盐。","下一次结晶还需 %d 秒"%left if left>0 else "盐能显出旧帆上的笔迹，也能送去灯河。"],([CLOSE] if left>0 else [["收月盐","sea_salt",1]])+([["寄信卖盐","sea_mail",1]] if c.archive and not s.done.has("sea_mail") and c.salt>int(c.stage==2) else [])]
		"first","second":
			if c.stage==7 and s.done.has("rune_"+op):
				return [C.SITES[op][1],["这处灯纹已拓进旅行手记。",r.hint(g)],[CLOSE]]
			if c.stage==7: return [C.SITES[op][1],["灯托上刻着与雪园相同的双环。","分别拓下南北灯纹，带到天仪比对。"],[CLOSE,["拓印灯纹","sea_"+op,1]]]
			return ["双灯龛   /   %s"%C.SITES[op][1],["“日出照南，潮涨照北。”","回到路上，在灯旁按退潮，两次施法相隔别超过 22 秒。" if c.stage>=3 else "祭织屋还保存着让灯亮起的织谱。"],[CLOSE,pursue]]
		"sail":
			if c.stage==7:
				if s.done.has("rune_sail"): return ["潮织天仪",["两道刻痕合成了一圈。","水声从旧渠里传来，正往雪园去。"],[CLOSE]]
				if not s.done.has("rune_first") or not s.done.has("rune_second"):
					return ["潮织天仪",["两圈刻痕还没有合拢。","沿桥往西，去"+("南" if not s.done.has("rune_first") else "北")+"灯龛拓印。"],[CLOSE]]
				if g.by_id("reef_mother").hp>0:
					return ["潮织天仪",["两张拓印都齐了，可螯母还压着旧渠。","回到栈桥，靠近螯母施「退潮」震开盐甲。","趁甲壳裂开，用火球和剑击退它。"],[["返回战斗","close",1]]]
				return ["潮织天仪",["灯纹合拢，旧渠已畅通。"],[CLOSE,["校准天仪","sea_sail",1]]]
			if c.stage!=5 or g.by_id("reef_mother").hp>0: return ["潮织天仪",["旧轴空转，海水顺着织线蒸腾。",r.hint(g)],[CLOSE,pursue]]
			return ["潮织天仪   /   只剩一根经线",["原来天仪一直在给雪园送水，连船也被吸进了逆流。","切断旧线，失踪的水手就能回来。","接去织校，学徒会加快生产，满六户后给驿站送药。","接去盐田，岛民和你能采更多盐，盐船出价更高。","一旦织入，就不能拆下。"],[CLOSE,["开织校","sea_school"],["引去盐田","sea_fleet"]]]
		"trade":
			var sale=c.salt>int(c.stage==2)
			return ["灯河盐栈   /   灯铢 %d"%s.reach.credit,["“火塘的肉要腌过，才能带着翻山。”","月盐 %d 包  ·  每包收 %d 灯铢"%[c.salt,r.price(g)],"给祭织屋的那包会留在背包。" if c.stage==2 else "栈桥向东一直走就是白帆渡。"],[CLOSE,["追踪盐田","sea_pinpool"]]+([["卖一包","sea_sell",1]] if sale else [])]
		"well": return ["白帆渡   /   米汤摊",["老船工给碗里捏了一点海盐。","再等 %d 秒开锅"%ceili(c.rest-s.clock) if c.rest>s.clock else "免费喝一碗热米汤，恢复生命和精力。"],[CLOSE] if c.rest>s.clock else [["喝米汤","sea_eat",1]]]
		"cache":
			if g.by_id("reef_eel").hp>0: return ["沉书礁",["纸窗后传来急促的拍打声。","先赶走盘踞在门前的刺鳗！"],[CLOSE]]
			return ["海底书房   /   船员的信",["“我们跳进水里去捞那些书。是潮水把我们推了上来。”","两个孩子正忙着把湿透的书页一张张晾开。","每一页都是一个人的生平，最后一页还没写完。"],[CLOSE] if c.archive else [["把信送上邮船","sea_read",1]]]
		"busy": return ["暂时办不到",["上船前先脱离战斗、结束运单和小队任务，等同行者靠岸。","若盐栈拨款不足，等新的货款入账后再来。"],[CLOSE]]
	if op.begins_with("talk"):
		var i=int(op.right(1))
		var a=g.People.island(s,i)
		var t=F.CREW[i]
		var f=s.folk[a.identity]
		if g.Agent.invitation(g,a.identity):
			var site=C.SITES[f.mind.outing][1]
			return [t[0]+"   /   一封邀约",["我想去"+site+"核对一份旧拓印。","愿意陪我去一趟吗？也许还能补上潮汐志的缺页。","到达后一起清理附近威胁，查对灯纹或织谱。","拒绝后我也会自己继续。"],[CLOSE,["答应同行","sea_yes"+str(i),1],["改日再约","sea_no"+str(i)]]]
		if f.mind.mode=="shore":
			return [t[0]+"   /   "+a.job,[g.Agent.Goals.summary(g,a.identity)+"  "+f.mind.goal.left(16),"接下来 · "+g.Agent.describe(g,a.identity,f.mind.todo).left(32),"最近 · "+(f.mind.past.back() if f.mind.past else "还在摸索"),"体力 %d   ·   盐贝 %d   ·   月盐 %d"%[a.effort,f.shells,a.salt]],[CLOSE,["商量同行","folk_"+a.identity,1]]+([["分一份干粮","sea_friend",1]] if s.food>0 else [])]
		return [t[0]+"   /   "+a.job,[t[5],"我想"+t[2]+"。",("上回，"+a.memory[0]+"。" if a.memory else "等我跑完这一趟，再来跟你讲。"),"正往"+C.SITES[a.dest][1]+"   ·   一同歇脚 %d 次"%a.bond],[CLOSE,["商量同行","folk_"+a.identity,1]]+([["分一份干粮","sea_friend",1]] if s.food>0 else [])]
	return ["潮声",[],[CLOSE]]
