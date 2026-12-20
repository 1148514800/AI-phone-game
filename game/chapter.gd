extends RefCounted

const Valley=preload("res://valley.gd")
const UI=preload("res://chapter_ui.gd")
const POS=Valley.POINTS
const NAMES={"":"尚未调水","flow":"紧急放流","keep":"保种限流","split":"修复分流"}
const BRIAR=Vector2(19,20)
const ROOT_RADIUS=1.95
const HOLD=2.6
var work=-1.0
var rolling=false

func setup(g):
	var s=g.s
	s.merge({"garden":{}})
	s.garden.merge({"mode":"","lost":false,"charted":false,"clamp":false,"mended":false,
		"seal":false,"route":"","relic":false,"seed":"","switches":0})
	if g.by_id("briar")==null:
		var boss=g.make_enemy("briar",BRIAR,true,128,true)
		boss.root_cd=1.0
		boss.root_warn=0.0
		boss.patch=BRIAR
		s.monsters.append(boss)
	for m in s.monsters: g.combat.boss.prepare(m)

func tick(g,dt):
	var s=g.s
	if work>=0: _work(g,dt)
	if s.garden.seed!="" or s.garden.relic: _stride(g)
	if s.p.pos.y<33: _briar(g,g.by_id("briar"),dt)

func patches(m):
	if m.get("flank",false):
		var side=m.get("root_axis",Vector2.RIGHT)*3.6
		return [m.patch,m.patch-side,m.patch+side]
	return [m.patch]

# A delayed, fixed ground telegraph can be escaped or disrupted by freezing
# the caster. Both the cast and the impact point survive saving mid-fight.
func _briar(g,m,dt):
	if m==null or m.hp<=0: return
	if m.frozen>0 or m.get("roar",0)>0 or not g.near(m.home,11) or g.s.p.hp<=0:
		m.root_warn=0.0
		m.root_cd=1.0
		return
	if m.root_warn>0:
		m.root_warn-=dt
		if m.root_warn>0: return
		g.sound.emit("ice")
		var hit=false
		for v in patches(m):
			g.combat._effect(g.s,"shatter",v,0.45)
			for a in g.combat.boss.targets(g):
				if v.distance_to(a.pos)<=ROOT_RADIUS and g.clear(v,a.pos):
					var prev=a.hp
					g.harm(a,17)
					if a.hp<prev: hit=true
		m.root_cd=3.0
		if not hit:
			g.combat.boss.expose(g,m,g.combat.boss.COUNTER)
			m.cd=maxf(g.combat.boss.COUNTER,m.cd)
	elif m.get("echo",0)<=0 and m.warn<=0:
		m.root_cd-=dt
		if m.root_cd<=0:
			var a=g.combat.boss.pick(g,m)
			if not g.clear(m.pos,a.pos): return
			g.combat.boss.lock_target(g,m,a)
			m.patch=a.pos
			m.flank=g.combat.boss.furious(m)
			m.root_axis=m.pos.direction_to(m.patch).orthogonal()
			if m.root_axis.is_zero_approx(): m.root_axis=Vector2.RIGHT
			m.root_warn=g.combat.boss.ROOT
			g.sound.emit("alert")

# Two rewards, one familiar gesture. No extra combat button.
func _stride(g):
	var s=g.s
	var loc=s.p.pos
	if s.roll>0 and s.garden.relic:
		for i in range(s.shots.size()-1,-1,-1):
			var shot=s.shots[i]
			if loc.distance_to(shot.pos)<=1.8 and g.clear(loc,shot.pos):
				g.combat._effect(s,"block",shot.pos,0.25)
				s.shots.remove_at(i)
	if rolling and s.roll<=0 and s.garden.seed!="" and s.p.hp>0 and s.dodge>0:
		var hit=false
		for m in s.monsters:
			if m.hp<=0 or m.pos.distance_to(loc)>2.8 or not g.clear(loc,m.pos): continue
			if s.garden.seed=="full" and m.wet>0 and m.guard<=0:
				m.wet=0.0
				m.frozen=1.3
				m.guard=4.3
				m.warn=0.0
				m.rush=0.0
			else: m.wet=maxf(m.wet,5.0)
			hit=true
		if hit:
			g.fx.append([loc,0.45,"ice" if s.garden.seed=="full" else "water",loc])
			g.sound.emit("water")
	rolling=s.roll>0

func _work(g,dt):
	var s=g.s
	if not can_use(g,"garden_nut") or not s.garden.clamp or s.garden.seal or s.p.walk or s.p.hurt>0:
		work=-1.0
		g.notice.emit("松开了阀座，夹具仍在，靠近后可重试","")
		return
	s.p.cast=0.12
	var support=g.together(3)
	if s.market.team!="":
		var mate=g.guild.actor(s,s.market.team)
		support=mate.hp>0 and g.in_reach(mate.pos,3)
	work+=dt*(1.75 if support else 1.0)
	if work<HOLD: return
	work=-1.0
	var before=s.duplicate(true)
	s.garden.seal=true
	s.garden.route="repair"
	s.plan+=1
	g.commit(before,"garden_nut","漏水已止 · 回东边主闸接通分流",g.together(3))

