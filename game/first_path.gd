extends RefCounted
# A local commission. Only durable facts live in the journey. Destinations
# are calculated again after a retreat, a thaw or an out-of-order discovery.
const Valley=preload("res://valley.gd")
const POST=Vector2(43,121)
const SOUTH=Vector2(39,107)
const NORTH=Vector2(39,100)
const INTRO=[
	["山外来信   /   盛夏","你是个靠送信攒路费的旅人，会引水，也会霜结。","今天，冒险者公会派你来折枝驿，回一封求援信。","重读来信",Vector2(39,121)],
	["求援信   /   陶茵","“山下已经七天没听见泉响了。昨天，孩子们","站在盛夏的屋檐下，竟接到了一把雪。”","望向山顶",Vector2(46,119)],
	["蓄水庭   /   同一日","山顶的育种庭还在落雪。是谁把冬天留在了这里？","老冒险者教过你，火能退兽，水结成冰就能铺路。","循声下山",Vector2(42,14)],
	["折枝驿   /   勘察学徒 · 夏芒","“送信的旅人？我是夏芒，也在找失踪的山泉。","左边柜台找阿禾。交完信，来找我一起上山！”","去柜台递信",Vector2(41,118)]
]
var frame=0
var age=0.0
var greeting=""
var speaker=""
var greet_until=0.0
var seen={}
var spoken={}
var last=""
var flash=0.0

# The same engraved fish on the valve face and the inspection card.
static func carving(canvas,at,scale):
	var dark=Color("5b3929")
	var brass=Color("fbd379")
	for r in [Rect2(-3,-5,2,2),Rect2(1,-5,2,2),Rect2(-2,-4,4,2),Rect2(-1,-2,2,7),Rect2(-2,-1,4,5),Rect2(-3,0,6,3)]:
		canvas.draw_rect(Rect2(at+(r.position+Vector2(0,1))*scale,r.size*scale),dark)
	for r in [Rect2(-3,-5,2,2),Rect2(1,-5,2,2),Rect2(-2,-4,4,2),Rect2(-1,-2,2,7),Rect2(-2,-1,4,5),Rect2(-3,0,6,3)]:
		canvas.draw_rect(Rect2(at+r.position*scale,r.size*scale),brass)
	canvas.draw_rect(Rect2(at+Vector2(0,2)*scale,Vector2.ONE*scale),dark)

static func active(g):
	return g.s.get("first",{}).get("active",false)

static func focus(g):
	return active(g) and g.s.navigation in ["auto","story"] and g.guild.watch==""

