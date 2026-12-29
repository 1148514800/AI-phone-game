extends RefCounted
# Descriptions, costs and available actions are rebuilt when the player taps.
const LANDS={"town":["灯河镇",["pier","hall","smith","tutor","inn","gate"]],
	"wood":["鸣铃林",["campfire","reed","hive","mill","pond","steps"]],
	"deep":["沉钟地宫",["mouth","west","east","rift","bell","vault"]]}
const GIFTS={"arc":"第三击发出月弧剑气","shell":"每十秒格挡一次重击或飞刺","trail":"远离敌人加快脚步，采草翻倍","blade":"三连击末段多 14 伤害，返还 6 精力","guard":"每次受伤减少 4 点，至少受到 1 点伤害","lens":"攻击魔法少用 5 点精力"}
const REPORTS={"pump":"风轮复明","bell":"地下回声"}

func paid(g):
	var r=g.s.reach
	return r.task=="pump" and r.flow!="" or r.task=="bell" and r.rung

func stats(r):
	return "灯铢 %d    星草 %d    最近装备  %s"%[r.credit,r.herbs,{"blade":"鸣铁护手","guard":"蜡纹轻甲","lens":"星砂棱镜","arc":"月弧剑","shell":"晴岩甲","trail":"寻迹铃"}.get(r.worn,"未佩戴")]

