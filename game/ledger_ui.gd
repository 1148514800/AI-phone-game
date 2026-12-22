extends RefCounted
# The book remembers only what is selected. Every tap submits an order or
# organisation id to the world, never a row number, price or reward.
const TABS={"orders":"运单","market":"商号行情","books":"账目","groups":"行会","careers":"人物生涯"}
const GOODS=["ore","type","book","meal"]
const COLORS={"ore":Color("9ddaf5"),"type":Color("ffb281"),"book":Color("c4b6ff"),"meal":Color("ffda85")}
const STAGE={"open":"待承接","pickup":"待取货","carry":"送货中"}
const SURFACE=Color("193e49")
const RULE=Color("88cfc440")
const JADE=Color("83e7c7")
const GOLD=Color("ffd385")
var tab="orders"
var page=0
var selected=0
var who="shi"
var journal="public"
var browse=false
var confirm=""
var hint=""

func orders(g):
	var mine=[]
	var open=[]
	var taken=[]
	for order in g.s.econ.orders:
		if "player" in order.crew: mine.append(order)
		elif order.stage=="open": open.append(order)
		else: taken.append(order)
	return mine+open+taken

func focus_order(g,key):
	var rows=orders(g)
	if rows.is_empty():
		selected=0
		page=0
		return
	var index=0
	for j in rows.size():
		if rows[j].id==key: index=j
	selected=rows[index].id
	page=index/4

func action(app,id):
	var g=app.g
	if not g.s.has("econ"): return true
	var op=id.trim_prefix("ledger_")
	var request=confirm
	hint=""
	confirm=""
	if id=="ledger":
		tab="orders"
		journal="public"
		browse=false
		who="shi"
		focus_order(g,g.s.society.pin)
	elif app.page!="ledger": return true
	elif op in TABS:
		tab=op
		page=0
		browse=false
		if tab=="orders": focus_order(g,selected)
	elif op in ["prev","next"]:
		page=maxi(0,page+(1 if op=="next" else -1))
		if tab=="orders":
			var rows=orders(g)
			if rows.size()>page*4: selected=rows[page*4].id
	elif op in ["public","clubs","news","paid"]:
		tab="books"
		journal="clubs" if op=="news" else op
		page=0
	elif op=="browse":
		browse=not browse
		page=0
	elif op.begins_with("row_"):
		tab="orders"
		focus_order(g,int(op.trim_prefix("row_")))
	elif op.begins_with("person_"):
		who=op.trim_prefix("person_")
	elif op in ["leave","cancel"]:
		confirm=op
	elif op!="back":
		if op=="confirm":
			if request=="": return true
			op=request
		var key=op.get_slice("_",0)
		app.remaining=0.0
		if not g.society.command(g,op):
			hint={
				"invite":"对方暂时无法入会，请确认距离、信任和行程。",
				"join":"暂时无法加入，请查看成员名额和当前运单。",
				"invest":"捐入团费需有 1 灯铢。",
				"leave":"请先完成承运中的运单再离开。",
				"cancel":"已取货，需回到发货处才能撤单。",
				"watch":"先离开危险区域，再旁观货队。",
				"take":"一次只能接一单，讨伐小队成员需先离队。"
			}.get(key,"暂时无法操作，检查运单与所在位置。")
			if app.remaining>0: hint=app.message
		elif key in ["take","pin","watch","handoff"]:
			app.hud.route_time=-1.0
			app.show_page("")
			if key=="watch": app.remaining=0.0
			return true
		else:
			browse=false
			page=0
			hint={"found":"已创建行会，邀请身边的旅人吧。","invite":"新成员已入会。","join":"已加入行会。","leave":"已离开行会。","invest":"已捐入 1 灯铢。","cancel":"运单已撤销。"}.get(key,"")
			if key=="cancel": focus_order(g,0)
	app.show_page("ledger")
	return true

func route_line(g,job):
	var names=[]
	for id in job.crew: names.append(g.guild.tag(id))
	return "、".join(names)+"   /   "+STAGE[job.stage]+"   ·   "+g.supply.GOODS[job.good]+" ×%d    "%job.qty+g.supply.NAMES[job.src]+"  ›  "+g.supply.NAMES[job.dst]