func target(g):
	var s=g.s
	var c=s.garden
	if not s.sample or (s.paid and s.upgrade=="" and g.at_desk()): return null
	if c.route=="seed" and not c.lost:
		return ["去苗圃取霜花",POS.garden_bed[0]]
	if c.route=="repair":
		if not c.clamp and not c.mended:
			return ["西工坊取夹具",POS.garden_shop[0]]
		if not c.seal:
			return ["固定漏水阀座",POS.garden_nut[0]]
		return ["回主闸接通分流",POS.garden_gate[0]]
	if not s.paid and s.p.pos.y>35: return null
	if c.mode=="": return ["主闸决定水量",POS.garden_gate[0]]
	if not c.charted: return ["去屋顶读刻图",POS.garden_roof[0]]
	return null

func can_use(g,key):
	return key in POS and key.begins_with("garden_") and g.s.p.hp>0 and g.in_reach(POS[key][0],2.4)

func interact(g,key):
	if not can_use(g,key): return
	g.panel.emit(key)

func ready(c):
	return c.mended or (c.seal and c.clamp)

func _water(g,mode):
	var s=g.s
	var c=s.garden
	if not can_use(g,"garden_gate") or not s.sample or not mode in ["flow","keep","split"]: return false
	if c.mode==mode or (mode=="split" and not ready(c)): return false
	var prev=s.duplicate(true)
	if mode=="split":
		c.mended=true
		c.clamp=false
	if mode=="flow": c.lost=true
	c.route=""
	c.switches+=1
	c.mode=mode
	s.plan+=1
	g.guild.water(g,mode)
	var msg=NAMES[mode]+" · "+("部分回水" if mode=="keep" else "山泉恢复")
	if c.lost: msg+="，花床枯萎"
	if not g.commit(prev,"garden_water%d"%c.switches,msg,g.together()): return false
	# An irreversible change is checkpointed twice, like the frost handoff.
	g.save()
	return true

func _craft(g):
	var s=g.s
	if not can_use(g,"garden_shop") or s.garden.relic or g.by_id("briar").hp>0: return false
	var prev=s.duplicate(true)
	s.garden.relic=true
	s.garden.clamp=true
	if s.sample: s.garden.route="repair"
	return g.commit(prev,"garden_shop","制成维修夹具 · 装备铜镜，闪避可扫除飞刺",g.together())

func _grow(g):
	var s=g.s
	var c=s.garden
	if not can_use(g,"garden_bed") or c.lost or c.seed=="full": return false
	var full=c.mode!=""
	if not full and c.seed!="": return false
	var prev=s.duplicate(true)
	c.seed="full" if full else "cut"
	if c.route=="seed": c.route=""
	var msg="整株采样 · 踏雪能冻结湿润的敌人" if full else "留下一株霜花 · 踏雪能湿润附近敌人"
	return g.commit(prev,"garden_bed" if full else "garden_cut",msg,g.together())

func _read(g):
	var s=g.s
	if not can_use(g,"garden_roof") or s.garden.charted or s.garden.mode=="": return false
	var prev=s.duplicate(true)
	s.garden.charted=true
	s.rank+=1
	return g.commit(prev,"garden_roof","盛夏的雪园 · 读出通往山外的古道",g.together())

# Only an explicit confirmation changes the water mode. Rebuild choices
# from live facts and recheck proximity before performing a transaction.
func action(app,id):
	var g=app.g
	var c=g.s.garden
	var page=app.page
	if not page.begins_with("garden_"): return
	if not copy(g,page)[2].any(func(a): return a[1]==id): return
	var ok=false
	match id:
		"garden_confirm":
			ok=_water(g,page.trim_prefix("garden_"))
			if ok: return app.show_page("garden_after")
		"garden_track","garden_seek":
			if not can_use(g,"garden_gate"): return
			var prev=g.s.duplicate(true)
			c.route="repair" if id=="garden_track" else "seed"
			ok=g.commit(prev,"","已标注沿途方向")
		"garden_craft": ok=_craft(g)
		"garden_collect": ok=_grow(g)
		"garden_read":
			if _read(g): return app.show_page("garden_roof")
		"garden_depart":
			if can_use(g,"garden_roof") and c.charted:
				if app.get("ai")!=null: app.ai.invalidate()
				app.show_page("")
				g.retreat(false)
			return
		"garden_fix":
			if not can_use(g,"garden_nut") or not c.clamp or c.seal: return
			work=0.0
			g.notice.emit("守住阀座，等待金条充满","click")
			ok=true
		_: return app.show_page(id)
	if ok: app.show_page("")

func copy(g,id):
	return UI.copy(g,id)

func paint(land):
	UI.paint(land)

func rations(g):
	return {"":3,"flow":5,"keep":4,"split":5}[g.s.garden.mode]

func summary(g):
	var c=g.s.garden
	if c.mode=="": return "已取到霜晶。去水尺西边的主闸决定山泉去向。"
	return NAMES[c.mode]+"   ·   "+("部分回水" if c.mode=="keep" else "山泉恢复")+"，"+("花床已枯萎" if c.lost else "种园得以保存")