func copy(g,page):
	var id=page.trim_prefix("way_")
	var b=g.reach
	var s=g.s
	var r=s.reach
	var title=b.SITES[id][1] if id in b.SITES else ""
	var opts=[]
	var lines=[]
	var first=b.SITES[b.order(r)[0]][1]
	var last=b.SITES[b.order(r)[1]][1]
	var item=b.SITES[b.need(r)][1]
	var flow={"":"风轮停转","wood":"林中星草复苏","town":"镇上灯火重燃"}[r.flow]
	var duty=REPORTS.get(r.task,"未接委托")
	if id in LANDS:
		for key in LANDS[id][1]:
			opts.append([b.SITES[key][1]+(" ✓" if key in r.seen else ""),"pin_"+key])
		if id=="wood" and "glade" in r.seen: opts.append(["隐树洞 ✓" if "far_glade" in s.done else "隐树洞","pin_glade"])
		if id=="town": lines=["铸造护具、拜师学法，或去公会接下镇民的委托。"]
		elif id=="wood": lines=["采星草、修风轮，穿过北边井梯可下地宫。"]
		else: lines=["回声碑刻着调律的秘密，东北封库等着钟响。"]
		lines.append("点选地点开始导航。沿路的车站可以快速往返。")
		opts.append(["返回总览","way_index"])
		return [LANDS[id][0]+"   /   选个去处",lines,opts]
	match id:
		"index":
			title="远行手册    /    世界 "+str(r.seed)
			lines=[stats(r),"东境委托    "+duty+(" · 可交付" if paid(g) else ""),"近况    "+flow+("   ·   沉钟已鸣" if r.rung else "   ·   地宫静默")]
			lines.append(r.news.back() if r.news else "折枝驿向北通雪园，向东沿山道可到灯河镇。")
			opts=[["灯河镇","way_town",1],["鸣铃林","way_wood"],["沉钟地宫","way_deep"],["折枝驿路牌","pin_post"],["装备与见闻","way_pack"],["追踪委托" if r.task!="" else "去灯河公会","pin_job"]]
		"pack":
			title="随身装备   /   "+str(r.regions.size())+" 处足迹"
			lines=[stats(r),GIFTS.get(r.worn,"在灯河镇找岚铎打造装备，也可以去森林深处寻宝。"),"余烬咒 · 火球命中回 8 精力" if r.book else "封库珍藏着一本失落的魔法书。"]
			for line in r.news.slice(-2): lines.append(line)
			for k in r.gear:
				if not g.study.equipped(g,"player",k): opts.append(["换上"+b.GEAR[k],"wear_"+k])
			opts.append(["装备栏","study_gear"])
			opts.append(["远行手册","way_index"])
		"post","pier","campfire","mouth":
			lines=["车站间可免费往返。营火与井底需先亲自到达。","正在交战或跟随领队时，无法搭车。"]
			if id=="campfire": lines.append("营火可补水和精力，身上少于两份时还可补粮。")
			for dest in b.STOPS:
				if dest==id or dest not in ["post","pier"] and dest not in r.seen: continue
				opts.append(["去"+b.SITES[dest][1],"ride_"+dest,1])
			if id=="campfire": opts.append(["靠火整备","far_rest"])
			opts.append(["远行手册","way_index"])
		"caravan": lines=["货车上的旧叶轮正好合用。不必再去取蜡和荧穗。"]; opts=[["改道去风轮泵","pin_mill"],["收好，继续赶路","close",1]]
		"hall":
			title="灯河公会   /   "+duty
			lines=[stats(r)]
			if "paid_pump" not in s.done: lines.append("风轮复明   修好林中水泵，自选供给方向。酬金 5。")
			if "paid_bell" not in s.done: lines.append("地下回声   鸣响沉钟，可智取或迎战。酬金 6。")
			if r.task!="":
				if paid(g): opts.append(["交付 · "+duty,"far_pay",1])
				else: opts.append(["继续追踪","pin_job",1])
				opts.append(["暂搁委托","far_pause"])
				lines.append("暂搁不丢进度。折枝驿的委托另行结算。")
			else:
				for k in REPORTS:
					if not "paid_"+k in s.done: opts.append([REPORTS[k],"take_"+k,1])
			if lines.size()==1: lines.append("两封回执都已盖印。沿途的灯火记录着你的选择。")
			var shortage=b.demand(g)
			if shortage!="":
				lines.append("铃禾收星草制药，一株 3 铢，药交给折枝驿。" if shortage=="medicine" else "山上缺行粮，捐两份给避风火塘，可领 3 铢。")
				opts.append(["供药 · 星草 1" if shortage=="medicine" else "补库 · 干粮 2","offer_"+shortage])
			opts.append(["远行手册","way_index"])
		"smith":
			lines=["岚铎  「我不打摆设。你要快刀，还是敢接一记重击？」",stats(r),"鸣铁护手 · 连斩末段加力回能   /   蜡纹轻甲 · 减伤"]
			for k in ["blade","guard"]:
				if k in r.gear: continue
				opts.append([b.GEAR[k]+" · 4 铢","buy_"+k])
				opts.append(["两草一矿换"+("护手" if k=="blade" else "轻甲"),"make_"+k])
			if not "trail" in r.gear: opts.append(["寻迹铃 · 4 铢","buy_trail"])
			if g.ore()>0: opts.append(["卖矿石 · 2 铢","far_ore"])
			opts.append(["换装","way_pack"])
		"tutor":
			lines=["铃禾  「听风别只听高处，林子里也藏着书。」",stats(r),"冰锥能冻结敌人，地脉可中断冲锋。查看术典了解进阶。"]
			if "gale" not in s.skills: opts.append(["学风刃 · 3 铢","learn_gale30"])
			if "bolt" not in s.skills: opts.append(["学连雷 · 3 铢","learn_bolt30"])
			if "spike" not in s.skills: opts.append(["学冰锥 · 3 铢","learn_spike30"])
			if "quake" not in s.skills: opts.append(["学地脉 · 3 铢","learn_quake30"])
			opts.append(["去月潭找书","pin_pond"])
			opts.append(["寻回声碑","pin_rift"])
		"inn":
			lines=["客栈备粮 %d，余款 %d 灯铢。住宿按库存补粮。"%[s.society.inn.food,s.society.inn.cash],stats(r),"镇灯重新亮起，住宿免费。" if r.flow=="town" else "住宿 1 灯铢，补生命、精力、水和行粮。"]
			opts=[["住宿整备","far_rest",1],["售草 · 2 铢","far_sell"],["买两份粮 · 1 铢","far_food"]]
		"gate":
			lines=["从营火出发，向西可找荧穗，向东是蜂巢。","水泵还缺"+item+"的材料。" if r.flow=="" else flow]
			opts=[["去营火","pin_campfire"],["去风轮泵","pin_mill"],["看地图","map"]]
		"reed","hive":
			lines=["星草可以卖给灯岸客栈，或带到铁匠铺以物换物。","修泵所需材料已经齐全。" if b.ready(g) else "风轮泵缺的是"+item+"的材料。"]
			opts=[["去风轮泵","pin_mill"],["找另一种材料","pin_"+b.need(r)]]
		"mill":
			if r.flow!="": lines=["风轮重新转动。"+flow+"。"]; opts=[["回公会","pin_hall"]]
			elif b.ready(g):
				lines=["一股水只能送往一处。修好后，夜潮也会退去。","送往镇上，点亮街灯，客栈永久免住宿费。","留在林中，星草加倍，采后恢复也更快。"]
				opts=[["点亮灯河镇","flow_town"],["浇灌鸣铃林","flow_wood"]]
			else:
				lines=["叶轮卡住了。要带来"+item+"的材料。","懂风刃也能清除淤积，山口旧货车上还有备件。"]
				opts=[["去"+item,"pin_"+b.need(r)],["月潭学风刃","pin_pond"],["找旧货车","pin_caravan"]]
		"pond":
			lines=["风刃能清除风轮上的淤积。","残页写着，越过东边山岩，最深的树洞里有星光。"]
			opts=[["东行探路","pin_glade"],["去风轮泵","pin_mill"]]
			if "far_glade" in s.done:
				lines[1]="树洞的星砂棱镜已取走，佩戴后施法省力。"
				opts[0]=["查看装备","way_pack"]
		"glade": lines=["失落的星砂棱镜已收入装备。","所有攻击法术消耗减少 5 点精力。"]; opts=[["查看装备","way_pack"]]
		"steps": lines=["井下的回声从两侧传来。听懂钟声，就不必惊动守兽。"]; opts=[["下到井底","pin_mouth"]]
		"rift":
			lines=["碑文    先叩"+first+"，再叩"+last+"。","调错会消去旧音。两声相和，守钟兽就会安睡。"]
			opts=[["追踪"+first,"pin_"+b.order(r)[0],1],["去沉钟","pin_bell"]]
		"west","east":
			lines=["回音    %d / 2"%r.tuned.size(),("先"+first+"，再"+last+"。") if "far_rift" in s.done else "西北回声碑留下了调律顺序。"]
			if r.tuned.size()<2 and not r.rung and not b.fallen(g): opts.append(["敲击音壁","far_tune",1])
			opts.append(["寻找回声碑","pin_rift"])
			opts.append(["追踪沉钟","pin_bell"])
		"bell":
			if r.rung: lines=["古钟响遍森林，东北封库已经打开。"]; opts=[["去封库","pin_vault",1]]
			elif b.fallen(g) or r.tuned.size()==2:
				lines=["两室共振，守钟兽已沉睡。" if r.tuned.size()==2 else "守钟兽已倒下。","敲响沉钟，唤醒山林里的旧灯。"]
				opts=[["敲响沉钟","far_ring",1]]
			else: lines=["守钟兽仍在看守古钟。","击倒它，或照回声碑的顺序调好两室。"]; opts=[["去寻碑文","pin_rift"],["迎战","close"]]
		"vault": lines=["余烬咒已记入法书。火球直接命中返还 8 精力。","另得 4 灯铢。可搭井底升降台回镇。"]; opts=[["前往升降台","pin_mouth"],["回公会","pin_hall"]]
	if not opts: opts=[["继续旅途","close"]]
	return [title,lines,opts]