func guide(g):
	var job=g.supply.order(g,g.s.society.pin)
	if not job or "player" not in job.crew: return "仅追踪 · 点左侧运单查看详情"
	var goal=job.dst if job.stage=="carry" else job.src
	var label="交货" if job.stage=="carry" else "取货"
	if g.in_reach(g.supply.SITES[goal],2.4): return "点金色按钮"+label+" · 可切换目标"
	if goal=="home" and g.s.p.pos.x>87: return "可在灯河车站搭车回折枝驿"
	if goal!="home" and g.s.p.pos.x<58: return "向东到路牌，可搭车去灯河镇"
	return "找到货箱标记，靠近后"+label

func draw(ui):
	var o=(ui.center-Vector2(576,324)).round()
	ui.draw_rect(Rect2(Vector2.ZERO,ui.size),Color("071921b9"))
	ui.box(Rect2(o,Vector2(1152,648)),Color("102d37fe"),24,Color("bde4bd88"))
	ui.text(o+Vector2(33,52),"行会商路",33,GOLD)
	var slot=0
	for key in TABS:
		ui.button(o+Vector2(253+slot*141,52),130,TABS[key],"ledger_"+key,tab==key,64)
		slot+=1
	ui.button(o+Vector2(974,52),142,"返回公会","guild",false,64)
	ui.round_btn(o+Vector2(1099,52),31,"close",ui.TEAL,0.92)
	ui.draw_line(o+Vector2(26,99),o+Vector2(1126,99),RULE,2)
	var at=o+Vector2(26,115)
	match tab:
		"orders": draw_orders(ui,at)
		"market": market(ui,at)
		"books": books(ui,at)
		"groups": groups(ui,at)
		"careers": careers(ui,at)

func pager(ui,o,width,pages):
	if page>0: ui.button(o+Vector2(69,0),138,"‹  上页","ledger_prev",false,60)
	ui.text(o+Vector2(width/2,0),"%d   /   %d"%[page+1,pages],21,JADE,true)
	if page+1<pages: ui.button(o+Vector2(width-69,0),138,"下页  ›","ledger_next",false,60)

func tile(ui,r,active,tint):
	ui.box(r,Color("255557") if active else SURFACE,15,tint if active else RULE,3 if active else 1)
	if active: ui.box(Rect2(r.position+Vector2(3,19),Vector2(5,r.size.y-38)),tint,2)

# Pixel vignettes are drawn in the same palette and scale as the road.
func block(ui,o,x,y,w,h,c):
	ui.draw_rect(Rect2(o+Vector2(x,y),Vector2(w,h)),Color(c))

func cargo(ui,o,good,scale_=1.0):
	ui.draw_set_transform(o,0,Vector2.ONE*scale_)
	var c=COLORS[good]
	var z=Vector2.ZERO
	match good:
		"book":
			block(ui,z,-13,-16,27,34,"65599e")
			block(ui,z,-11,-16,25,28,c)
			block(ui,z,-7,-16,3,28,"7469a4")
			block(ui,z,-10,12,22,4,"ffe6b3")
			block(ui,z,0,-11,9,12,"fff0cd")
			block(ui,z,2,-8,5,2,"6a5a85")
			block(ui,z,2,-5,4,2,"6a5a85")
		"type":
			for v in [Vector2(1,-9),Vector2(-9,6),Vector2(10,6)]:
				block(ui,v,-8,-8,17,18,"a25c46")
				block(ui,v,-8,-8,16,14,c)
				block(ui,v,-8,-8,16,2,"ffe6ac")
				block(ui,v,-5,-4,10,2,"8c4539")
				block(ui,v,-1,-2,2,6,"8c4539")
				block(ui,v,-4,0,8,2,"8c4539")
		"ore":
			for v in [Vector2(2,-5),Vector2(-8,5),Vector2(7,7)]:
				block(ui,v,-9,-4,18,12,"4d819b")
				block(ui,v,-6,-9,12,13,"6eb4d2")
				block(ui,v,-9,-4,5,9,c)
				block(ui,v,-5,-9,6,9,c)
				block(ui,v,-5,-8,4,4,"e1fbff")
		"meal":
			block(ui,z,-13,-3,26,18,"bd7844")
			block(ui,z,-9,-9,18,25,c)
			block(ui,z,-14,-2,24,14,c)
			block(ui,z,-8,-16,16,7,c)
			block(ui,z,-12,-10,24,4,"cb663d")
			block(ui,z,-10,2,4,6,"fff8c1")
			block(ui,z,-3,10,8,3,"de9e5e")
	ui.draw_set_transform(Vector2.ZERO)

