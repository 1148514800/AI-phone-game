extends RefCounted
const MAGIC="study_magic"
const KIT="study_gear"
const INFO={
	"fire":["追踪火球在落点爆炸并点燃敌人。","先以地脉震裂地面，再用火球引发熔爆。","余焰滞留在地面，持续灼烧经过的敌人。"],
	"spike":["射出贯穿冰锥，短暂冻结敌人。","用风刃击碎寒冰。先湿润首领，或等它露出破绽。","三道冰锥扇形齐发，每名敌人只受一次伤害。"],
	"bolt":["落雷在相邻敌人之间跳跃。","先引水再连雷，增加跳跃次数并趁机破甲。","首个落点短暂蓄电，随后再次引雷。"],
	"gale":["风刃穿过敌阵，击退敌人并吹散飞刺。","切开冰冻敌人可碎冰，扫过燃烧目标可引火。","风刃折返，回程仍能扫除飞刺并斩击。"],
	"quake":["地脉震断冲锋，在地上留下裂隙。","趁裂隙尚在，用火球引爆。","石阵在裂地上拦截飞刺，掩护队伍。"]}
const ITEMS={
	"blade":["连斩第三击额外加力，命中回 6 精力。","岚铎可用矿石和星草锻造。","smith"],
	"arc":["连斩末段再劈出一道远程剑气。","去雪线上旧观景台寻找剑冢。","moon"],
	"guard":["受到的伤害减少 4 点，至少受 1 点伤害。","岚铎可用矿石和星草锻造。","smith"],
	"shell":["每 10 秒格挡一次飞刺或重击。","击破地宫东侧封龛的折光兽。","sun"],
	"lens":["每次施放攻击魔法少花 5 精力。","去鸣铃林东面的隐树洞。","glade"],
	"trail":["远离敌人时步行加快，采星草收获翻倍。","可在灯河镇铁匠铺购得。","smith"]}
const SLOTS={"weapon":"武器","armor":"防具","charm":"饰品"}
const REGIONS={"ember":"鸣铃林 · 风轮泵","frost":"雪园 · 漏水阀座","reed":"鸣铃林 · 月潭","spark":"沉钟地宫 · 回声碑","basalt":"沉钟地宫 · 炉室","sun":"沉钟地宫 · 东北长廊","moon":"雪园 · 旧观景台"}
const SLOT_NAME=["主位","次位","三位"]
var item="blade"
var peer=""
var exchange=false

func can_talk(g,who):
	return who in g.guild.IDS and g.s.p.hp>0 and g.guild.actor(g.s,who).hp>0 and g.in_reach(g.guild.actor(g.s,who).pos,3.2) and not g.council.blocked(g,who) and g.enemy(g.s.p.pos,6)==null

func lesson(g,teacher,student,key):
	var b=g.study
	if key not in b.skills(g,teacher) or not g.tales.willing(g,teacher,student,key): return ""
	if key not in b.skills(g,student): return "learn"
	if key in b.profile(g,teacher).notes and key not in b.profile(g,student).notes: return "note"
	return ""

func offer(g,who,teacher,student):
	var out=[]
	for k in g.study.NAMES:
		var kind=lesson(g,teacher,student,k)
		if kind=="": continue
		var name_=g.study.NAMES[k] if kind=="learn" else g.study.FORMS[k]+"心得"
		out.append([("请教" if teacher==who else "传授")+name_,"teach_"+teacher+"_"+student+"_"+kind+"_"+k])
	return out

func copy(g,page):
	var b=g.study
	if page=="study_lessons":
		if not can_talk(g,peer): return ["传习",["请靠近对方，在安全时请教。刚拒绝的人需要先休息。"],[["知道了","close"]]]
		var a=offer(g,peer,peer,"player")
		var v=offer(g,peer,"player",peer)
		var actions=v if exchange else a
		var titles=[]
		for k in b.skills(g,peer): titles.append(b.NAMES[k])
		var lines=["对方掌握    "+"、".join(titles),"传授不消耗已学法术。熟悉后可传进阶心得。"]
		if not actions: lines.append("没有可教给对方的新法术。" if exchange else "暂无可请教内容，可先同行增进信任。")
		actions.append(["向对方请教" if exchange else "教给对方","study_exchange",1])
		actions.append(["打开术典",MAGIC])
		return [g.guild.tag(peer)+("   /   教给对方" if exchange else "   /   当面请教"),lines,actions]
	var site=page.trim_prefix("rune_")
	if site not in b.SITES: return ["已离开",[],[["返回","close"]]]
	if site in g.s.study.reads and b.Margins.open_book(g.s,site): return b.Margins.copy(g)
	var key=b.SITES[site][2]
	var words=[REGIONS[site]]
	var buttons=[]
	if key in b.GEAR:
		words.append(ITEMS[key][0])
		if site=="sun" and (g.by_id("spectrum")==null or g.by_id("spectrum").hp>0):
			words.append("折光兽抵抗连续的同系魔法。换系或用剑击碎棱片。")
			buttons.append(["迎战","close",1])
		else: buttons.append(["取出"+b.GEAR[key],"read_"+site,1])
	else:
		words.append("读完可学会"+b.NAMES[key]+"，并领悟进阶「"+b.FORMS[key]+"」。")
		words.append(INFO[key][2])
		words.append("星辉照亮了书页，额外获得一次熟练度。" if site==b.current_site(g) else "有效命中三次，进阶自动生效。")
		buttons.append(["研读法书","read_"+site,1])
	buttons.append(["稍后再来","close"])
	return [b.SITES[site][1],words,buttons]