func travel(g,where):
	if g.tales.member(g,"player"): return "小队正同行，走完委托或从公会离队再坐车"
	var s=g.s
	if g.enemy(s.p.pos,9)!=null or s.p.hp<=0 or s.roll>0 or s.lever!="" or s.p.hurt>0: return "先脱离战斗，站稳后再出发"
	var who=g.party.id(g)
	var a=g.party.member(g) if who!="" else null
	if a!=null:
		if not g.in_reach(a.pos,5) or a.hp<=0 or s.folk[who].jobs or s.folk[who].stance=="wait" or (s.joined and s.mode!="follow"): return "请先和跟随中的同伴会合，或走完领队的路线"
	var dest=g.reach.SITES[where][0]
	if not g.map.open(dest) or g.enemy(dest,7)!=null: return "终点有危险，先沿路清敌"
	s.p.pos=dest
	s.p.walk=false
	s.plan+=1
	if a!=null:
		a.pos=g.map.safe(dest+Vector2.RIGHT)
		s.folk[who].revision+=1
	var pin=s.reach.mark
	if pin==where or pin=="post" or pin=="pier": pin=""
	if s.navigation in ["east","auto"]:
		if where=="post" and pin=="" and s.reach.task=="":
			s.navigation="auto"
			s.reach.mark=""
		elif s.navigation=="east" or (s.market.track=="" and s.market.commission==""):
			g.reach.set_east(g,pin)
	s.reach.seen[where]=true
	return ""

