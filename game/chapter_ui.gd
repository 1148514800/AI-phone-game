extends RefCounted

const POS=preload("res://valley.gd").POINTS
const AQUA=Color("92f5ea")
const CYAN=Color("41d2e9")
const GILT=Color("ffdd7c")
const PINE=Color("17484f")
const ALARM=Color("ff653f")

static func copy(g,id):
	var s=g.s
	var c=s.garden
	var opts=[]
	var ch=g.chapter
	var title="回水主闸   /   "+ch.NAMES[c.mode]
	var cancel=["再想想","garden_gate"]
	var status="花床已经枯萎，改变水量也救不回失去的花。" if c.lost else "水量可以再调，枯死的花却不会复生。"
	match id:
		"garden_gate":
			if not s.sample:
				return [title,["山泉进了制冷管，却没流回驿站。","先去东边水尺查验霜晶，再回来调水。"],[["知道了","close",1]]]
			for mode in ["flow","keep","split"]:
				if mode!=c.mode: opts.append([ch.NAMES[mode],"garden_"+mode,1])
			return [title,["放流恢复供水。限流保住花，山下只得到一部分水。","分流器已经接好，两头都能供水。" if c.mode=="split" else "阀座已经就绪，可直接选择分流。" if ch.ready(c) else "夹具已备好，先去西边固定漏水阀座。" if c.clamp else "分流两头都顾得上，要先去西工坊修理。",status],opts]
		"garden_flow":
			opts=[cancel]
			if not c.lost and c.seed=="": opts.append(["先去留种","garden_seek"])
			opts.append(["确认放流","garden_confirm",1])
			var warning="花床失去低温会永久枯萎，不能再采样。"
			if c.lost: warning="花床已枯萎。关掉制冷不会损失背包里的样本。"
			elif c.seed!="": warning="花床会永久枯萎，已留下的样本与术式保留。"
			return ["打开旁路，关闭制冷？",["山泉恢复。驿站休整时干粮补足至五份。",warning],opts]
		"garden_keep":
			var plants="种园保持低温，东边苗圃可以采完整植株。"
			if c.lost: plants="重新接通制冷，已枯萎的花床无法复原。"
			elif c.seed=="full": plants="种园保持低温，已采集的样本保留。"
			return ["保留制冷，调低进水？",["少量山泉回到山下。驿站干粮补足至四份。",plants],[cancel,["确认限流","garden_confirm",1]]]
		"garden_split":
			if not ch.ready(c):
				var hint="先去西工坊击退霜冠藤，用台上的铜材制成夹具。"
				if c.clamp: hint="夹具已带在身上。向西去漏水阀座，固定住它。"
				return ["修复分流   /   准备", [hint,"阀座能保持锁定。回来接通分流时才会用掉夹具。",status],[cancel,["指引路线","garden_track",1]]]
			return ["接通两条水路？",["山泉恢复，制冷继续运转。驿站干粮补足至五份。","阀座已经修好，不再消耗夹具。" if c.mended else "成功后夹具将留在主闸。",status],[cancel,["确认分流","garden_confirm",1]]]
		"garden_after":
			var tip="去屋顶读古道刻图，或先到东面苗圃看看。"
			if c.charted: tip="路线已记进手记，可以沿屋顶维护道回驿。"
			elif c.lost: tip="去屋顶读刻图，那里也能走维护道回驿。"
			return ["主闸   /   水流已改变",[ch.summary(g),tip],[["继续","close",1]]]
		"garden_shop":
			if c.relic: return ["西工坊   /   铜镜已佩戴",["闪避时能扫开近身的飞刺。","阀座已经锁好，去主闸调水。" if c.seal else "漏水阀座在东北，夹具已备好。"],[["明白","close",1]]]
			if g.by_id("briar").hp>0:
				return ["西工坊   /   霜冠藤",["它耐雷。躲开冰刺破甲，趁血条变绿时用火球。","先引水再霜结，冻住它能打断冰刺。半血后小心连射。"],[["迎战","close",1]]]
			return ["西工坊   /   旧图纸",["用台上的铜片和螺栓，就能做一副维修夹具。","还有块镀银铜镜，佩戴后闪避能扫开近身的飞刺。"],[["稍后","close"],["制作并佩戴","garden_craft",1]]]
		"garden_nut":
			if c.seal: return ["漏水阀座   /   已锁定",["水压稳定了。去东面的主闸接通分流。"],[["好","close",1]]]
			if not c.clamp: return ["漏水阀座",["裂纹正冒着白雾。西南的工坊里有图纸和铜材。"],[["去看看","close",1]]]
			return ["漏水阀座   /   夹具就位",["在阀座旁站稳三秒。走动或受伤会中断。","同行伙伴靠近会帮你加快进度，独自也能完成。"],[["稍后","close"],["握紧夹具","garden_fix",1]]]
		"garden_bed":
			if c.lost: return ["枯萎的花床",["曾经覆盖霜花的土地上，只剩几片薄薄的叶脉。","仍能使用已经习得的踏雪术。" if c.seed!="" else "这片苗圃已经无法采样。"],[["离开","close",1]]]
			if c.seed=="full": return ["霜花苗圃   /   样本已存",["踏雪术能湿润附近的敌人。湿润后再闪避，就能冻住它们。"],[["好","close",1]]]
			if c.mode!="":
				return ["整株霜花   /   踏雪术",["低温恢复，花终于结籽了。","闪避落地时湿润附近敌人，已经湿润的会被冻住。"],[["稍后","close"],["完整采样","garden_collect",1]]]
			if c.seed=="cut": return ["霜花苗圃   /   幼苗已留存",["保持低温，调水后再来，就能取到完整植株。"],[["明白","close",1]]]
			return ["霜花苗圃   /   踏雪术",["先留一株幼苗。闪避落地时能湿润附近敌人。","保住花床，调水后再次采样能学会冻结。"],[["稍后","close"],["保留幼苗","garden_collect",1]]]
		"garden_roof":
			if c.mode=="": return ["屋顶刻图",["霜盖着古道刻线。先到水尺西侧的主闸调水。"],[["明白","close",1]]]
			if not c.charted:
				return ["屋顶刻图   /   霜层下的古道",["一股细流淌进刻槽，指向远方的隘口。","这块石板搬不走，好在能把路线记下来。"],[["稍后","close"],["记下路线","garden_read",1]]]
			return ["第一章完   /   盛夏的雪园",[ch.summary(g),"已记下穿越山脊的古道。下一片地区尚未开放。","沿维护道全队回驿，带上霜晶去柜台交接。" if not s.paid else "霜晶已交接。可以留在这里，或沿维护道全队回驿。"],[["留在山顶","close"],["回折枝驿","garden_depart",1]]]
	return ["雪园",[],[["返回","close"]]]

