extends RefCounted
const HUE={"dew":"80eedb","echo":"ffd875","wake":"99c9ff"}

static func trails(g,content):
	var c=g.s.currents
	var e=c.open
	if e:
		var text="同行邀约" if e.phase=="offer" else g.currents.TITLE[e.k]
		content[2].append([text,"current58",1])
		if not g.wild.offer and (g.s.wild.worn=="" or e.phase=="offer"):
			content[1][0]=g.guild.tag(e.lead)+"想邀你同行 · 点「同行邀约」" if e.phase=="offer" else e.cause
	elif c.book:
		var active=c.after.keys().any(func(key):return g.currents.relief.active(g,key))
		content[2].append(["手记 · 有余波" if active else "异象手记","history58"])
	if g.s.done.has("first_report") or g.s.clock>=205 or c.book: content[2].append(["术理研习","lab59_dew"])
	if not preload("res://first_path.gd").focus(g): content[2].append(["守路印记","stone_guide"])
	return content

static func copy(g):
	var s=g.s
	var c=s.currents
	var w=g.currents
	var e=c.open
	if not e:
		var history=[]
		for row in c.book.slice(-3):
			history.append(row.text)
		for k in c.lore: history.append(w.SKILL[k]+" · "+w.EFFECT[k])
		if not history: history=["山风安静，暂时没有新的痕迹。"]
		return ["旅途余波",history,[["回寻迹","trails56"]]]
	var k=e.k
	var a=w.site(e,e.scan)
	var opts=[]
	var lines=[e.cause]
	var title=w.TITLE[k]+"   /   "+a[0]+"  ·  %d秒"%maxi(0,ceili(e.end-s.clock))
	var here=g.in_reach(a[1],2.5)
	if e.phase=="offer":
		lines.append(g.guild.tag(e.lead)+"邀你合勘 · %d秒内回应 · 到场才共享见闻"%maxi(0,ceili(e.due-s.clock)))
		if e.said!="": lines.append(e.said.left(30))
		opts.append_array([["答应同行","cur58_yes",1],["暂不同行","cur58_no"]])
	elif e.crew:
		var names=[]
		for id in e.crew: names.append(g.guild.tag(id))
		lines.append("、".join(names)+" · "+w.status(g,e.lead)+(" · 同伴供粮" if e.share else ""))
	if e.scan:
		lines.append("印记 · "+w.SIGNS[k][e.clue])
		if k=="wake": lines.append("引火还剩%d秒 · 熄灭后可回去再取"%maxi(0,ceili(e.get("ember",s.clock)-s.clock)))
		elif k=="echo": lines.append("留意金色风眼 · 风刃能截住倒刺")
		else: lines.append("手动通渠用一份水 · 施术或借甲可省水")
		if here:
			if w.join_ready(g,e): opts.append(["一起动手","cur58_join",1])
			elif e.signed: lines.append("等同伴完成辨纹再一起动手，独自处置不算合勘")
			var who=w.ready_peer(g,e)
			if who!="": opts.append([g.guild.tag(who)+"辨流 · 26精","cur58_pair"])
			var spell=w.spell(g,"player",k)
			if spell!="": opts.append([g.study.NAMES[spell]+" · 26精","cur58_spell"])
			if g.study.equipped(g,"player",w.EQUIP[k]): opts.append(["借"+g.study.GEAR[w.EQUIP[k]],"cur58_gear"])
			for j in 2: opts.append([w.HAND[k][j],"cur58_"+str(j)])
	elif here: opts.append(["取引火" if k=="wake" else "取水辨纹" if k=="dew" else "察看痕迹","cur58_scan",1])
	else: lines.append("先到"+a[0]+"找痕迹。也可以先让别人去。")
	var pressure=w.relief.assessment(g,k,e)
	if pressure.need>1 and lines.size()<6:
		var who=w.ready_peer(g,e)
		var suggestion="辨纹%d层起，单术%d层起"%[1+w.lab.solo_bonus(g,"player",k,"trace"),2+w.lab.solo_bonus(g,"player",k,"spell")]
		if who!="" and w.relief.complements(g,k,"player",who): suggestion=g.guild.tag(who)+"与你互补"
		lines.append(pressure.cause+" · 复查约需%d层 · "%pressure.need+suggestion)
		if pressure.need<4:
			var risk={"echo":"是否又有矿车通过","dew":"药草余量","wake":"海上天气"}
			lines.append("复查还看"+risk[k]+"。未稳住可循残环补救。")
	elif lines.size()<5: lines.append(w.SKILL[k]+" · "+w.EFFECT[k])
	if not here and s.navigation!="current": opts.append(["标出路线","cur58_track",1])
	if s.navigation=="current" and not here: opts.append(["放下追踪","cur58_unpin"])
	if not here and c.book: opts.append(["近日见闻","history58"])
	if opts.size()<6: opts.append(["稍后","close"])
	return [title,lines,opts]

static func history(g):
	var rows=[]
	var w=g.currents
	var c=g.s.currents
	for row in c.book.slice(-3): rows.append(row.text)
	for k in c.lore: rows.append(w.SKILL[k]+" · "+w.EFFECT[k])
	return ["旅途余波",rows,[["回寻迹","trails56"]]]