func panorama(ui,o):
	# 600 x 120. A caravan crossing the river at sunset.
	ui.box(Rect2(o,Vector2(600,120)),Color("377286"),11)
	block(ui,o,0,38,600,30,"df9263")
	block(ui,o,0,52,600,27,"ffbd75")
	var sun=o+Vector2(397,50)
	ui.draw_circle(sun,45,Color("ffe8a430"))
	ui.draw_circle(sun,34,Color("fff0ac"))
	for cloud in [Vector2(24,22),Vector2(162,45),Vector2(270,24),Vector2(396,39),Vector2(462,20)]:
		block(ui,o+cloud,0,0,63,4,"ffd69a")
		block(ui,o+cloud,15,-4,30,4,"ffd69a")
	for j in 2:
		var points=PackedVector2Array([o+Vector2(0,100)])
		var peaks=[54,39,68,48,28,51,65,45,68,73,50,76,49] if j==0 else [76,58,81,63,72,61,87,61,84,60,68,48,56]
		for k in peaks.size(): points.append(o+Vector2(50*k,peaks[k]))
		points.append(o+Vector2(600,100))
		ui.draw_colored_polygon(points,Color("738c8e") if j==0 else Color("365968"))
	block(ui,o,0,82,600,28,"468392")
	for j in 5: block(ui,o,380+int(sin(j*8)*19),83+j*5,31+j*6,3,"ffcc8a")
	for i in [16,44,66,98,126,156,180,474,501,534,576]:
		var h=34+i%23
		for j in 5: block(ui,o,i-4-j*3,92-h+j*8,7+j*6,11,"204756")
		block(ui,o,i-3,72,6,32,"204756")
	var roof=o+Vector2(98,25)
	block(ui,roof,-48,28,96,49,"533e3e")
	for j in 4:
		block(ui,roof,-24-j*13,4+j*6,48+j*26,8,"af4e35")
		block(ui,roof,-24-j*13,3+j*6,48+j*26,3,"ff9952")
	block(ui,roof,-68,26,136,5,"452f37")
	for x in [-56,56]:
		block(ui,roof,x-2,30,4,14,"ffd589")
		block(ui,roof,x-7,36,14,16,"e8663b")
		block(ui,roof,x-4,39,8,10,"ffdf6e")
	for x in [-32,-16,16,32]: block(ui,roof,x-5,44,10,18,"ffa750")
	block(ui,o,0,102,600,11,"203945")
	block(ui,o,0,102,600,3,"ffbd76")
	for x in [230,430]: block(ui,o,x,105,8,15,"203945")
	for x in [260,330]:
		var hub=o+Vector2(x,90)
		ui.draw_circle(hub,14,ui.INK)
		ui.draw_circle(hub,10,Color("eb995b"))
		ui.draw_circle(hub,6,Color("604449"))
	block(ui,o,237,73,120,13,"653a38")
	block(ui,o,236,72,122,5,"ffb862")
	for v in [Vector2(246,45),Vector2(280,45),Vector2(314,45),Vector2(276,18)]:
		block(ui,o+v,0,0,32,27,"7d4937")
		block(ui,o+v,3,3,26,20,"eb9956")
		block(ui,o+v,0,0,32,4,"ffcf76")
		block(ui,o+v,12,0,6,27,"99503b")
	block(ui,o,480,34,5,70,"1a3442")
	block(ui,o,484,36,59,27,"d65a37")
	block(ui,o,484,40,53,18,"ec7743")
	block(ui,o,502,42,13,13,"ffda7d")
	block(ui,o,506,46,5,5,"b64b34")

