extends RefCounted
const R=preload("res://registry.gd")
# The old crew array retains sea occupations and salt balances. Guild bodies
# own movement during combat, contracts, expeditions and follow orders.
static func setup(g):
	var s=g.s
	for i in R.ISLAND.size():
		var id=R.ISLAND[i]
		var a=s.sea.crew[i]
		var f=s.folk[id]
		if not a.has("identity"):
			a.identity=id
			f.actor.pos=a.pos
			f.xp+=a.wins
			f.trust.player=clampi(a.bond,0,9)
			for j in R.ISLAND.size():
				if j!=i: f.trust[R.ISLAND[j]]=clampi(a.trust[j],-9,9)
			for j in range(a.memory.size()-1,-1,-1):
				g.guild.remember(g,id,"tide",a.memory[j])
		a.merge({"last_note":a.memory.front() if a.memory else "","previous":a.trust.duplicate()})
	for i in s.sea.homes.size():
		var h=s.sea.homes[i]
		h.merge({"identity":"home%02d"%i,"memory":[],"relations":{}})

static func snapshot(g,id):
	if id in R.IDS:
		var f=g.s.folk[id]
		var i=R.ISLAND.find(id)
		var a=g.guild.actor(g.s,id)
		return {"id":id,"name":R.CAST[id],"role":R.PEOPLE[id][1],"pos":a.pos,"hp":a.hp,
			"memory":f.mem.map(func(m):return m.result),"relations":f.trust.duplicate(),
			"skills":f.study.skills.duplicate()+ (["tide"] if i>=0 and g.s.sea.crew[i].skill else []),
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

static func on_duty(g,id):
	var f=g.s.folk[id]
	return not f.jobs and not f.lost and f.actor.hp>0 and not g.tales.held(g,id) and not g.society.busy(g,id) and g.party.id(g)!=id and id not in g.guild.pending and f.actor.pos.x>=122 and f.actor.hurt<=0

static func relay(g,i):
	var a=g.s.sea.crew[i]
	var id=R.ISLAND[i]
	var f=g.s.folk[id]
	for j in R.ISLAND.size():
		var diff=a.trust[j]-a.previous[j]
		if diff!=0:
			var peer=R.ISLAND[j]
			f.trust[peer]=clampi(f.trust.get(peer,0)+diff,-9,9)
			a.previous[j]=a.trust[j]
	if a.memory and a.last_note!=a.memory.front():
		a.last_note=a.memory.front()
		g.guild.remember(g,id,"tide",a.last_note)
	if a.skill and not "退潮" in f.known:
		f.known.append("退潮")
		g.guild.remember(g,id,"tide","已经能读懂退潮的刻度")