func action(app,id):
	var g=app.g
	var s=g.s
	var r=s.reach
	var b=g.reach
	if id=="way_index":
		app.show_page(id)
		return true
	if not app.page.begins_with("way_") or id in ["close","map"]: return false
	if not copy(g,app.page)[2].any(func(row):return row[1]==id): return true
	if id.begins_with("way_"):
		app.show_page(id)
		return true
	var here=app.page.trim_prefix("way_")
	if here in b.SITES and (not g.in_reach(b.SITES[here][0],2.4) or s.p.hp<=0): return true
	var old=s.duplicate(true)
	var msg=""
	var unique=""
	var error=""
	var key=id.get_slice("_",1)
	match id.get_slice("_",0):
		"ride":
			error=travel(g,key)
			msg="抵达"+b.SITES[key][1]
		"pin":
			b.set_east(g,("" if r.task!="" else "hall") if key=="job" else key)
			msg="开始导航 · "+b.goal(g)[0]
		"take":
			r.task=key
			b.set_east(g)
			msg="接下"+REPORTS[key]+" · "+b.goal(g)[0]
		"offer":
			if key!=b.demand(g): return true
			if s.society.reserve<43+s.saga.event.get("purse",0):
				app.toast("公会已为讨伐预留赏金，稍后再来","")
				return true
			if key=="medicine":
				if r.herbs<1: error="需要一株鸣铃林的星草"
				else:
					r.herbs-=1
					s.market.medicine+=1
					msg="铃禾制药送到折枝驿 · 灯铢 +3"
			else:
				if s.food<2: error="还没备好两份干粮"
				else:
					s.food-=2
					s.camp_stock+=1
					msg="避风火塘库存增加 · 灯铢 +3"
			if error=="":
				if not g.society.draw(g,3):
					g.s=old
					g.guild.refresh(g)
					return true
				r.credit+=3
				r.supply_season=s.market.season
				b.news(g,msg)
		"flow":
			if not b.ready(g) or r.flow!="": return true
			r.flow=key
			if key=="wood":
				for i in r.crop: r.crop[i]=minf(r.crop[i],s.clock+78.0)
			r.alarm=0
			var m=g.by_id("tide")
			if m!=null: m.hp=0
			r.mark=""
			msg="灯河镇重新亮起，住宿免费" if key=="town" else "星草复苏，林中的补给更充足"
			unique="far_flow"
			b.news(g,msg)
		"wear":
			if g.enemy(s.p.pos,6)!=null: error="先脱离战斗再换装"
			else: g.study.equip(g,"player",key)
			msg="换上"+b.GEAR[key]
		"buy","make":
			if id.begins_with("buy"):
				if r.credit<4: error="需要 4 灯铢，可在铁匠铺卖矿"
				else:
					r.credit-=4
					g.supply.sale(g,"player","smith",key,4)
			elif g.ore()<1 or r.herbs<2: error="需要两株星草、一块矿石"
			else:
				r.herbs-=2
				s.pack.erase(s.pack.filter(func(k):return k!="frost")[0])
			if not error: g.study.equip(g,"player",key)
			msg="装备"+b.GEAR[key]
		"learn":
			if r.credit<3: error="学费还差 %d 灯铢"%(3-r.credit)
			else:
				r.credit-=3
				msg=b.learn(g,key.trim_suffix("30"))
				g.supply.sale(g,"player","tutor",key.trim_suffix("30"),3)
		"far":
			match key:
				"pay":
					if not paid(g): return true
					unique="paid_"+r.task
					var amount=5 if r.task=="pump" else 6
					if not g.society.draw(g,amount,true): return true
					r.credit+=amount
					msg=REPORTS[r.task]+"交付 · 灯铢 +"+str(amount)
					r.task=""
					r.mark=""
					b.news(g,msg)
				"pause":
					r.task=""
					r.mark=""
					msg="已暂搁，进度保留"
				"ring":
					if r.rung or (not b.fallen(g) and r.tuned.size()!=2): return true
					r.rung=true
					r.mark="vault"
					msg="钟声穿过树林 · 东北封库已开"
					unique="far_ring"
					b.news(g,msg)
				"tune":
					if b.fallen(g): error="已打倒守钟兽，可以直接鸣钟"
					elif b.order(r)[r.tuned.size()]!=here:
						r.tuned=[]
						r.mark="rift"
						msg="音律消散 · 去西北查回声碑"
					else:
						r.tuned.append(here)
						r.mark=b.order(r)[1] if r.tuned.size()==1 else "bell"
						msg="第一声回响 · 去"+b.SITES[r.mark][1] if r.tuned.size()==1 else "双室共鸣 · 守钟兽沉睡"
						if r.tuned.size()==2:
							var m=g.by_id("deep_bell")
							if m!=null: m.hp=0
						b.news(g,msg)
				"sell":
					if r.herbs<=0: error="还没有星草，去鸣铃林找闪光点"
					elif s.society.inn.cash<2: error="客栈周转不足，留着星草"
					else:
						r.herbs-=1
						s.society.inn.bought+=1
						s.society.inn.cash-=2
						r.credit+=2
						msg="售出星草 · 灯铢 +2"
				"ore":
					if g.ore()<1 or not g.supply.purchase(g,"smith",2):
						app.toast("铁铺暂时无法收矿，等下一炉","")
						return true
					s.pack.erase(s.pack.filter(func(k):return k!="frost")[0])
					r.credit+=2
					msg="出售矿石 · 灯铢 +2"
				"food":
					if r.credit<1: error="需要 1 灯铢"
					elif s.society.inn.food<2: error="粮食已售罄，等待补给"
					else:
						r.credit-=1
						s.society.inn.cash+=1
						s.society.inn.sales+=1
						s.society.inn.food-=2
						s.society.inn.served+=2
						s.food+=2
						msg="购得两份干粮"
				"rest":
					if g.enemy(s.p.pos,7)!=null: error="先清除附近的敌人"
					elif here=="campfire":
						s.energy=100.0
						s.p.hp=maxi(62,s.p.hp)
						s.water=3
						g.party.rest(g,true)
						if s.clock>=r.meal and s.food<2:
							s.food+=1
							r.meal=s.clock+90.0
						msg="营火整备 · 精力和水囊已满"
					elif r.flow!="town" and r.credit<1: error="客栈还需 1 灯铢，林中营火免费"
					else:
						if r.flow!="town":
							r.credit-=1
							s.society.inn.cash+=1
							s.society.inn.sales+=1
						var previous=s.food
						g.replenish()
						s.food=mini(s.food,previous+s.society.inn.food)
						s.society.inn.served+=s.food-previous
						s.society.inn.food-=s.food-previous
						msg="休整完毕，补充生命和行粮"
	if error!="":
		app.toast(error,"")
		return true
	if msg=="": return true
	if g.commit(old,unique,msg,g.together()):
		if id.begins_with("ride_"): app.ai.invalidate()
		app.hud.route_time=-1.0
		app.show_page("")
	return true
