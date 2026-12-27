extends RefCounted
# A two-trip job can change freely. Changing a life aim takes new, verified
# experience since the last decision and a second look with further progress.
const R=preload("res://registry.gd")
const DIRECTION={"venture":"venture","lead":"venture","research":"research","mentor":"research","care":"trade","trade":"trade"}
const TITLES={"venture":"探路","trade":"经营","research":"研习","mentor":"授业","lead":"领队","care":"救助"}
const SPAN=120.0

# Values are monotonic. Read receipts, not phrases, offer counters or goods in
# transit. A discovery counts once even if a local phenomenon returns.
static func evidence(g,id):
	var s=g.s
	var f=s.folk[id]
	var scores=s.annals.people[id].scores
	var finds=0
	for n in s.get("wild",{}).get("notes",{}).get(id,{}).values():
		if n==2: finds+=1
	for k in ["dew","echo","wake"]:
		if f.rounds.get("field58_"+k,0)>0: finds+=1
	for site in s.society.life.reports:
		if s.society.life.reports[site]==id: finds+=1
	var ties=0
	for peer in R.OWNERS:
		if peer!=id and g.Social.tie(g,id,peer).get("kept",0)>=2: ties+=1
	return [f.trips,s.society.trips[id],finds,f.study.notes.size()+f.study.skills.size(),
		scores.get("mentor",0),scores.get("care",0),scores.get("lead",0),ties,
		f.rounds.get("setback58",0)+f.mind.failed]

static func valid(d,clock):
	if not d is Dictionary or not d.get("base") is Array or d.base.size()!=9: return false
	for n in d.base:
		if not n is int or n<0: return false
	if not d.get("watch") is String or (d.watch!="" and d.watch not in DIRECTION): return false
	if not d.get("progress") is int or d.progress<0: return false
	if not d.get("at") is float or not is_finite(d.at) or d.at<0 or d.at>clock: return false
	return true

static func progress(now,role):
	match role:
		"lead": return now[6]
		"care": return now[5]
		"mentor": return now[4]
		"research": return now[3]+now[2]
		"trade": return now[1]
	return now[0]+now[2]

static func signal_for(g,id,role,n,b):
	var v=R.VALUES[id]
	var trips=n[0]-b[0]
	var orders=n[1]-b[1]
	var field=n[2]-b[2]
	var skills=n[3]-b[3]
	var teaches=n[4]-b[4]
	var care=n[5]-b[5]
	var joint=n[6]-b[6]
	var ties=n[7]-b[7]
	var losses=n[8]-b[8]
	var why=""
	match role:
		"mentor":
			if teaches>=2 and (skills>0 or field>0 or v.study>=8):
				why="教会同伴%d次，新增术法或笔记%d项"%[teaches,skills]
		"lead":
			if joint>=3 and (ties>0 or field>0) and (v.explore>=6 or ties>=2):
				why="与同伴共同履约%d次，新增深交%d人"%[joint,ties]
		"care":
			if care>=3 and (ties>0 or field>0 or v.care>=8 and joint>=3):
				why="参与互助%d次，与同伴共同履约%d次"%[care,joint]
		"research":
			if skills>=2 and (field>0 or teaches>0 or v.study>=8):
				why="新增术法或笔记%d项，实地查明%d处"%[skills,field]
		"trade":
			if orders>=4 and (ties>=2 or (v.trade>=6 and ties>0)):
				why="交付%d单，与%d名新伙伴各履约至少两次"%[orders,ties]
		"venture":
			if trips>=3 and (field>=2 or (v.explore>=7 and field>0)):
				why="查明%d处线索，完成%d次行程"%[field,trips]
	# A run of setbacks may also prompt a switch, but only to something the
	# traveller has actually managed. A failure alone never grants a skill.
	var earned=progress(n,role)-progress(b,role)
	if why=="" and losses>=4 and earned>=3 and (ties>0 or field>0 or skills>0):
		why="行程遇阻%d次，另在%s方面取得%d项进展"%[losses,TITLES[role],earned]
	return why

static func consider(g,id,role,source):
	var s=g.s
	var p=s.annals.people[id]
	var a=s.society.life.people[id]
	var now=evidence(g,id)
	if not a.has("resolve"):
		# Existing saves retain their old decision. Only subsequent experiences
		# can prompt a change, never a backlog of old receipts on first boot.
		a.resolve={"base":now if p.epoch>0 or s.clock>=240 else [0,0,0,1,0,0,0,0,0],"watch":"","at":0.0,"progress":0}
	var d=a.resolve
	if role==p.role:
		d.watch=""
		return ""
	var why=signal_for(g,id,role,now,d.base)
	if why=="":
		d.watch=""
		return ""
	var amount=progress(now,role)
	if d.watch!=role:
		d.watch=role
		d.progress=amount
		d.at=s.clock
	if s.clock-p.last<360: return ""
	# A cloud choice can act on an established pattern immediately. A local
	# suggestion must survive another review, with new independent progress.
	if source!="云端" and (s.clock-d.at<SPAN or amount<=d.progress): return ""
	d.base=now
	d.watch=""
	return "自上次定向后，"+why

static func opportunity(g,id):
	var a=g.s.society.life.people[id]
	var d=a.get("resolve",{})
	if not d or not d.watch or g.s.clock-d.at<SPAN: return false
	var now=evidence(g,id)
	return progress(now,d.watch)>d.progress and signal_for(g,id,d.watch,now,d.base)!=""

static func pending(g,id):
	var a=g.s.society.life.people[id]
	var d=a.get("resolve",{})
	if not d or not d.watch: return ""
	return TITLES[d.watch]+" · "+signal_for(g,id,d.watch,evidence(g,id),d.base)