func save_ui(app,old,msg=""):
	var g=app.g
	if not g.save():
		g.s=old
		g.guild.refresh(g)
		return false
	if msg!="": app.toast(msg,"collect")
	app.hud.route_time=-1.0
	return true

func action(app,id):
	var g=app.g
	var s=g.s
	var b=g.study
	var d=s.study
	var page=app.page
	if id.begins_with("margin_"): return b.Margins.action(app,id)
	if id==MAGIC or id==KIT:
		b.normalize(g)
		app.show_page(id)
		return true
	if id=="study_next":
		if page=="" and d.quick.size()>3:
			# Temporary second page never mutates the equipped order.
			b.alternate=not b.alternate
		return true
	if id.begins_with("study_peer_"):
		peer=id.trim_prefix("study_peer_")
		exchange=false
		if can_talk(g,peer): app.show_page("study_lessons")
		else: app.toast("在安全处靠近对方，等对方愿意时再试。","")
		return true
	if id=="study_exchange" and page=="study_lessons":
		exchange=not exchange
		app.show_page(page)
		return true
	if id.begins_with("teach_"):
		var bits=id.split("_")
		if page!="study_lessons" or bits.size()!=5 or not can_talk(g,peer): return true
		var teacher=bits[1]
		var student=bits[2]
		var key=bits[4]
		if [teacher,student]!=([ "player",peer ] if exchange else [peer,"player"]): return true
		if key not in b.NAMES or bits[3] not in ["learn","note"] or lesson(g,teacher,student,key)!=bits[3]: return true
		var old=s.duplicate(true)
		var success=b.learn(g,student,key) if bits[3]=="learn" else b.study_hint(g,student,key)
		if not success: return true
		var topic=b.NAMES[key] if bits[3]=="learn" else b.FORMS[key]+"心得"
		var line=("从旅人处学会" if exchange else "教会旅人")+topic
		var f=s.folk[peer]
		f.agenda+=1
		f.revision+=1
		if exchange: f.focus_skill=key
		if bits[3]=="learn": g.tales.taught(g,teacher,student,key)
		g.guild.remember(g,peer,"lesson",line,"player",1)
		var msg="教会"+g.guild.tag(peer)+topic if exchange else "跟"+g.guild.tag(peer)+"学会"+topic
		g.record("lesson_"+peer+"_"+key,msg,peer=="xia")
		if save_ui(app,old,msg):
			if not exchange: b.selected=key
			app.show_page(page)
		return true
	if id.begins_with("read_"):
		var site=id.trim_prefix("read_")
		if page!="rune_"+site or site not in b.SITES or site in d.reads or s.p.hp<=0: return true
		if not g.in_reach(b.SITES[site][0],2.4): return true
		if site=="sun" and (g.by_id("spectrum")==null or g.by_id("spectrum").hp>0): return true
		var old=s.duplicate(true)
		var msg=b.discover(g,site)
		g.record("read_"+site,b.SITES[site][1]+" · "+msg,g.together())
		if save_ui(app,old,msg): app.show_page(page if b.Margins.open_book(s,site) else "")
		return true
	if page not in [MAGIC,KIT]: return false
	var cmd=id.get_slice("_",0)
	var key=id.get_slice("_",1)
	match cmd:
		"focus":
			if key in INFO: b.selected=key
			if key in b.GEAR: item=key
		"equip":
			if key!=item or key not in s.reach.gear or page!=KIT: return true
			if g.enemy(s.p.pos,6)!=null:
				app.toast("脱离战斗后再换装","")
				return true
			var old=s.duplicate(true)
			b.equip(g,"player",key)
			save_ui(app,old,"已装备"+b.GEAR[key])
		"slot":
			if page!=MAGIC or not b.selected in d.quick: return true
			var i=int(key)
			if i<0 or i>=mini(3,d.quick.size()): return true
			var old=s.duplicate(true)
			b.alternate=false
			var k=d.quick.find(b.selected)
			d.quick[k]=d.quick[i]
			d.quick[i]=b.selected
			save_ui(app,old,b.NAMES[b.selected]+"已放在"+SLOT_NAME[i])
		"find":
			var old=s.duplicate(true)
			if key in b.SITES and key not in d.reads: b.mark(g,key)
			elif key in g.reach.SITES: g.reach.set_east(g,key)
			else: return true
			if save_ui(app,old,"已追踪 · "+g.target()[0]): app.show_page("")
		_: return false
	return true