func draw_orders(ui,o):
	var g=ui.g
	var b=g.supply
	var rows=orders(g)
	if rows.is_empty():
		panorama(ui,o+Vector2(250,40))
		ui.text(o+Vector2(550,216),"暂无运单",31,GOLD,true)
		ui.text(o+Vector2(550,278),"回到旅途，让商号继续生产。缺货时会贴出新运单。",23,ui.PAPER,true)
		ui.button(o+Vector2(550,379),304,"回到旅途","close",true)
		return
	var pages=ceili(rows.size()/4.0)
	page=clampi(page,0,pages-1)
	var job=rows[4*page]
	for j in 4:
		var k=4*page+j
		if k>=rows.size(): break
		var item=rows[k]
		var at=o+Vector2(0,j*111)
		var r=Rect2(at,Vector2(442,102))
		var active=item.id==selected
		if active: job=item
		var c=COLORS[item.good]
		tile(ui,r,active,c)
		ui.hits.append([r,"ledger_row_"+str(item.id)])
		ui.box(Rect2(at+Vector2(19,18),Vector2(66,66)),Color("102c39"),12)
		cargo(ui,at+Vector2(52,51),item.good,1.24)
		ui.text(at+Vector2(101,31),b.GOODS[item.good]+" ×%d"%item.qty,24,c)
		var stage=STAGE[item.stage]
		if "player" in item.crew: stage="我的 · "+stage
		ui.text(at+Vector2(350,31),stage,21,GOLD if item.stage=="open" else JADE,true,false,163)
		ui.text(at+Vector2(101,70),b.NAMES[item.src]+"   ›   "+b.NAMES[item.dst],21,ui.PAPER)
	if pages>1: pager(ui,o+Vector2(0,476),442,pages)
	else:
		var open=rows.filter(func(x):return x.stage=="open").size()
		ui.text(o+Vector2(8,475),"可接 %d 单   /   共 %d 单"%[open,rows.size()],21,ui.PALE)
		ui.text(o+Vector2(340,475),"持有 %d 灯铢"%g.s.reach.credit,21,GOLD,true)
	order_detail(ui,o+Vector2(460,0),job)

func order_detail(ui,o,job):
	var g=ui.g
	var b=g.supply
	ui.box(Rect2(o,Vector2(640,508)),SURFACE,17,RULE)
	panorama(ui,o+Vector2(20,17))
	ui.text(o+Vector2(28,171),"运单 %03d"%job.id,22,ui.PALE)
	ui.text(o+Vector2(170,171),b.GOODS[job.good]+" ×%d"%job.qty,29,COLORS[job.good])
	ui.text(o+Vector2(520,171),"运费  %d 灯铢"%job.fee,25,GOLD,true)
	var own="player" in job.crew
	var carry=job.stage=="carry"
	var step=job.dst if carry else job.src
	for j in 2:
		var site=job.dst if j else job.src
		var at=o+Vector2(30+330*j,228)
		var tint=JADE if step==site else ui.PALE
		ui.box(Rect2(at-Vector2(0,18),Vector2(65,37)),tint,7)
		ui.text(at+Vector2(32,0),"交货" if j else "取货",21,ui.INK,true)
		ui.text(at+Vector2(78,0),b.NAMES[site],25,ui.PAPER)
		var dist=ceili(ui.p.distance_to(b.SITES[site]))
		ui.text(at+Vector2(78,37),b.OWNERS[site]+"  ·  相距 %d 步"%dist,20,ui.PALE)
	ui.icon(o+Vector2(316,229),"dash",0.64,JADE)
	ui.draw_line(o+Vector2(24,296),o+Vector2(616,296),RULE,2)
	var desc="货值 %d 灯铢由商号支付，交货后领运费。"%job.price
	var tip="取货限 150 秒，送货限 240 秒，超时自动退单。"
	var member=g.society.org(g,"player")
	var active=g.society.assignment(g,"player")
	var primary=["承接并追踪  ›","take_"+str(job.id)]
	var other=["只看路线","pin_"+str(job.id)]
	if own:
		desc="已装货，前往"+b.NAMES[job.dst]+"交付。" if carry else "已承接，先去"+b.NAMES[job.src]+"取货。"
		tip="到货箱旁，点金色按钮"+("交货。" if carry else "取货。")
		primary=["追踪路线  ›","pin_"+str(job.id)]
		if g.nearby().any(func(r):return r[0]=="freight"):
			primary=["现场交货" if carry else "现场取货","handoff"]
		other=["撤销运单","cancel"]
		if confirm=="cancel":
			tip="撤单将退还货款与货物，无法获得运费。"
			other=["确认撤销","confirm"]
			primary=["继续承运","back"]
			if carry and not g.in_reach(b.SITES[job.src],2.4):
				tip="货物已装车，要撤单请先返回"+b.NAMES[job.src]+"。"
				other=["知道了","back"]
				primary=["继续承运","pin_"+str(job.id)]
	elif job.crew:
		desc=route_line(g,job)
		tip="可旁观货队的行程，或追踪运单。"
		if g.enemy(ui.p,8)!=null: tip="附近有魔物，走到安全处才可旁观。"
		primary=["旁观货队  ›","watch_"+str(job.id)]
	elif active or g.tales.member(g,"player"):
		tip="请先完成第 %d 号运单。"%active.id if active else "讨伐小队成员需先离队才能承运。"
		primary=other
		other=["我的运单","row_"+str(active.id)] if active else ["小队委托","saga"]
	elif member and job.fee>=2:
		tip=member.name+"留1铢，你得%d铢 · 取货150秒，送货240秒"%(job.fee-1)
	if own:
		desc+="   %d 秒后自动退单"%b.left(g,job)
	ui.text(o+Vector2(29,335),desc,23,ui.PAPER,false,false,584)
	ui.text(o+Vector2(29,382),hint if hint else tip,21,JADE,false,false,584)
	ui.button(o+Vector2(136,452),222,other[0],"ledger_"+other[1] if other[1]!="saga" else "saga",false,68)
	ui.button(o+Vector2(439,452),350,primary[0],"ledger_"+primary[1],true,68)

