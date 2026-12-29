extends RefCounted
# Survey pressure is shared by the forecast, the field team and the audit.
# Preserve the opening conditions even when stocks, weather or freight change.
const KEYS=["dew","echo","wake"]
const SCAR={"dew":["","水渠吃紧","药畦缺水"],"echo":["","重车压道","连车过林"],"wake":["","灯船受阻","雾里缺盐"]}
const SIDE={"dew":"分水暗槽","echo":"回音木舌","wake":"引潮灯盘"}
const POINT={"dew":Vector2(50,91),"echo":Vector2(97,92),"wake":Vector2(163,115)}
const WAY={"dew":"鱼骨刻痕西边","echo":"铃林营火西南两步","wake":"蓝沙脚印东边"}
const PERK={"dew":"暗槽可补水","echo":"木舌能挡飞刺","wake":"灯盘能护身"}

static func valid(c):
	if c.open.has("load511") and (not c.open.get("k") in KEYS or not c.open.load511 is int or c.open.load511 not in [0,1,2]): return false
	for k in c.after:
		var f=c.after[k]
		if f.has("load511"):
			if not f.load511 is int or f.load511 not in [0,1,2] or not f.get("serial") is int: return false
			var i=c.book.find_custom(func(row):return row.n==f.serial and row.k==k and row.get("v",0)==f.v)
			if i<0 or not c.book[i].has("follow") or not c.has("lab"): return false
			if f.has("side511")!=("｜旅人另行" in c.book[i].follow): return false
			if f.has("audit")==f.has("need511"): return false
			if f.has("audit") and not f.won: return false
			if c.book[i].get("method")=="lost":
				if f.has("audit") or f.won!=f.has("side511"): return false
			elif not f.get("strength") is int or f.strength not in [1,2,3,4]: return false
			elif f.has("need511") and not f.has("side511") and f.need511 is int and f.won!=(f.strength>=f.need511): return false
		if f.has("need511"):
			if not f.has("load511") or not f.need511 is int or f.need511 not in [1,2,3,4]: return false
		if f.has("side511") and (not f.has("need511") or not f.won or not f.side511 is bool or not f.side511): return false
	return true

static func opening(s,k,ore_delta,weather):
	match k:
		"dew":
			var dry=s.market.herbs==0 or s.camp_stock<2
			return int(dry)+int(dry and s.market.patch<3)
		"echo": return int(ore_delta>=10)+int(ore_delta>=16 and s.reach.flow=="")
		_: return int(weather==2)+int(s.sea.stock<6)

# For old saves in the middle of an expedition retain the original contract.
static func assessment(g,k,field):
	var s=g.s
	var c=s.currents
	var load_at_start=field.get("load511",0)
	var causes=[]
	if load_at_start: causes.append(SCAR[k][load_at_start])
	if c.strain[k]: causes.append("余患%d"%c.strain[k])
	var need=1+c.strain[k]+load_at_start
	var live=""
	match k:
		"dew":
			if s.market.patch<2: live="药苗稀少"
			elif field.has("load511") and s.market.herbs==0: live="药柜空缺"
		"echo":
			if s.econ.sent.ore>c.seen.echo: live="矿车又至"
		"wake":
			var weather=g.sea.Folk.weather(s)
			if weather: live=g.sea.Folk.WEATHER[weather]
	if live!="":
		need+=1
		causes.append(live)
	return {"need":mini(4,need),"cause":"、".join(causes) if causes else "暂稳"}

static func explored(g,id,k):
	var relic=g.currents.lab.LORE[k]
	return g.s.wild.trails[relic].step==5 if id=="player" else g.s.wild.notes.get(id,{}).get(relic,0)==2

# A hand on the valve and a second bearing, not two copies of one skill.
static func complements(g,k,a,b):
	var w=g.currents
	for who in [a,b]:
		var other=b if who==a else a
		if w.spell(g,who,k)=="": continue
		if explored(g,other,k) or g.study.equipped(g,other,w.EQUIP[k]): return true
		if w.SPELL[k] in g.study.skills(g,who) and w.ALT[k] in g.study.skills(g,other): return true
	return false

# Only an actual previous visit to the *other* station leaves a reading.
# A missed trip has no measurement, even when the archive says it moved.
static func prior_station(g,k,v):
	var c=g.s.currents
	if not c.strain[k]: return ""
	for i in range(c.book.size()-1,-1,-1):
		var row=c.book[i]
		if row.k!=k or row.n==c.n: continue
		if row.get("v",0)==v or row.get("method","lost")=="lost": return ""
		return g.currents.SITES[k][2+row.get("v",0)][0]
	return ""

