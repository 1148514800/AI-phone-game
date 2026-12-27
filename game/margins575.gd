extends RefCounted
# A second reading ties a finished trail to an existing, reachable manuscript.
# Only the joint reader (or player) is persisted, never a second copy of a log.
const BOOK={"rill":"frost","chime":"reed","foam":"spark"}
const TITLE={"rill":"凝露","chime":"听风","foam":"避雷潮"}
const WHY={"rill":"鱼鳃上的冰纹，和霜简缺掉的那一角刚好相合。","chime":"空钟只有半段曲谱，竹简边缘刻着后半段。","foam":"灯芯吸水后显出雷纹，和回声雷谱互为镜像。"}
const EFFECT={"rill":"汽爆收集一份水，能再次引水结冰","chime":"风刃截住飞刺，立刻可再闪避","foam":"连雷击中湿敌，消去它周围的飞刺"}

static func valid(s):
	if not s.study.has("margins"): return true
	var rows=s.study.margins
	if not rows is Dictionary or rows.size()>3: return false
	for k in rows:
		if not k is String or not rows[k] is String or k not in BOOK or BOOK[k] not in s.study.reads: return false
		if rows[k]!="player" and not s.folk.has(rows[k]): return false
		var wild=s.get("wild",{})
		if not wild is Dictionary or not wild.get("trails") is Dictionary: return false
		var t=wild.trails.get(k)
		if not t is Dictionary or t.get("step")!=5: return false
	return true

static func active(s,k):
	return s.wild.worn==k and s.study.get("margins",{}).has(k)

static func open_book(s,site):
	var k=s.wild.worn
	return k!="" and BOOK.get(k)==site and not active(s,k) and s.wild.trails[k].step==5

static func trails(g,content):
	var s=g.s
	var k=s.wild.worn
	if k=="" or g.wild.offer: return content
	if active(s,k):
		content[1][0]=TITLE[k]+" · "+EFFECT[k]
	else:
		content[1][0]="余篇 · "+g.wild.GIFT[k]+"与"+g.study.SITES[BOOK[k]][1]+"有相同纹路"
		content[2].insert(content[2].size()-1,["追查"+TITLE[k],"margin_map"])
	return content

static func partner(g):
	var id=g.wild.peer(g)
	if id=="" or g.council.blocked(g,id): return ""
	var a=g.guild.actor(g.s,id)
	var at=g.study.SITES[BOOK[g.s.wild.worn]][0]
	if a.hp<=0 or not g.clear(a.pos,at) or a.pos.distance_to(at)>4: return ""
	if g.s.folk[id].trust.get("player",0)<0 or g.s.folk[id].lost: return ""
	return id

static func copy(g):
	var k=g.s.wild.worn
	var id=partner(g)
	var lines=[WHY[k],"佩戴"+g.wild.GIFT[k]+"时生效 · "+EFFECT[k]]
	var actions=[["独自补全","margin_alone"]]
	if id!="":
		lines.append("一起研读，同行者也能记下术理。每份残卷只能补全一次。")
		actions.append(["和"+g.guild.tag(id)+"同读","margin_pair_"+id,1])
	else: lines.append("可以独自解开，也可以等信得过的伙伴靠近。")
	actions.append(["稍后再来","close"])
	return ["余篇   /   "+TITLE[k],lines,actions]

static func action(app,id):
	var g=app.g
	var s=g.s
	var k=s.wild.worn
	if not open_book(s,BOOK.get(k,"")): return true
	var site=BOOK[k]
	var at=g.study.SITES[site][0]
	if id=="margin_map":
		if app.page!="trails56": return true
		g.study.mark(g,site)
		g.save_next=true
		app.show_page("")
		return true
	if app.page!="rune_"+site or site not in s.study.reads or s.p.hp<=0 or not g.in_reach(at,2.4): return true
	if g.enemy(s.p.pos,6)!=null:
		app.toast("先避开附近的敌人。","")
		return true
	var who="player"
	if id!="margin_alone":
		who=partner(g)
		if who=="" or id!="margin_pair_"+who: return true
	var before=s.duplicate(true)
	if not s.study.has("margins"): s.study.margins={}
	s.study.margins[k]=who
	if s.study.pin==site:
		s.study.pin=""
		if s.navigation=="study": s.navigation="auto"
	var text="补全"+g.study.SITES[site][1]+"的「"+TITLE[k]+"」"
	if who!="player":
		g.study.study_hint(g,who,g.study.SITES[site][2])
		g.guild.remember(g,who,"field56","与旅人"+text,"player",1)
		g.Social.credit(g,who,"research")
		s.folk[who].agenda+=1
		text="与"+g.guild.tag(who)+text
	g.record("margin_"+k,text,who=="xia",at)
	if not g.save():
		g.s=before
		g.guild.refresh(g)
		app.toast("未能保存，残卷还在原处。","")
		return true
	app.show_page("")
	g.combat._effect(s,{"rill":"snow","chime":"gust","foam":"shell"}[k],at,.62)
	app.toast(TITLE[k]+" · "+EFFECT[k],"success")
	return true