static func _tile(l,key,at,x,y,w=1,h=1):
	var source=Rect2(x*16,y*16,w*16,h*16)
	l.draw_texture_rect_region(l.TEX[key],Rect2(at.round()-source.size/2,source.size),source)

static func paint(l):
	var s=l.g.s
	var c=s.garden
	var ch=l.g.chapter
	if l.camera.y>100 and c.mode!="":
		var well=POS.well[0]*16
		for j in (5 if c.mode=="keep" else 12):
			var z=well+Vector2(j-8,fmod(j*5+l.t*23,13.0)-9)
			l.draw_rect(Rect2(z.round(),Vector2(3,4)),AQUA if j%4 else CYAN)
		return
	if l.camera.y>37: return
	var roof=POS.garden_roof[0]*16
	var flowers=POS.garden_bed[0]*16
	if l.bounds.has_point(POS.garden_roof[0]):
		# Tiled wood, steps and a frosted route engraving.
		for x in range(-1,8):
			_tile(l,"House",roof+Vector2(16*x,14),10 if x==-1 else (12 if x==7 else 11),16)
		for z in [-1,1]: _tile(l,"House",roof+Vector2(z*18,-1),31,11)
		l.draw_polyline(PackedVector2Array([roof+Vector2(-7,-1),roof+Vector2(-3,-6),roof+Vector2(1,-2),roof+Vector2(6,-8)]),GILT if c.mode!="" else Color("dce4e3"),1.5)
	if l.bounds.has_point(POS.garden_bed[0]):
		for y in [-1,1]:
			var origin=flowers+Vector2(0,y*17-4)
			l.draw_rect(Rect2(origin-Vector2(48,9),Vector2(96,18)),Color("966340"))
			l.draw_rect(Rect2(origin-Vector2(45,7),Vector2(90,12)),Color("573c41"))
			for j in 6:
				var z=origin+Vector2(16*j-40,-5)
				if c.lost:
					# Dry brown stems, visibly empty even after cooling restarts.
					z+=Vector2(0,5)
					l.draw_line(z+Vector2.DOWN*3,z-Vector2(1,4),Color("985943"),2)
					l.draw_line(z+Vector2(0,-1),z+Vector2(4,-3),Color("c48b50"),2)
					l.draw_rect(Rect2(z+Vector2(-5,-6),Vector2(5,3)),Color("d09559"))
				else:
					_tile(l,"Nature",z,1 if (j+y)%3 else 2,14)
					l.draw_rect(Rect2(z+Vector2(-1,-7+int(sin(l.t*2+j))),Vector2(2,3)),AQUA)
		if not c.lost:
			for j in 15:
				var z=flowers+Vector2(sin(79*j+0.4*l.t)*43,-fmod(j*17+l.t*10,55.0)+19)
				l.draw_rect(Rect2(z.round(),Vector2(2,2)),AQUA)
	var gate=POS.garden_gate[0]*16
	if l.bounds.has_point(POS.garden_gate[0]):
		_tile(l,"Pipes",gate+Vector2(23,0),1,0,3,1)
		for side in [-1,1]:
			if side<0: l.draw_line(gate-Vector2(29,0),gate,Color("f9be76"),6)
			var open=(side<0 and c.mode!="") or (side>0 and c.mode!="flow")
			for j in 7:
				var z=gate+Vector2(side*(10+fmod(j*6+l.t*17,38.0)),0)
				if open: l.draw_rect(Rect2(z.round(),Vector2(3,2)),AQUA)
		_wheel(l,gate,c.mode!="")
	var nut=POS.garden_nut[0]*16
	if l.bounds.has_point(POS.garden_nut[0]):
		_wheel(l,nut,c.seal)
		if not c.seal:
			for i in 13:
				var phase=fmod(l.t*1.8+i*0.13,1)
				var z=nut+Vector2(sin(i*13.0)*phase*14,-phase*35)
				l.draw_rect(Rect2(z.round(),Vector2(3,4)),Color(AQUA,1-phase))
		if ch.work>=0:
			l.draw_rect(Rect2(nut-Vector2(23,36),Vector2(46,7)),PINE)
			l.draw_rect(Rect2(nut-Vector2(21,34),Vector2(42*ch.work/ch.HOLD,3)),GILT)
	var m=l.g.by_id("briar")
	if m!=null and m.hp>0 and (l.bounds.has_point(m.pos) or m.root_warn>0):
		l.draw_circle(m.pos*16,17,Color("79e9ff58"))
		for i in 4:
			var a=Vector2.RIGHT.rotated(l.t+i*TAU/4)
			l.draw_rect(Rect2((m.pos*16+17*a).round(),Vector2.ONE*3),AQUA)
		if m.root_warn>0:
			for patch in ch.patches(m):
				var z=patch*16
				var size=16*ch.ROOT_RADIUS
				l.draw_circle(z,size,Color("ff543055"))
				l.draw_arc(z,size,0,TAU,36,ALARM,2)
				l.draw_arc(z,size*minf(m.root_warn/l.g.combat.boss.ROOT,1.0),0,TAU,36,GILT,1.8)
				for j in 8:
					var a=Vector2.RIGHT.rotated(j*TAU/8)
					l.draw_line(z+a*(size-5),z+a*(size+4),Color.WHITE,2)

static func _wheel(l,at,open):
	l.draw_circle(at,10,PINE)
	for i in 6:
		var a=Vector2.RIGHT.rotated(i*PI/3+l.t*(1.2 if open else 0))
		l.draw_line(at,at+a*10,AQUA if open else GILT,2.5)
	l.draw_arc(at,9,0,TAU,12,AQUA if open else GILT,2)
	l.draw_circle(at,3,Color("fff3be"))