func market(ui,o):
	var b=ui.g.supply
	var trades={"home":"开采矿石，收书备粮","smith":"矿石铸活字，有粮更快","tutor":"用铜活字印制术书"}
	var perks={"home":"术书回驿，加快备粮。","smith":"有余粮时，购装可得行粮。","tutor":"有现书时，学法术多一格熟练。"}
	for j in 3:
		var site=["home","smith","tutor"][j]
		var at=o+Vector2(j*372,0)
		var shop=ui.s.econ.shops[site]
		ui.box(Rect2(at,Vector2(356,440)),SURFACE,16,RULE)
		ui.text(at+Vector2(22,38),b.NAMES[site],28,GOLD)
		ui.text(at+Vector2(275,38),"掌柜  "+b.OWNERS[site],21,ui.PAPER,true)
		ui.text(at+Vector2(22,82),trades[site],22,JADE)
		ui.draw_line(at+Vector2(19,109),at+Vector2(337,109),RULE,2)
		ui.text(at+Vector2(22,137),"货品",20,ui.PALE)
		ui.text(at+Vector2(198,137),"可用",20,ui.PALE,true)
		ui.text(at+Vector2(290,137),"运单价",20,ui.PALE,true)
		for k in GOODS.size():
			var key=GOODS[k]
			var row=at+Vector2(0,184+k*48)
			var price=b.quote(ui.g,site,key)
			cargo(ui,row+Vector2(39,0),key,0.85)
			ui.text(row+Vector2(70,0),b.GOODS[key],22,COLORS[key])
			ui.text(row+Vector2(198,0),b.available(ui.g,site,key),23,ui.PAPER,true)
			ui.text(row+Vector2(290,0),"%d 铢"%price if price>0 else "—",22,GOLD if price>0 else ui.PALE,true)
		ui.draw_line(at+Vector2(19,355),at+Vector2(337,355),RULE,2)
		ui.text(at+Vector2(22,380),"余款  %d 灯铢"%shop.cash,22,GOLD)
		ui.text(at+Vector2(22,413),perks[site],20,ui.PALE,false,false,315)
	ui.text(o+Vector2(6,481),"批量运单按件计价，已签单锁价。柜台单卖矿石仍为 2 铢。",21,ui.PALE)
	ui.button(o+Vector2(950,477),300,"查看往来账  ›","ledger_books",true,60)