static func brief(g,id,k="",recent=true):
	var s=g.s
	var c=s.currents
	var e=c.open
	var out={}
	if id not in s.folk: return out
	if k=="": k=e.get("k","")
	if recent:
		for i in range(c.book.size()-1,-1,-1):
			var r=c.book[i]
			if (k!="" and r.k!=k) or id not in r.get("actors",[]): continue
			out["上次亲历"]=r.text+" · "+r.get("follow","未复查").get_slice("｜",0)
			break
	if not e or k!=e.k: return out
	var w=g.currents
	var risk=assessment(g,k,e)
	out["复查"]=w.TITLE[k]+" · "+risk.cause+"，预计需%d层，收尾后64秒看实况。"%risk.need
	var site=prior_station(g,k,e.v)
	if site!="": out["驿报"]="另一处"+site+"留有读数。改用两术实测可交叉校验，加一层。"
	var tools=[]
	if explored(g,id,k): tools.append("知旧迹，辨纹更稳")
	if w.road.deployed(s,id,"scout"): tools.append("循迹能预防复查时新增的压力")
	if w.lab.solo_bonus(g,id,k,"spell"): tools.append("单术能借用已验证的共鸣")
	if g.study.equipped(g,id,w.EQUIP[k]): tools.append("有对应装备")
	if "tide" in s.folk[id].bag: tools.append("有夜潮矿可消耗")
	if s.folk[id].rations==0: tools.append("先备粮或受赠")
	var state=w.lab.level(c.lab[id][k]) if c.lab.get(id,{}).has(k) else 0
	if state: tools.append("已掌握"+w.lab.NAME[k])
	out["我的应对"]="、".join(tools)+"。" if tools else ""
	out["我的应对"]+="单术或合勘起步两层，辨纹一层；两人术式互补或一人懂旧迹、一人知术可加强。"
	return out

# After a case closes the first relic clue sprouts a short, unpinned spur.
# The side valve never pays the survey reward or alters the original relic.
static func active(g,k):
	var f=g.s.currents.after.get(k,{})
	return f.has("need511") and not f.has("side511") and f.until>g.s.clock and g.s.currents.open.get("k")!=k

static func hint(g,k):
	if not active(g,k): return ""
	var f=g.s.currents.after[k]
	return WAY[k]+("有微光" if f.won else "可补救")+" · %d秒"%ceili(f.until-g.s.clock)

static func nearby(g,list):
	if g.s.p.hp<=0: return
	for k in g.s.currents.after:
		if active(g,k) and g.in_reach(POINT[k],2.25):
			list.append(["post_trail_"+k,SIDE[k],POINT[k]])

static func puzzle(k,f):
	# The load measured at the audit sets the water level or the echo length.
	var x=f.need511-1
	if k=="dew":
		var bowls=[1+x,4-x,2]
		if f.v: bowls.reverse()
		var least=bowls.min()
		var target=bowls.rfind(least) if f.v else bowls.find(least)
		return ["三畦水位从西往东　%d　%d　%d"%bowls,"先灌水位最低的一畦。同低先灌"+("东边。" if f.v else "西边。"),["西畦","中畦","东畦"],target]
	if k=="echo":
		var beats=1+mini(2,x)
		var total=5 if f.v else 4
		var start=1 if f.v else 0
		return ["矿车过去，空谷又响%d拍。"%beats,"木舌和回声合为%d拍，方能止颤。"%total,["补%d拍"%(start+1),"补%d拍"%(start+2),"补%d拍"%(start+3)],total-beats-start-1]
	var stride=1 if f.v else -1
	var lamp=mini(x,2)
	return ["三盏灯围成一圈。亮的是"+["舟","贝","月"][lamp]+"。","顺时针依次是舟、贝、月。转"+("顺" if f.v else "逆")+"时针一格接光。",["舟灯","贝灯","月灯"],posmod(lamp+stride,3)]

static func page(g,k):
	if not active(g,k) or not g.in_reach(POINT[k],2.25): return ["旧迹余光",["光已经散了。"],[["离开","close"]]]
	var f=g.s.currents.after[k]
	var p=puzzle(k,f)
	var opts=[]
	for i in 3: opts.append([p[2][i],"trail511_%d_%d"%[f.serial,i]])
	opts.append(["离开","close"])
	return [SIDE[k]+"  /  %d秒"%ceili(f.until-g.s.clock),[("引出支路" if f.won else "补救余患")+" · "+PERK[k],p[0],p[1]],opts]

static func action(app,id):
	if not id.begins_with("trail511_"): return false
	var g=app.g
	var s=g.s
	var c=s.currents
	var k=app.page.trim_prefix("post_trail_")
	if not app.page.begins_with("post_trail_") or k not in KEYS or not active(g,k): return true
	if s.p.hp<=0 or not g.in_reach(POINT[k],2.25) or preload("res://first_path.gd").focus(g): return true
	if g.enemy(s.p.pos,4)!=null:
		app.toast("先引开近处的魔物","")
		return true
	var f=c.after[k]
	var p=puzzle(k,f)
	if id!="trail511_%d_%d"%[f.serial,p[3]]:
		app.toast(p[1],"")
		return true
	var i=c.book.find_custom(func(r):return r.n==f.serial and r.k==k and r.get("v",0)==f.v)
	if i<0: return true
	var before=s.duplicate(true)
	var repaired=not f.won
	if repaired:
		c.strain[k]=maxi(0,c.strain[k]-1)
		if not c.strain[k]: c.missed.erase(k)
		f.won=true
	f.side511=true
	f.until=maxf(f.until,s.clock+180)
	var result=("补救" if repaired else "接通")+SIDE[k]
	if c.strain[k]: result+="，余患%d"%c.strain[k]
	var row=c.book[i]
	row.follow=(row.follow+"｜旅人另行"+result).left(100)
	g.currents.lab.observe(g,"player",k,result)
	g.currents.road.record(g,"player","scout","repair_"+k)
	g.combat._effect(s,g.currents.lab.FX[k],POINT[k],.75)
	if not g.save():
		g.s=before
		g.guild.refresh(g)
		return true
	app.show_page("")
	app.toast(result+" · "+PERK[k],"success")
	return true
