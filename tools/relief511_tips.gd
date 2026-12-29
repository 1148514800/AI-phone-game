extends SceneTree
# Controlled snapshots. Trigger the actual menu action, inspect the HUD's drawing
# commands and run the real audit. No window, model, screen replay or user slot.
const Expedition=preload("res://expedition.gd")
const UI=preload("res://current_ui58.gd")
var checks=0
var failures=0
var page="research59"
var g
var tip=""
var received=[]

class Overlay:
	extends "res://hud.gd"
	var messages=[]
	var heads=[]
	func text(_at,word,_n=22,_c=PAPER,_centered=false,_shadow=false,_limit=0):
		messages.append(word)
		assert(measure(word,17)<=_limit)
	func box(_r,_color,_rad=15,_stroke=Color.TRANSPARENT,_w=2): pass
	func line(points,_c,_w=4): heads.append(points[1])
	func probe(world,at):
		messages.clear()
		heads.clear()
		s=world.s
		p=at
		center=Vector2(640,360)
		afterglow()

func _initialize(): call_deferred("run")
func toast(value,_style): tip=value

func check(ok,why):
	checks+=1
	if not ok:
		print("FAIL ",why)
		failures+=1

func denied(expected,command="bind59"):
	var before=g.s.duplicate(true)
	tip=""
	check(g.currents.lab.action(self,command) and tip==expected,"actual toast "+expected+" -> "+tip)
	check(g.s==before,"no resources spent on rejection "+expected)
	received.append(tip)

func access(k,v):
	var w=g.currents
	var c=g.s.currents
	var point=w.SITES[k][2+v]
	c.n+=1
	c.after.clear()
	c.after[k]={"load511":1,"strength":1,"won":true,"serial":c.n,"until":g.s.clock+300.,"pulse":g.s.clock,"audit":g.s.clock+64.,"v":v}
	c.book=[{"n":c.n,"k":k,"v":v,"actors":[],"player":false,"text":"受控样本"}]
	w.lab.active=k
	g.s.p.pos=Vector2(36,119)
	g.s.skills=[]
	received.clear()
	denied("回到"+point[0]+"的光圈内")
	g.s.p.pos=point[1]
	for spell in w.lab.PAIR[k]:
		denied("加固还缺"+g.study.NAMES[spell]+" · 在术典查找学法")
		g.s.skills.append(spell)
	g.s.energy=25
	denied("加固需要26精力")
	g.s.energy=26
	g.s.spell_cd=.01
	denied("等法术冷却后再试")
	g.s.spell_cd=0
	g.s.currents.after[k].audit=g.s.clock
	denied("复查已结束 · 翻看手记里的余迹")
	g.s.currents.after[k].audit=g.s.clock+64.
	check(w.lab.reinforce(g,k) and g.s.energy==0 and g.s.currents.after[k].strength==4,"valid on exact boundary "+k)
	check(not w.lab.panel(g)[2].any(func(option):return option[1]=="bind59"),"completed button removed")
	# Fault injection: a stale, no-longer-visible key with two simultaneous
	# rejection causes. Record the exact priority separately from ordinary UI.
	var done=g.s.duplicate(true)
	tip=""
	w.lab.action(self,"bind59")
	check(g.s==done,"stale confirmation cannot repeat the transaction")
	print("STALE ",JSON.stringify({"site":point[0],"energy":g.s.energy,"hidden":true,"actual":tip,"preferred":"本轮已验证过 · 等待复查","unaffected":g.s==done}))
	g.s.energy=100.
	g.s.spell_cd=0.
	denied("本轮已验证过 · 等待复查")
	print("ACCESS ",JSON.stringify({"k":k,"v":v,"site":point[0],"messages":received}))

func transfer():
	g.s.p.pos=Vector2(36,119)
	g.s.x.pos=g.s.p.pos+Vector2.RIGHT*4
	g.s.joined=true
	g.s.x.hp=82
	g.s.currents.lab.clear()
	g.currents.lab.active="dew"
	received.clear()
	denied("走到同伴身边再传习","teach59")
	g.s.x.pos=g.s.p.pos+Vector2.RIGHT
	g.s.folk.xia.trust.player=-1
	denied("同伴暂不愿传习","teach59")
	g.s.folk.xia.trust.player=1
	denied("两人都还在摸索 · 先观察，再验证两次","teach59")
	for id in ["player","xia"]:
		var n=g.currents.lab.note(g.s,id,"dew")
		n.seen=1
		n.proof=2
	denied("已学过这门术理 · 试试亲手验证","teach59")
	print("TRANSFER ",JSON.stringify({"messages":received}))
	g.s.joined=false