# Label, destination, instruction, highlighted input, nearby object, chapter.
static func step(g):
	var s=g.s
	var q=s.first
	var p=s.p.pos
	if not q.has("letter"):
		return ["把信交给柜台的阿禾",g.DESK,"左手拖动圆盘，跟金色脚印走。靠近后点「递信」","use","desk",1]
	if not q.has("well"):
		return ["去应急井装水",Valley.POINTS.well[0],"山泉断了。到井边点「打水」，补满水囊、干粮和体力","use","well",2]
	if not q.has("cut"):
		return ["斩开挂着路铃的草绳",POST,"靠近铃架两步内，按住右下「剑」挥斩，拿到路铃","attack","",2]
	if not q.has("roll"):
		return ["试一次侧闪",p,"左手拖动，右手点「闪避」。也可只点闪避，沿面向冲刺","dash","",2]
	if not q.has("chart"):
		return ["在地图上找北门",Vector2(39,114),"点顶部任务栏或右上「地图」，确认北门的方向","map","",3]
	var beast=g.by_id("gate")
	if beast!=null and beast.hp>0:
		var close=p.distance_to(beast.pos)<2.3
		var warning=beast.warn>0
		var hint="走向北门。八步内点「火球」自动瞄准，再近身按住剑连斩"
		if close: hint="按住「剑」连斩，第三击扫开它。精力低时也能出剑"
		if warning: hint="红线！向侧面拖动，同时点「闪避」"
		return ["赶开堵路的北门兽",beast.pos,hint,"dash" if warning else ("attack" if close else "fire"),"",3]
	if not q.has("sign"):
		return ["读夏芒的浅槽木牌",Valley.POINTS.sign[0],"沿路捡矿石，靠近木牌点「读刻字」，看看怎么过溪","use","sign",4]
	var home=q.has("rubbing")
	if (home and p.y<106) or (not home and p.y>101):
		if p.distance_to(NORTH if home else SOUTH)>5:
			return ["回北岸浅槽" if home else "前往南岸浅槽",NORTH if home else SOUTH,"循金色脚印回到浅槽。走近溪边才能引水铺冰","", "",5 if home else 4]
		if s.ice.has(0):
			return ["趁冰未化过溪",SOUTH if home else NORTH,"沿亮蓝的冰面往"+("下" if home else "上")+"走。冰化后可以再造","", "",5 if home else 4]
		var ice=s.trough.has(0)
		return ["回程 · 再铺冰桥" if home else "在浅槽铺一座冰桥",NORTH if home else SOUTH,"靠近浅槽，点「引水」再点「霜结」。每次用 14 精力" if not ice else "水已引入！点「霜结」，沿蓝色冰桥过溪","ice" if ice else "water","",5 if home else 4]
	if not home:
		if not s.done.has("storm"):
			return ["开岸边的雷纹宝箱",Valley.POINTS.storm[0],"夏芒说箱里留着一招对付群兽的法术。靠近后打开","use","storm",4]
		return ["查验山脚的回水铜管",Valley.POINTS.pipe[0],"看鱼头朝哪边。紫色的连雷能打群兽，受伤点左下干粮","use","pipe",5]
	return ["把拓片交回阿禾手里",g.DESK,"回柜台点「交拓片」。找不到路，点顶部目标看金线","use","desk",6]

func tick(app,dt):
	age+=dt
	var g=app.g
	if app.page=="overture":
		var at=INTRO[frame][4]+Vector2(-1.7,0.75)*exp(-age*0.52)
		app.land.update_camera(at,age)
	if app.page!="" or g.guild.watch!="": return
	var s=g.s
	if active(g):
		var q=s.first
		if q.has("well") and not q.has("cut") and s.p.swing>0 and g.in_reach(POST,2.1):
			s.p.look=s.p.pos.direction_to(POST)
			q.cut=true
			g.save_next=true
			app.toast("草绳断了。路铃系上了剑柄！","droplet")
		elif q.has("cut") and not q.has("roll") and s.roll>0:
			q.roll=true
			g.save_next=true
			app.toast("剑柄上的路铃响了。闪避会消耗精力，歇一会儿就好。","droplet")
		var label=step(g)[0]
		if label!=last:
			last=label
			flash=s.clock+1.2
	if greet_until+5>s.clock or g.enemy(s.p.pos,7)!=null or g.radio.active(g): return
	for id in g.guild.IDS:
		var a=g.guild.actor(s,id)
		if a.hp<=0 or not g.in_reach(a.pos,3.5) or seen.get(id,-100.0)+90>s.clock: continue
		seen[id]=s.clock
		speaker=id
		greet_until=s.clock+4
		var line={"xia":"听见水声了吗？我只听见管子里的风。","shi":"我去看看西桥的草药，受了伤别硬撑。","mi":"雪落在苗床上，能保住种子……可这才六月啊。","tao":"井水还够用。出门前记得装满。","wu":"河对岸那口箱子，一到雷雨天就响。"}.get(id,g.guild.PEOPLE[id][2]+"。")
		if s.p.hp<55: line="你在流血！快吃点干粮，我帮你望风。"
		elif s.get("first",{}).has("rubbing") and not s.done.has("first_report"): line="铜锈印在你袖口了。快把拓片送回柜台吧。"
		elif s.done.has("first_report") or s.paid or seen.size()>=5 and s.clock>90:
			var jobs=g.s.folk[id].jobs
			if jobs and jobs[0] in g.guild.ROUTES:
				line="我正要"+g.guild.ROUTES[jobs[0]]+"，回头聊！"
			else:
				# No manufactured small talk. Prefer a real receipt in this area,
				# once per journey. The voice model handles open conversation.
				var local=g.s.currents.book.filter(func(row):return id in row.get("actors",[]) and g.map.area(g.currents.SITES[row.k][2+row.v][1])==g.map.area(a.pos))
				if local.is_empty():
					greet_until=0
					speaker=""
					continue
				var row=local.back()
				line=g.currents.SITES[row.k][2+row.v][0]+"那回，"+row.text.get_slice("，",1)+"。"
		if spoken.get(id)==line:
			greet_until=0
			speaker=""
			continue
		spoken[id]=line
		greeting=g.guild.tag(id)+"  ·  "+line
		break