func books(ui,o):
	var totals=ui.g.supply.totals(ui.g)
	var entries=ui.s.econ.log
	if journal=="clubs": entries=ui.s.society.log
	elif journal=="paid": entries=ui.s.society.contracts
	var pages=maxi(1,ceili(entries.size()/5.0))
	page=clampi(page,0,pages-1)
	ui.box(Rect2(o,Vector2(322,508)),SURFACE,16,RULE)
	ui.text(o+Vector2(26,43),"灯铢账簿",28,GOLD)
	ui.text(o+Vector2(25,95),"随身  %d 灯铢"%ui.s.reach.credit,24,JADE)
	var amounts={"shops":"商号余款","escrow":"托管中","residents":"居民余款","earned":"累计运费","spent":"外来消费及路费","purchases":"商号收购支出"}
	var j=0
	for k in amounts:
		var y=157+j*60
		ui.draw_line(o+Vector2(20,y-29),o+Vector2(302,y-29),RULE,2)
		ui.text(o+Vector2(25,y),amounts[k],21,ui.PALE)
		ui.text(o+Vector2(254,y),totals[k],22,ui.PAPER,true)
		j+=1
	var at=o+Vector2(343,0)
	ui.button(at+Vector2(92,30),184,"商路流水","ledger_public",journal=="public",59)
	ui.button(at+Vector2(290,30),184,"运费结算","ledger_paid",journal=="paid",59)
	ui.button(at+Vector2(488,30),184,"行会纪事","ledger_clubs",journal=="clubs",59)
	ui.text(at+Vector2(672,30),"最近 %d 条"%entries.size(),21,ui.PALE,true)
	if entries.is_empty(): ui.text(at+Vector2(369,257),"还没有记录。回到旅途让时间继续流动。",23,ui.PALE,true)
	for i in 5:
		var idx=page*5+i
		if idx>=entries.size(): break
		var entry=entries[idx]
		var row=at+Vector2(0,74+i*73)
		ui.box(Rect2(row,Vector2(757,68)),SURFACE,12,RULE,1)
		ui.text(row+Vector2(59,33),"%02d:%02d"%[int(entry.at/60),int(entry.at)%60],21,JADE,true)
		if journal=="paid":
			var labels=[]
			for id in entry.crew:
				labels.append(ui.g.guild.tag(id)+" "+str(entry.payout.get(id,0)))
			if entry.cut: labels.append(entry.group+" "+str(entry.cut))
			var title="#%d   %s ×%d   ›   %s     运费 %d 灯铢"%[entry.id,ui.g.supply.GOODS[entry.good],entry.qty,ui.g.supply.NAMES[entry.dst],entry.fee]
			ui.text(row+Vector2(117,19),title,20,ui.PAPER,false,false,621)
			ui.text(row+Vector2(117,48),"    ·    ".join(labels),20,GOLD,false,false,621)
			continue
		var words=entry.text
		if words.length()<=29: ui.text(row+Vector2(117,33),words,21,ui.PAPER,false,false,621)
		else: ui.game.board.chronicle.lines(ui,row+Vector2(117,19),words,30,2,621,20)
	pager(ui,at+Vector2(0,476),757,pages)

