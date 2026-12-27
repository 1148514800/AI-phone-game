extends RefCounted
const RESULT={"open":"商议中","pledged":"已约定","kept":"已兑现","broken":"已撤约","expired":"已过期","failed":"未达成","resolved":"已记下","refused":"未谈拢"}
var cursor=0
var offset=0
var bound=0

func ordered(g):
	var pages=g.s.annals.pages.duplicate()
	var important=pages.filter(func(t):return t.kind in ["转折","遗迹","勘灯","同行"] or t.state=="broken" or "player" in t.ids or t.kind=="求援" and t.state in ["open","pledged"])
	return important+pages.filter(func(t):return t not in important)

func action(app,id):
	var g=app.g
	var pages=ordered(g)
	var op=id.trim_prefix("story_")
	offset=offset+4 if op=="more" else 0
	match op:
		"open": cursor=0
		"older": cursor=mini(cursor+1,pages.size()-1)
		"newer": cursor=maxi(cursor-1,0)
		"more": pass
		"aid":
			cursor=-1
			for t in pages:
				if t.kind=="求援" and t.state=="pledged" and t.ids[0]==g.s.market.track:
					cursor=pages.find(t)
					break
				if t.kind=="求援" and t.state in ["open","pledged"] and cursor<0: cursor=pages.find(t)
		"give","accept","withdraw","decline":
			if app.page!="story55" or not g.Social.respond(g,bound,op):
				app.toast("先确认距离、干粮和对方的近况","")
				return true
			app.show_page("")
			app.toast({"give":"已当面交付一份干粮","accept":"向路标出发，靠近后在见闻里交粮","decline":"婉拒了求助","withdraw":"撤回了送粮承诺"}[op],"click")
			return true
		_: return true
	app.show_page("story55")
	return true

func copy(g):
	var pages=ordered(g)
	if not pages:
		return ["人间见闻",["驿站的信差还在路上。","伙伴们谈妥的约定、途中求助和归来后的分账都会记在这里。"],[["回公会","guild"]]]
	cursor=clampi(cursor,0,pages.size()-1)
	var t=pages[cursor]
	bound=t.id
	var who=t.ids[0]
	var opts=[]
	var lines=[]
	var rows=[]
	for e in t.events:
		var text="%02d:%02d  "%[e.at/60,e.at%60]+e.text
		while text.length()>32:
			rows.append(text.left(32))
			text="    "+text.substr(32)
		rows.append(text)
	if t.has("prior"): rows.append("前次往来 #%d · "%t.prior.seq+t.prior.text.left(22))
	if offset>=rows.size(): offset=0
	lines.append_array(rows.slice(offset,offset+4))
	if offset+4<rows.size(): opts.append(["下段","story_more",1])
	if t.kind=="求援" and t.state in ["open","pledged"]:
		lines.append("还剩 %d 秒 · 相距 %d 步 · 你有 %d 份干粮"%[maxi(0,t.until-g.s.clock),g.guild.actor(g.s,who).pos.distance_to(g.s.p.pos),g.s.food])
		if g.s.folk[who].trust.get("player",0)<-1: lines.append("对方不愿托付，暂时不接受你的援助。")
		elif g.s.food>0 and g.in_reach(g.guild.actor(g.s,who).pos,3.2): opts.append(["送一份干粮","story_give",1])
		if t.state=="pledged": opts.append(["撤回承诺","story_withdraw"])
		elif "player" not in t.ids and g.s.folk[who].trust.get("player",0)>=-1: opts.append_array([["答应并追踪","story_accept",1],["婉拒","story_decline"]])
	elif pages.any(func(r):return r.kind=="求援" and r.state in ["open","pledged"]):
		opts.append(["有人求助","story_aid",1])
	if who in g.s.folk:
		var p=g.s.annals.people[who]
		lines.append(g.guild.tag(who)+"的长期志向 · "+p.purpose.left(23))
		if t.ids.size()>1:
			var link=g.Social.tie(g,who,t.ids[1])
			if link and lines.size()<6: lines.append("与"+g.guild.tag(t.ids[1])+(" · 长期搭档" if link.partners else " · 往来")+"　守约%d次　撤约%d次"%[link.kept,link.broken])
		opts.append(["找"+g.guild.tag(who),"folk_"+who])
	if cursor>0: opts.append(["更近","story_newer"])
	if cursor+1<pages.size(): opts.append(["更早","story_older"])
	if opts.size()<6: opts.append(["回公会","guild"])
	return ["人间见闻   /   %s · %s    %d/%d"%[t.kind,RESULT[t.state],cursor+1,pages.size()],lines,opts.slice(0,6)]
