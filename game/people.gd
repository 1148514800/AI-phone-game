extends RefCounted
const R=preload("res://registry.gd")
# Sea contains ordered IDs only. Migration consumes legacy crew records once.
static func setup(g):
	var s=g.s
	var c=s.sea
	for i in R.ISLAND.size():
		var id=R.ISLAND[i]
		var a=c.crew[i]
		var f=s.folk[id]
		if a is String: continue
		if not a.has("identity"):
			f.actor.pos=a.pos
			f.xp+=a.wins
			f.trust.player=clampi(a.bond,0,9)
			for j in R.ISLAND.size():
				if j!=i: f.trust[R.ISLAND[j]]=clampi(a.trust[j],-9,9)
		for j in range(a.memory.size()-1,-1,-1):
			var word=a.memory[j]
			if not f.mem.any(func(e):return e.result==word): g.guild.remember(g,id,"tide",word)
		if a.skill: g.study.learn(g,id,"tide")
		f.shells=a.coin
		f.shore={"job":a.job,"dest":a.dest,"clues":a.clues,"visits":a.visits,"salt":a.salt,"effort":a.effort,
			"wait":a.wait,"shared":a.bond,"steps":[],"aim":"","why":"","past":[],"fails":0,"plans":0,
			"partner":"","until":0.0,"review":s.clock+15+i*3.0,"offer":"","offers":0,"uses":0,"ready":0.0}
		c.crew[i]=id
	if not c.has("shell_bank"):
		c.shell_bank=2400
		c.shell_total=shell_total(s)
	for i in s.sea.homes.size():
		var h=s.sea.homes[i]
		h.merge({"identity":"home%02d"%i,"memory":[],"relations":{}})

static func snapshot(g,id):
	if id in R.IDS:
		var f=g.s.folk[id]
		var i=R.ISLAND.find(id)
		var a=g.guild.actor(g.s,id)
		return {"id":id,"name":R.CAST[id],"role":f.shore.job if i>=0 else R.PEOPLE[id][1],"wealth":{"credit":f.study.credit,"shells":f.get("shells",0),"coin":f.coin},"current":g.guild.state(g,id),"pos":a.pos,"hp":a.hp,
			"memory":f.mem.map(func(m):return m.result),"relations":f.trust.duplicate(),
			"skills":f.study.skills.duplicate(),
			"gear":f.study.slots.duplicate(),"actions":["plan","chat","field","party","trade","study"],
			"tier":"island" if i>=0 else "core","xp":f.xp}
	for i in g.s.sea.homes.size():
		var h=g.s.sea.homes[i]
		if id==h.identity:
			return {"id":id,"name":"渡口第%d户"%(i+1),"tier":"resident","role":["晒盐","织帆","摆渡"][h.craft],
				"pos":g.sea.folk.resident_pos(h,i),"actions":["work"],"skills":["织潮"] if h.trained else [],
				"gear":{},"memory":h.memory.duplicate(),"relations":h.relations.duplicate(),"xp":h.work}
	return {}

static func act(g,id,kind,choice="",line="",source="本地"):
	if id in R.IDS and kind in ["plan","chat","field"]:
		return g.accept_plan(id,choice,line,source,kind)
	if kind=="work":
		for h in g.s.sea.homes:
			if h.identity==id and h.get("last_shift",-1)!=g.s.sea.turns:
				h.last_shift=g.s.sea.turns
				h.memory.push_front(["采盐","织补","摆渡"][h.craft]+" · 余货 "+str(h.store))
				h.memory.resize(mini(h.memory.size(),3))
				if h.trained: h.relations.yan=1
				return true
	return false

static func on_duty(g,id,include_pending=false):
	var f=g.s.folk[id]
	return not f.jobs and not f.lost and f.actor.hp>0 and not g.tales.held(g,id) and not g.society.busy(g,id) and g.party.id(g)!=id and (include_pending or id not in g.guild.pending) and f.actor.pos.x>=122 and f.actor.hurt<=0 and f.mate=="" and f.refuse<=g.s.clock

static func shell_total(s):
	var n=s.sea.shell_bank+s.sea.fund
	for id in R.ISLAND: n+=s.folk[id].shells
	return n

static func island(s,i):
	var id=s.sea.crew[i]
	var f=s.folk[id]
	var row=f.shore.duplicate(true)
	row.merge({"identity":id,"pos":f.actor.pos,"bond":row.shared,"coin":f.shells,"skill":"tide" in f.study.skills,
		"memory":f.mem.slice(-6).map(func(m):return m.result),"trust":R.ISLAND.map(func(k):return f.trust.get(k,0))})
	row.memory.reverse()
	return row