func groups(ui,o):
	var g=ui.g
	var club=g.society.org(g,"player")
	var left=o+Vector2(26,0)
	var right=o+Vector2(481,0)
	ui.box(Rect2(o,Vector2(458,508)),SURFACE,17,RULE)
	if club:
		ui.text(left+Vector2(0,37),club.name,28,GOLD,false,false,274)
		ui.text(left+Vector2(338,37),"等级  %d"%club.level,23,JADE,true)
		ui.text(left+Vector2(0,79),club.goal+"   ·   已分红 %d 灯铢"%club.paid,21,ui.PALE,false,false,410)
		for i in 4:
			var at=left+Vector2(44+i*106,149)
			if i>=club.members.size():
				ui.box(Rect2(at-Vector2(36,36),Vector2(72,72)),ui.INK,10,RULE)
				ui.text(at,"空位",20,ui.PALE,true)
				continue
			var id=club.members[i]
			if id=="player": ui.draw_texture_rect(ui.HERO,Rect2(at-Vector2(35,35),Vector2(70,70)),false)
			else: ui.game.board.portrait(ui,id,at,35)
			ui.text(at+Vector2(0,62),("会长·" if i==0 else "")+g.guild.tag(id),20,GOLD if i==0 else ui.PAPER,true,false,101)
		ui.draw_line(left+Vector2(0,243),left+Vector2(406,243),RULE,2)
		ui.text(left+Vector2(0,277),"已完成  %d 单"%club.done,23,ui.PAPER)
		ui.text(left+Vector2(207,277),"团费  %d 灯铢"%club.fund,23,GOLD)
		ui.text(left+Vector2(0,332),"每单运费满 2 铢时，行会收 1 铢。",21,ui.PALE)
		ui.text(left+Vector2(0,368),"每完成 3 单，团费按人数均分取整。",21,ui.PALE)
		if confirm=="leave":
			var warning="退出后行会解散，你收回剩余团费。" if club.members.size()==1 else "退会不退捐款，团费留给其他成员。"
			ui.text(left+Vector2(0,407),warning,20,GOLD,false,false,408)
			ui.button(left+Vector2(91,461),182,"确认退出","ledger_confirm",false,61)
			ui.button(left+Vector2(304,461),204,"留在行会","ledger_back",true,61)
		else:
			ui.button(left+Vector2(91,451),182,"退出行会","ledger_leave")
			ui.button(left+Vector2(304,451),204,"捐入 1 灯铢","ledger_invest")
	else:
		ui.game.board.chronicle.banner(ui,left+Vector2(21,20))
		ui.text(left+Vector2(0,188),"自立行会，或加入同伴",27,GOLD)
		ui.text(left+Vector2(0,243),"行会最多 4 人。建会后可以邀请旅人。",21,ui.PAPER,false,false,406)
		ui.text(left+Vector2(0,290),"每单运费满 2 铢时，行会收 1 铢。",21,ui.PALE)
		ui.text(left+Vector2(0,329),"每完成 3 单，团费按人数均分取整。",21,ui.PALE)
		ui.text(left+Vector2(0,375),"独自承运可获得全部运费。",21,JADE)
		ui.button(left+Vector2(203,446),404,"创建行会","ledger_found",true,68)
	var leader=club and club.members[0]=="player"
	var signup=leader and not browse
	ui.text(right+Vector2(4,26),"邀请旅人" if signup else "行会名录",26,GOLD)
	if leader: ui.button(right+Vector2(511,29),211,"行会名录  ›" if signup else "‹  返回邀请","ledger_browse",false,58)
	var note="走到旅人 9 步内，即可发出邀请。" if signup else "选择行会申请加入。每人只能加入一个行会。"
	if club and not signup: note="仅会长可邀请新成员。退出后可加入其他行会。"
	if g.society.busy(g,"player"): note="运单完成或撤销后，可办理入会、退会和招募。"
	ui.text(right+Vector2(4,84),hint if hint else note,21,JADE,false,false,604)
	if signup: recruits(ui,right+Vector2(0,111),club)
	else: directory(ui,right+Vector2(0,111),club)

func directory(ui,o,club):
	var entries=ui.s.society.groups
	if entries.is_empty():
		ui.text(o+Vector2(309,135),"还没有人创办行会",25,ui.PAPER,true)
		ui.text(o+Vector2(309,181),"你可以率先创建，或回到旅途等候消息。",21,ui.PALE,true)
		return
	var pages=ceili(entries.size()/3.0)
	page=clampi(page,0,pages-1)
	for i in 3:
		var index=3*page+i
		if index>=entries.size(): break
		var group=entries[index]
		var at=o+Vector2(0,i*110)
		tile(ui,Rect2(at,Vector2(619,99)),group==club,GOLD)
		var line="%s   ·   等级 %d   ·   %d / 4 人"%[group.name,group.level,group.members.size()]
		ui.text(at+Vector2(24,28),line,22,GOLD,false,false,413)
		var members=[]
		for id in group.members: members.append(ui.g.guild.tag(id))
		ui.text(at+Vector2(24,69),"、".join(members)+"    /    "+group.goal,20,ui.PAPER,false,false,420)
		var center=at+Vector2(531,49)
		if club or group.members.size()>=4:
			ui.text(center,"已加入" if group==club else "满员" if group.members.size()>=4 else "完成 %d 单"%group.done,21,JADE,true)
		else: ui.button(center,148,"加入","ledger_join_"+str(group.id),true,62)
	if pages>1: pager(ui,o+Vector2(0,365),619,pages)
	else: ui.button(o+Vector2(309,364),282,"查看行会纪事","ledger_news",false,60)