func signal_state(k,level):
	var s=g.s
	match k:
		"dew":
			s.market.herbs=2 if level==0 else 0
			s.market.patch=3 if level<2 else 1
		"echo": s.econ.sent.ore=s.currents.seen.echo+2*level
		"wake":
			for n in 300:
				s.sea.turns=n*6
				if g.sea.Folk.weather(s)==level: return
			check(false,"weather lookup")

func forecast(k):
	var s=g.s
	var c=s.currents
	c.after.clear()
	c.strain[k]=0
	c.open={"k":k,"v":0,"cause":"受控样本","phase":"open","load511":1,"scan":false,"end":s.clock+150.,"crew":[]}
	var expected="复查还看"+{"dew":"药草余量","echo":"是否又有矿车通过","wake":"海上天气"}[k]+"。未稳住可循残环补救。"
	var observed=[]
	for level in 3:
		signal_state(k,level)
		var need=g.currents.relief.assessment(g,k,c.open).need
		observed.append(need)
		var lines=UI.copy(g)[1]
		check(lines.has(expected) and lines.any(func(t):return "复查约需%d层"%need in t),"live condition without stacking "+k+str(level))
	check(observed==[2,3,3],"single extra live layer "+k)
	c.strain[k]=1
	var cap=UI.copy(g)[1]
	check(not cap.has(expected) and cap.any(func(t):return "复查约需4层" in t),"no risk above four "+k)
	c.strain[k]=0
	c.open={}
	print("FORECAST ",JSON.stringify({"k":k,"text":expected,"layers":observed}))

func arrows(k,v,hud):
	var s=g.s
	var w=g.currents
	var c=s.currents
	c.n+=1
	c.after.clear()
	c.after[k]={"load511":1,"strength":1,"won":true,"serial":c.n,"until":s.clock+300.,"pulse":s.clock,"audit":s.clock,"v":v}
	c.book=[{"n":c.n,"k":k,"v":v,"actors":[],"player":false,"text":"受控样本"}]
	var f=c.after[k]
	var site=w.SITES[k][2+v][1]
	var nav=s.navigation
	var point=w.relief.POINT[k]
	hud.probe(g,site)
	check(hud.messages.is_empty(),"no marker before audit")
	w.lab.tick(g)
	check(not f.won and w.relief.active(g,k),"failed actual audit")
	hud.probe(g,site)
	var msg="补救 · "+w.relief.hint(g,k)
	check(hud.messages==[msg] and not "已完成" in msg,"label reflects unsolved side site")
	var correct=hud.center+site.direction_to(point)*97
	check(hud.heads.size()==2 and hud.heads.all(func(at):return at.is_equal_approx(correct)),"arrow aims at valve")
	check(nav==s.navigation,"no pin replacement")
	hud.probe(g,site+Vector2(4.7,0))
	check(hud.messages==[msg],"visible inside area")
	hud.probe(g,site+Vector2(4.9,0))
	check(hud.messages.is_empty() and hud.heads.is_empty(),"out of area")
	f.won=true
	hud.probe(g,site)
	check(hud.messages.is_empty(),"success never invites repair")
	f.won=false
	f.until=s.clock
	hud.probe(g,site)
	check(hud.messages.is_empty(),"no marker after expiry")
	print("ARROW ",JSON.stringify({"k":k,"v":v,"from":str(site),"to":str(point),"text":msg}))

func run():
	g=Expedition.new("user://tips511-"+Crypto.new().generate_random_bytes(6).hex_encode())
	g.s.first={"active":false,"chart":true}
	var hud=Overlay.new()
	hud.setup(self)
	for k in g.currents.TYPES:
		for v in 2: access(k,v)
		forecast(k)
		for v in 2: arrows(k,v,hud)
	transfer()
	hud.free()
	print("SUMMARY ",JSON.stringify({"checks":checks,"failed":failures,"test":"headless draw commands and isolated action fixtures"}))
	quit(int(failures>0))