func badge(ui,at,key,r=33):
	var color=ui.MAGIC[key][1]
	ui.draw_circle(at,r+2,Color("061d28"))
	ui.draw_circle(at,r,color)
	ui.draw_arc(at,r-2,0,TAU,40,color.lightened(0.45),2,true)
	ui.icon(at,key,r/29.0)

func crest(ui,at,key):
	var slot=ui.g.study.SLOT[key]
	var hue={"weapon":Color("ffb987"),"armor":Color("84caff"),"charm":Color("85edc8")}[slot]
	ui.draw_circle(at,25,Color("132934"))
	if slot=="weapon":
		ui.icon(at,"attack",0.69,hue)
	elif slot=="armor":
		var poly=PackedVector2Array()
		for q in [Vector2(-14,-12),Vector2(0,-16),Vector2(14,-12),Vector2(11,7),Vector2(0,16),Vector2(-11,7)]: poly.append(at+q)
		ui.draw_colored_polygon(poly,hue)
		ui.line([at+Vector2(0,-11),at+Vector2(0,10)],ui.PANEL,3)
	else:
		ui.draw_arc(at,9,0.4,PI-0.4,20,hue,4,true)
		ui.draw_arc(at-Vector2(0,5),13,3.0,TAU,20,hue,3,true)
		ui.draw_circle(at,5,ui.GOLD)