func overheard(g):
	if speaker=="" or g.s.clock>=greet_until: return false
	var actor=g.guild.actor(g.s,speaker)
	return actor.hp>0 and g.near(actor.pos,5.5) and not g.radio.active(g) and g.enemy(g.s.p.pos,7)==null

func start(app):
	frame=0
	age=0
	app.show_page("overture")
	app.play("droplet")

func handle(app,id):
	var g=app.g
	var s=g.s
	if id=="intro":
		start(app)
		return true
	if id=="rehearse":
		if app.page=="pause" and g.save(): app.rehearse()
		return true
	if id=="return_save":
		app.leave_rehearsal()
		return true
	if id=="turn":
		if app.page!="overture": return true
		frame+=1
		age=0
		if frame<INTRO.size():
			app.play("ice" if frame==2 else "droplet")
			return true
		s.first={"active":true}
		var foe=g.by_id("gate")
		if foe!=null and foe.hp==foe.max_hp:
			# Survive an opening fireball and burn, allowing a dodge and follow-up.
			foe.max_hp=82
			foe.hp=foe.max_hp
		s.begun=true
		app.show_page("")
		app.play("seal")
		g.save()
		return true
	if id=="free_walk":
		if app.practice:
			app.leave_rehearsal()
			return true
		s.begun=true
		if active(g):
			s.first.active=false
			var foe=g.by_id("gate")
			if foe!=null and foe.hp==82:
				foe.hp=48
				foe.max_hp=48
		app.show_page("")
		g.save()
		app.toast("自由探索  ·  点顶部目标查看路线，暂停可重温序章","click")
		return true
	if not active(g): return false
	var q=s.first
	if id=="map" and q.has("roll") and focus(g):
		q.chart=true
		g.save_next=true
	if id=="use" and focus(g):
		var key=app.shown_site
		if key!=step(g)[4] or not g.nearby().any(func(row):return row[0]==key): return false
		match key:
			"desk": app.show_page("first_back" if q.has("rubbing") else "first_letter")
			"well":
				g.interact("well")
				if not g.vault.failed: app.show_page("first_rope")
			"sign": app.show_page("first_sign")
			"pipe":
				g.interact("pipe")
				if s.done.has("pipe") and not g.vault.failed: app.show_page("first_pipe")
			_: return false
		return true
	if id=="first_wrong":
		app.show_page("first_listen")
		return true
	if id=="first_paid":
		if app.page!="first_back" or not q.has("rubbing") or not g.at_desk(): return true
		var before=s.duplicate(true)
		q.active=false
		s.food+=2
		s.pack.append("ore_first")
		s.navigation="story"
		if not s.joined: s.solo=true
		if g.commit(before,"first_report","送回铜管拓片，阿禾把它钉在了柜台上"):
			speaker=""
			greeting=""
			app.show_page("first_end")
			app.play("seal")
		return true
	var events={"first_accept":["first_letter","letter",g.DESK],"first_kit":["first_rope","well",Valley.POINTS.well[0]],"first_read":["first_sign","sign",Valley.POINTS.sign[0]],"first_copy":["first_pipe","rubbing",Valley.POINTS.pipe[0]]}
	if events.has(id):
		var e=events[id]
		if (app.page==e[0] or (app.page=="first_listen" and id=="first_copy")) and g.in_reach(e[2],2.4):
			var before=s.duplicate(true)
			q[e[1]]=true
			var msg={"letter":"接下委托 · 查明山泉的去向","well":"井水装好了 · 去取路铃","sign":"记下手势 · 引水，再霜结","rubbing":"取得铜管拓片 · 回驿报信"}
			if g.commit(before,"path_"+e[1],msg[e[1]]): app.show_page("")
		return true
	return false