static func draw(land):
	var g=land.g
	var s=g.s
	var w=g.currents
	var c=s.currents
	var e=c.open
	for k in c.after:
		var f=c.after[k]
		var site=w.SITES[k][2+f.v][1]
		if f.has("need511") and f.until>s.clock and (f.get("side511",false) or w.relief.active(g,k)):
			var point=w.relief.POINT[k]
			if land.bounds.grow(5).has_point(point):
				var relic=g.wild.pos[w.lab.LORE[k]][0]
				if f.get("side511",false): emblem(land,k,point*16,land.t,true)
				else: trail(land,k,relic,point,f.won)
		if f.until>s.clock and not f.won and land.bounds.has_point(site):
			land.draw_arc(site*16,14+sin(land.t*3),.4,5.1,16,Color("ff9274"),2)
		if f.until>s.clock and f.won and land.bounds.has_point(site):
			emblem(land,k,site*16,land.t,true)
			if f.has("audit"):
				var ring=clampf((f.audit-s.clock)/64.0,0,1)
				land.draw_arc(site*16,20,-PI/2,TAU*ring-PI/2,28,Color(HUE[k]),1.5)
				for i in 4:
					land.draw_rect(Rect2(site*16+Vector2(i*5-9,-25),Vector2(3,3)),Color(HUE[k]) if i<f.strength else Color("243444"))
	if e:
		for j in 2:
			var at=w.site(e,j==1)[1]
			if not land.bounds.has_point(at): continue
			if j==0 or e.scan or e.read: emblem(land,e.k,at*16,land.t,false)
			if int(e.scan)==j:
				var tint=Color(HUE[e.k])
				land.mark(at*16+Vector2(0,-27+sin(land.t*4)*2),tint)
		if e.k=="echo" and e.get("shot_at",0)>s.clock:
			var origin=w.site(e,true)[1]*16
			land.draw_line(origin,e.aim*16,Color("ffd875",.65),1)
			land.draw_arc(e.aim*16,7+sin(land.t*12)*2,0,TAU,12,Color("ffd875"),1)
		for id in e.crew:
			var person=g.guild.actor(s,id)
			if not land.bounds.has_point(person.pos): continue
			var center=(person.pos*16).round()+Vector2(0,-26)
			var tone=Color(HUE[e.k])
			land.draw_line(center-Vector2(3,0),center+Vector2(3,0),Color("152936"),4)
			land.draw_line(center-Vector2(2,0),center+Vector2(2,0),tone,2)
			if id==e.lead: land.draw_rect(Rect2(center-Vector2(1,3),Vector2(2,3)),tone)

static func emblem(land,k,at,t,calm):
	var tint=Color(HUE[k])
	var beat=sin(t*2.6)
	var shade=Color("122936")
	var a=at.round()
	land.draw_arc(a,13+beat,0,TAU,16,Color(tint,.48),1)
	if k=="dew":
		for j in 7:
			var pt=(a+Vector2(-15+j*5,5+sin(j*2.4)*4)).round()
			land.draw_line(pt,pt+Vector2(1,-5),shade,2)
			land.draw_rect(Rect2(pt-Vector2(1,7),Vector2(4,3)),Color("a3ed83") if calm else Color("c8edff"))
			if not calm: land.draw_rect(Rect2(pt-Vector2(0,11+int(fposmod(t*8+j*4,9))),Vector2(1,2)),tint)
	elif k=="echo":
		for j in 3:
			var angle=t*(1.4 if not calm else .55)+j*TAU/3
			land.draw_arc(a,16+beat,angle,angle+1.5,8,tint,1.3)
			land.draw_rect(Rect2((a+Vector2.from_angle(angle)*16).round(),Vector2(3,2)),Color("fff7cc"))
	else:
		for side in [-1,1]:
			var lamp=(a+Vector2(11*side,-10+beat*2)).round()
			land.draw_line(lamp,lamp+Vector2(0,14),shade,2)
			land.draw_circle(lamp,8,Color(tint,.24))
			land.draw_rect(Rect2(lamp-Vector2(3,4),Vector2(6,8)),shade)
			land.draw_rect(Rect2(lamp-Vector2(2,3),Vector2(4,5)),Color("ffe092") if calm else tint)
			for j in 3:
				var wave=a+Vector2(7*side+sin(2*t+j)*3,3*j)
				land.draw_line(wave,wave+Vector2(7*side,0),tint,1)


# Tiny flecks lead from each old carving to the uncovered side mechanism.
# No navigation target — follow fish, falling wings or drifting foam.
static func trail(land,k,relic,point,stable):
	var t=land.t
	var direction=relic.direction_to(point)
	var normal=direction.orthogonal()
	var tint=Color(HUE[k])
	var ink=Color("142a38")
	for i in 5:
		var phase=fposmod(t*.23+i*.2,1.)
		var at=(relic.lerp(point,.15+.73*phase)*16+normal*roundf(3*sin(phase*TAU+t*2))).round()
		var tip=at+direction*3
		var tail=at-direction*2
		if k=="dew":
			land.draw_line(tail,tip,ink,4)
			land.draw_line(at,tip,tint,2)
			land.draw_line(tail+normal*2,tail-normal*2,tint,1)
		elif k=="echo":
			var flap=normal*(2+roundf(sin(t*5+i)))
			land.draw_line(tail-flap,tip,ink,3)
			land.draw_line(tip,tail+flap,ink,3)
			land.draw_line(tail-flap,tip,tint,1)
			land.draw_line(tip,tail+flap,tint,1)
		else:
			land.draw_circle(at,3,ink)
			land.draw_circle(at,2,tint)
			land.draw_circle(at+Vector2(1,-1),1,Color.WHITE)
	var foot=point*16
	land.draw_rect(Rect2(foot-Vector2(11,1),Vector2(22,5)),ink)
	for i in 3:
		var a=foot+Vector2((i-1)*6,0)
		var height=5+i*3
		var lit=stable or i!=1
		land.draw_rect(Rect2(a-Vector2(3,height+1),Vector2(6,height+2)),ink)
		land.draw_rect(Rect2(a-Vector2(2,height),Vector2(4,height)),tint if lit else Color("e2765b"))
		land.draw_rect(Rect2(a-Vector2(1,height),Vector2(2,2)),Color.WHITE)