func recruits(ui,o,club):
	var g=ui.g
	ui.game.board.pager(ui,o+Vector2(524,-32))
	var ids=ui.game.board.page_ids()
	for i in ids.size():
		var id=ids[i]
		var other=g.society.org(g,id)
		var row=o+Vector2(0,80*i)
		var dist=ceili(ui.p.distance_to(g.guild.actor(g.s,id).pos))
		ui.box(Rect2(row,Vector2(619,72)),SURFACE,12,RULE,1)
		ui.game.board.portrait(ui,id,row+Vector2(42,36),26)
		ui.text(row+Vector2(85,35),g.guild.tag(id),23,ui.game.board.ACCENT[id])
		ui.text(row+Vector2(160,35),"%d 步  ·  "%dist+(other.name if other else g.guild.state(g,id)),21,ui.PAPER,false,false,280)
		var at=row+Vector2(531,36)
		var why=""
		if other: why="本会成员" if other==club else "已有行会"
		elif club.members.size()>=4: why="满员"
		elif dist>9: why="距离远"
		elif g.society.busy(g,"player"): why="先交货"
		elif g.tales.held(g,id) or not g.society.welcome(g,club,id): why="暂不可邀"
		if why: ui.text(at,why,20,ui.PALE,true)
		else: ui.button(at,148,"邀请","ledger_invite_"+id,true,58)

func careers(ui,o):
	var g=ui.g
	var v=g.council.vocation
	ui.game.board.pager(ui,o+Vector2(283,-29))
	var ids=ui.game.board.page_ids()
	for i in ids.size():
		var id=ids[i]
		var at=o+Vector2(0,i*104)
		var r=Rect2(at,Vector2(366,94))
		var tint=ui.game.board.ACCENT[id]
		tile(ui,r,who==id,tint)
		ui.hits.append([r,"ledger_person_"+id])
		ui.game.board.portrait(ui,id,at+Vector2(56,47),32)
		ui.text(at+Vector2(109,31),g.guild.tag(id),24,tint)
		ui.text(at+Vector2(109,67),g.guild.state(g,id),20,ui.PAPER,false,false,223)
		ui.text(at+Vector2(282,31),v.NAMES[v.focus(g,id)],21,JADE,true)
	var org=g.society.org(g,who)
	var job=g.society.assignment(g,who)
	var f=g.s.folk[who]
	var x=o+Vector2(386,0)
	ui.box(Rect2(x,Vector2(714,508)),SURFACE,16,RULE)
	ui.game.board.portrait(ui,who,x+Vector2(81,83),52)
	ui.text(x+Vector2(162,55),g.guild.tag(who)+"  /  "+g.guild.PEOPLE[who][1],28,ui.game.board.ACCENT[who])
	ui.text(x+Vector2(162,107),v.info(g,who),22,ui.PAPER,false,false,514)
	var target=v.target(g,who)
	for j in target:
		var width=520.0/target
		ui.box(Rect2(x+Vector2(162+width*j,135),Vector2(width-7,8)),JADE if j<v.progress(g,who) else ui.INK,4)
	ui.text(x+Vector2(30,183),org.name+"  ·  "+org.goal if org else "尚未入会",23,GOLD,false,false,345)
	ui.text(x+Vector2(393,183),"累计运费收入  %d 灯铢"%g.s.society.earned.get(who,0),21,GOLD,false,false,284)
	ui.text(x+Vector2(30,225),"行程 %d 次     交付 %d 单     法术 %d 种     灯铢 %d"%[f.trips,g.s.society.trips.get(who,0),f.study.skills.size(),f.study.credit],22,ui.PAPER,false,false,660)
	ui.draw_line(x+Vector2(30,257),x+Vector2(684,257),RULE,2)
	var p=g.guild.actor(g.s,who).pos
	ui.text(x+Vector2(30,290),g.map.area(p)+"    /    "+g.guild.state(g,who)+"    ·    离你 %d 步"%ceili(ui.p.distance_to(p)),22,JADE)
	ui.text(x+Vector2(30,331),"心念  ·  "+g.society.life.line(g,who),22,GOLD,false,false,657)
	var latest=f.mem.back().result if f.mem else "在驿站歇脚，准备动身"
	ui.text(x+Vector2(30,372),route_line(g,job) if job else latest.left(41),21,ui.PAPER,false,false,657)
	ui.button(x+Vector2(175,451),298,"人物详情  ›","folk_"+who,false,66)
	if job: ui.button(x+Vector2(515,451),344,"查看承运单  ›","ledger_row_"+str(job.id),true,66)
	else: ui.button(x+Vector2(515,451),344,"查看行会纪事  ›","ledger_news",true,66)