func copy(id,practice):
	match id:
		"first_letter": return ["阿禾    /    折枝驿值夜人",["“陶茵盼了好久的回信！公会终于派人来了。”","“以前只要山上化雪，井边的铜管就会唱歌。","这几天，连一滴水都没回来。”","“去溪对岸看看那段铜管，拓下管上的痕迹带回来。","我在柜台等你。出门前，先去右边的井边装满水。”"],[["再看看","close"],["我去查铜管","first_accept",1]]]
		"first_rope": return ["井沿下的路铃",["井绳放到最后一结，才听见一声轻响。","一只小铜铃悬在左下方，纸签是夏芒的字。","“割开草绳，系在剑上。遇到野兽别急着冲，","看它低头，往旁边一闪，听铃响。”"],[["去取路铃","first_kit",1]]]
		"first_sign": return ["浅槽木牌    /    夏芒留下的刻字",["“我在这儿摔湿过三双靴子。你可别笑！”","“靠近水边，先引水填槽，再用霜结搭桥。","冰面撑不了多久，走正中，直往北。”","“没精力就站一会儿，或吃干粮。西边也有木桥。”"],[["去试一次","first_read",1]]]
		"first_pipe": return ["回水铜管    /    贴近听一听",["铜管上刻着一条游鱼，鱼头朝向山下的折枝驿。","你抹掉青苔。锈痕顺着鱼头往下淌，指腹却沾了干灰。","贴上冰凉的管壁。井边的水会响，这里却只有风。","该给阿禾带回什么消息？"],[["水还在往山下流","first_wrong"],["回水停了，拓下锈痕","first_copy"]]]
		"first_listen": return ["再看一眼鱼纹",["山上那头高，驿站这头低。鱼头指着下山的路。","旧水痕还在，今天却没有水声。","雪没有化，还是有什么拦住了回水？"],[["拓下断流的痕迹","first_copy",1]]]
		"first_back": return ["阿禾    /    柜台上空出了一角",["“回来了？你听见铜管唱歌了吗？”","你摇摇头，把纸铺平。鱼纹清晰，纸上一点水都没有。","“那就得查上头的闸了。留张拓片给我吧，","我得让后面来取水的人也知道。”"],[["等一等","close"],["交付拓片","first_paid",1]]]
		"first_end":
			var choices=[["追查鱼骨","trails56"],["找人结伴","guild"],["上山找霜晶","close",1]]
			if practice: choices=[["回到原旅程","return_save",1]]
			return ["回水无声    /    委托完成",["阿禾在拓片旁画了一朵小雪花。","“替我带一枚山顶水尺上的霜晶回来吧。","我要弄明白，究竟是什么冻住了我们的夏天。”","谢礼已收下    矿石 × 1    干粮 × 2","雷纹宝箱北边有只热陶枕。也可点「寻迹」查鱼骨。" if not practice else "这次练习的收获只留在回忆里。"],choices]
		"first_menu": return ["盛夏的雪园    /    行路",["委托进度会随旅程保存。可随时收起指引，自由探索。","公会里可以邀人同行，打开「人间见闻」能回应求助。"],[["回到路上","close",1],["手记","journal"],["术典","study_magic"],["公会","guild"],["传闻","rumors"],["退出练习" if practice else "跳过引导","free_walk"]]]
	return []