func draw(ui):
	var g=ui.g
	var d=g.s.study
	var b=g.study
	var magic=ui.game.page==MAGIC
	var width=minf(ui.size.x-2*ui.safe,1150)
	var o=(ui.center-Vector2(width/2,318)).round()
	var side=roundf(width*0.335)
	var pane=o+Vector2(side+48,114)
	var content=width-side-84
	ui.draw_rect(Rect2(Vector2.ZERO,ui.size),Color("051821b9"))
	ui.box(Rect2(o,Vector2(width,636)),Color("102f3a"),23,Color("c9dabe99"),2)
	ui.text(o+Vector2(35,56),"行旅术典",32,ui.GOLD)
	ui.button(o+Vector2(side+102,54),162,"五系法术",MAGIC,magic,59)
	ui.button(o+Vector2(side+278,54),162,"装备",KIT,not magic,59)
	ui.text(o+Vector2(width-218,55),"灯铢  "+str(g.s.reach.credit),21,ui.PAPER,true)
	ui.round_btn(o+Vector2(width-52,53),30,"close",ui.TEAL)
	ui.draw_line(o+Vector2(25,101),o+Vector2(width-25,101),Color("83a79d80"),2)
	var rows=INFO.keys() if magic else ITEMS.keys()
	var pitch=498.0/rows.size()
	var active=b.selected if magic else item
	for i in rows.size():
		var key=rows[i]
		var rect=Rect2(o+Vector2(22,118+i*pitch),Vector2(side-16,pitch-9))
		var pos=Vector2(rect.position.x,rect.get_center().y)
		var learned=key in g.s.skills if magic else key in g.s.reach.gear
		var on=key==active
		ui.box(rect,Color("25545a") if on else Color("193e4b"),12,ui.GOLD if on else Color("35606a"),2 if on else 1)
		ui.hits.append([rect,"focus_"+key])
		if magic: badge(ui,pos+Vector2(49,0),key,29)
		else: crest(ui,pos+Vector2(48,0),key)
		ui.text(pos+Vector2(95,0),b.NAMES[key] if magic else b.GEAR[key],25 if magic else 22,ui.PAPER)
		var state="未学" if magic else "未获"
		if learned:
			if magic: state=b.FORMS[key] if b.advanced(g,"player",key) else str(d.xp.get(key,0))+" / 3"
			else: state="佩戴中" if b.equipped(g,"player",key) else "背包"
		ui.text(pos+Vector2(rect.size.x-58,0),state,20,ui.JADE if learned else ui.PALE,true)
	if magic:
		var k=b.selected
		var learned=k in g.s.skills
		var unlocked=b.advanced(g,"player",k)
		var site=b.site_for(k)
		var studied=k in d.notes
		badge(ui,pane+Vector2(46,53),k,42)
		ui.text(pane+Vector2(110,38),b.NAMES[k]+(" · "+b.FORMS[k] if unlocked else ""),34,ui.GOLD)
		ui.text(pane+Vector2(111,77),"精力 %d    距离 %.1f 格    冷却 %.2f 秒"%[g.combat.cost(g,k),g.combat.REACH[k],g.combat.COOL[k]],20,ui.PALE)
		ui.text(pane+Vector2(0,126),INFO[k][0],24,ui.PAPER,false,false,content)
		ui.text(pane+Vector2(0,167),INFO[k][1],22,ui.JADE,false,false,content)
		ui.box(Rect2(pane+Vector2(0,200),Vector2(content,132)),Color("09232ebd"),12)
		ui.text(pane+Vector2(20,232),"进阶  /  "+b.FORMS[k],23,ui.GOLD)
		ui.text(pane+Vector2(content-268,232),"熟练",19,ui.PALE)
		for n in 3: ui.box(Rect2(pane+Vector2(content-212+n*32,225),Vector2(26,14)),ui.JADE if d.xp.get(k,0)>n else Color("49606a"),4)
		ui.text(pane+Vector2(content-61,232),"已研读" if studied else "缺心得",19,ui.JADE if studied else ui.GOLD,true)
		ui.text(pane+Vector2(20,273),INFO[k][2],21,ui.PAPER,false,false,content-38)
		ui.text(pane+Vector2(20,308),"已生效" if unlocked else "命中三次并掌握心得，自动进阶。",18,ui.JADE if unlocked else ui.PALE)
		var active_site=b.current_site(g)
		var star="  ·  星辉 +1" if active_site==site and site not in d.reads else ""
		ui.text(pane+Vector2(0,371),REGIONS[site]+star if site not in d.reads else "本卷已研读",21,ui.PAPER,false,false,content-236)
		if site not in d.reads: ui.button(pane+Vector2(content-105,369),208,"追踪"+b.SITES[site][1],"find_"+site,true,58)
		if learned:
			ui.text(pane+Vector2(0,421),"点下方位置，放入「"+b.NAMES[k]+"」",19,ui.PALE)
			var stride=content/3
			for i in 3:
				var at=pane+Vector2(stride*(i+0.5),466)
				if i>=d.quick.size():
					ui.text(at,"待学习",20,ui.PALE,true)
					continue
				var key=d.quick[i]
				var rect=Rect2(at-Vector2(stride/2-5,31),Vector2(stride-10,62))
				ui.box(rect,Color("24515c"),12,ui.JADE if k==key else Color("365a6a"))
				badge(ui,rect.position+Vector2(34,31),key,22)
				ui.text(at+Vector2(24,0),SLOT_NAME[i]+" · "+b.NAMES[key],20,ui.PAPER,true,false,stride-78)
				ui.hits.append([rect,"slot_"+str(i)])
		else:
			ui.text(pane+Vector2(0,436),"也可请教掌握此术的人，或去灯河镇找铃禾。",21,ui.PALE,false,false,content)
			ui.text(pane+Vector2(0,481),"靠近冒险者，在人物页选择「互学法术」。",21,ui.JADE)
	else:
		var k=item
		var worn=b.equipped(g,"player",k)
		var own=k in g.s.reach.gear
		var entry=ITEMS[k]
		ui.text(pane+Vector2(0,36),SLOTS[b.SLOT[k]]+"    /    "+b.GEAR[k],31,ui.GOLD)
		ui.text(pane+Vector2(0,104),entry[0],24,ui.PAPER,false,false,content)
		ui.text(pane+Vector2(0,149),entry[1],21,ui.PALE,false,false,content)
		ui.text(pane+Vector2(0,215),("正在使用" if worn else "背包中" if own else "尚未获得")+"    /    当前装备",21,ui.JADE if own else ui.PALE)
		for i in SLOTS.size():
			var key=SLOTS.keys()[i]
			var at=pane+Vector2(i*content/3,244)
			var n=d.slots[key]
			ui.box(Rect2(at,Vector2(content/3-10,140)),Color("0d2631"),15)
			at+=Vector2(content/6-5,0)
			ui.text(at+Vector2(0,23),SLOTS[key],19,ui.PALE,true)
			if n!="": crest(ui,at+Vector2(0,68),n)
			ui.text(at+Vector2(0,115),b.GEAR.get(n,"空位"),21,ui.GOLD if n!="" else ui.PALE,true)
		if worn: ui.text(pane+Vector2(0,448),"正在佩戴 · 换下后物品会保留在背包里",22,ui.JADE)
		elif own: ui.button(pane+Vector2(content/2,448),content,"换上"+b.GEAR[k],"equip_"+k,true)
		else: ui.button(pane+Vector2(content/2,448),content,"追踪获取地点","find_"+entry[2],true)
