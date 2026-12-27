extends RefCounted
# A rumour can motivate a journey. Neither the rumour nor the proposal is
# evidence. Only Guild.run_job, after walking and working at the right site,
# may advance these jobs. The player's puzzle / boss / relic stays independent.
const FIRST=preload("res://first_path.gd")
const TRIPS=["seek_rill","seek_chime","seek_foam"]
const VISITS=["trace_rill","trace_chime","trace_foam"]
const AREA={"rill":"溪谷","chime":"鸣铃林","foam":"白帆渡"}
var online=false
var waiting={}

func setup(g):
	for k in g.wild.KEYS:
		g.guild.ROUTES["seek_"+k]="去"+AREA[k]+"调查"+g.wild.SITE[k][0]
		g.guild.LABEL["seek_"+k]=g.wild.SITE[k][0]
		g.guild.ROUTES["trace_"+k]="核实"+g.wild.SITE[k][1]
		g.guild.LABEL["trace_"+k]=g.wild.SITE[k][1]

static func valid(f,w,id):
	var steps=f.jobs.filter(func(job):return job in TRIPS or job in VISITS)
	if not steps: return f.mission not in TRIPS or not "report" in f.jobs
	if f.mission not in TRIPS or f.jobs.count("sleep")!=1 or f.lost: return false
	# Only existing support jobs may interrupt an investigation. In particular
	# never let a damaged queue request a paid contract report for free.
	for job in f.jobs:
		if job not in TRIPS and job not in VISITS and job not in ["sleep","meet","aid","survey","forage","supplies","cook"]: return false
		if f.jobs.count(job)>1: return false
	if "supplies" in f.jobs and f.jobs.find("cook")<f.jobs.find("supplies"): return false
	var k=f.mission.trim_prefix("seek_")
	var level=w.get("notes",{}).get(id,{}).get(k,0)
	if level==2: return false
	return steps==([f.mission,"trace_"+k] if level==0 else ["trace_"+k]) and f.jobs.back()=="sleep"

func rank(g,id,k):
	return g.s.wild.notes.get(id,{}).get(k,0)

func sent(g,id):
	# A query is not an accepted decision. Never spend a ration, move, earn
	# knowledge or mark a refusal for a failed request.
	waiting[id]=g.s.clock+30.0

func can_depart(g,id):
	var s=g.s
	var f=s.folk[id]
	if not s.has("wild") or not s.has("annals"): return false
	if f.jobs or f.mate!="" or f.lost or f.mind.mode!="" or s.clock<f.mind.retry_at: return false
	if g.tales.held(g,id) or g.society.busy(g,id) or g.council.blocked(g,id): return false
	if f.has("shore") and (f.shore.offer!="" or f.shore.partner!="" or f.shore.aim!=""): return false
	var a=g.guild.actor(s,id)
	if a.hp<45 or g.enemy(a.pos,6)!=null: return false
	if g.party.id(g)==id:
		if s.wild.pin!="" or g.wild.offer or f.trust.get("player",0)<0: return false
		return s.p.hp>=35 and g.wild.peer(g)==id and g.enemy(s.p.pos,8)==null
	if f.has("shore"): return f.at<=s.clock
	if id=="tao" and (f.rations<4 or s.market.herbs>=2 and s.market.medicine<1): return false
	return f.at<=s.clock+18.0

func choices(g,id):
	var s=g.s
	var f=s.folk[id]
	var party=g.party.id(g)==id
	var ranked={}
	for k in g.wild.KEYS:
		var level=rank(g,id,k)
		if party:
			if s.wild.trails[k].step!=0 or f.rounds.get("passed575_"+k,-1)==level: continue
			var guide=g.Social.page(g,"guide56/"+k)
			if guide and guide.state=="pledged": continue
		else:
			if level>=2: continue
			if f.has("shore") and k!="foam": continue
			if k=="foam" and not f.has("shore") and not (level or f.rounds.has("east_trip") or s.sea.stage>0): continue
			if f.rounds.get("avoid_"+k,-1)>=s.market.season: continue
		# Keep a personally observed lead, a useful technique or a nearby
		# rumour ahead of a distant rumour. No random assignment.
		var skill=g.wild.SKILL[k]
		var knows=skill in g.study.skills(g,id)
		var dist=g.guild.actor(s,id).pos.distance_to(g.wild.pos[k][mini(level,1)])
		var score=level*7+int(knows and skill not in f.study.notes)*4+int(g.wild.pos[k][0].distance_to(s.p.pos)<18)*3
		if g.s.annals.people[id].role=="venture" and level==0: score+=3
		ranked[k]=score-dist/30.0
	var ordered=ranked.keys()
	ordered.sort_custom(func(a,b):return ranked[a]>ranked[b])
	return ordered.slice(0,2)

func priority(g,id):
	var s=g.s
	if s.clock<100 or FIRST.focus(g) or not s.has("wild") or not s.has("annals"): return 0
	var f=s.folk[id]
	if waiting.get(id,0)>s.clock or f.rounds.get("ask575",-1)>s.clock or not can_depart(g,id): return 0
	if g.party.id(g)==id and not s.wild.notes.get(id,{}) and s.clock<180: return 0
	return 1 if choices(g,id) else 0

# Directly observed travel companions, not a claim to know distant plans.
func travelling_with(g,id,k):
	var b=g.guild
	var here=b.actor(g.s,id)
	var peers=[]
	for peer in b.IDS:
		if peer==id: continue
		var f=g.s.folk[peer]
		if f.mission!="seek_"+k or "trace_"+k not in f.jobs: continue
		var person=b.actor(g.s,peer)
		if person.hp<=0 or here.pos.distance_to(person.pos)>6 or not g.clear(here.pos,person.pos): continue
		peers.append(b.tag(peer))
	return peers

func context(g,id):
	var s=g.s
	if s.clock<100 or FIRST.focus(g) or not s.has("wild") or not s.has("annals"): return {}
	var f=s.folk[id]
	if f.rounds.get("ask575",-1)>s.clock or not can_depart(g,id): return {}
	var keys=choices(g,id)
	if not keys: return {}
	var b=g.guild
	var party=g.party.id(g)==id
	var invite=not party and g.council.can_invite(g,id) and not g.society.busy(g,"player") and f.trust.get("player",0)>=0
	var notes={}
	var routes={}
	for k in keys:
		var level=rank(g,id,k)
		var found=g.wild.SITE[k].slice(0,level)
		var target=g.wild.SITE[k][mini(level,1)]
		var skill=g.wild.SKILL[k]
		var route="去"+AREA[k]+"查"+target
		var job="seek_"+k
		notes[target]={"亲见":found,"关联术":g.study.NAMES[skill],"会用":skill in g.study.skills(g,id),
			"已有笔记":skill in f.study.notes,"旅人会用":skill in g.study.skills(g,"player")}
		var peers=travelling_with(g,id,k)
		if peers: notes[target]["附近也在调查"]=peers
		if party:
			routes["invite_"+job]="向同行的旅人提议去"+AREA[k]+"查"+g.wild.SITE[k][0]+"，等对方答应再改道"
		else:
			var prep="先汲水做饭，" if f.rations<2 else ""
			routes[job]=prep+route+"，核对两处痕迹需一份行粮"
			if invite and f.rounds.get("passed575_"+k,-1)!=level: routes["invite_"+job]="先当面邀旅人，再"+routes[job]+"。被拒仍可独行"
	if party: routes.stay_course="照原路陪旅人，不提改道"
	else:
		var opts=b.options(g,id)
		for key in opts.keys().slice(0,2): routes[key]=opts[key]
	var d=b.PEOPLE[id]
	var data={"同行中":party,"候选调查":notes,"志向":s.annals.people[id].purpose,"上回受阻":f.retry_route,"对旅人信任":f.trust.get("player",0)}
	var state={"inquiry":data,"life":b.actor(s,id).hp,"food":f.rations,"place":g.map.area(b.actor(s,id).pos),
		"with_player":party,"traveller":{"task":s.market.commission,"meals":s.food},
		"last_team":g.council.team_fact(g,id),"tradeoff":g.People.R.VALUES[id]}
	return {"name":d[0],"traits":d[1]+"，"+d[3],"goal":d[2],"revision":f.revision,"options":routes,"status":state,
		"memories":b.recall(g,id,"field56","player",4)}

# This client-side check applies to both transport modes. It does not parse
# commands from prose; only the offered action ID can select a route.
func consistent(g,id,choice,say):
	const Prompt=preload("res://direct_prompt.gd")
	var key=choice.trim_prefix("invite_")
	if Prompt._cross_trail(say) or Prompt._conflicts({"个人线索":g.wild.testimony(g,id)},say): return false
	if key not in TRIPS: return true
	if choice==key and RegEx.create_from_string("要一起|一起去吗|同去吗|同行吗|跟我去|邀你").search(say): return false
	if choice!=key and ("我独自去" in say or "我一个人去" in say or "你已答应" in say): return false
	for k in g.wild.KEYS:
		for i in 2:
			var site=g.wild.SITE[k][i]
			if site not in say: continue
			if "seek_"+k!=key and RegEx.create_from_string("(?:打算|想|咱们|一起|先)去(?:查|调查|看)?"+site).search(say): return false
			if rank(g,id,k)<=i and RegEx.create_from_string("(?:我|已|亲眼|亲自)(?:见过|看过|查过|找到|发现|核实|破解)(?:了)?"+site).search(say): return false
	return true

func selected(g,id,choice,source,say):
	var f=g.s.folk[id]
	var key=choice.trim_prefix("invite_")
	var k=key.trim_prefix("seek_")
	if key not in TRIPS or not can_depart(g,id) or rank(g,id,k)>=2 or g.party.id(g)==id: return false
	if k not in choices(g,id): return false
	if choice.begins_with("invite_") and (f.rounds.get("passed575_"+k,-1)==rank(g,id,k) or not g.council.can_invite(g,id) or g.society.busy(g,"player") or f.trust.get("player",0)<0): return false
	f.origin=source
	f.phrase=say.left(42)
	f.stance=""
	f.retry_route=false
	f.mission=key
	f.work=0.0
	f.stuck=0.0
	f.agenda+=1
	f.revision+=1
	if f.rations<2: f.jobs.append_array(["supplies","cook"])
	if rank(g,id,k)==0: f.jobs.append(key)
	f.jobs.append_array(["trace_"+k,"sleep"])
	g.guild.remember(g,id,"route","决定调查"+g.wild.SITE[k][rank(g,id,k)])
	if choice.begins_with("invite_"): g.council.start_meet(g,id)
	return true

func propose(g,id,choice,say,source):
	var k=choice.trim_prefix("invite_seek_")
	var w=g.wild
	w.offer={"id":id,"k":k,"until":g.s.clock+75.0,"say":say.left(42),"source":source}
	w.flagged["invite"+id]=true
	w.speak(g,g.guild.tag(id)+" · 提议查"+w.SITE[k][0]+"，点「寻迹」")

func local(g,id):
	var s=g.s
	var f=s.folk[id]
	# Leave the first local contract and the first eastbound journey intact.
	if f.trips<2 or s.clock<260 or f.retry_route or f.rations<1 or g.party.id(g)==id: return false
	if s.clock<f.rounds.get("ask575",-1) or s.clock<waiting.get(id,0) or FIRST.focus(g): return false
	if not can_depart(g,id): return false
	var role=s.annals.people[id].role
	if role not in ["research","venture","mentor"] and not s.wild.notes.get(id,{}): return false
	for k in choices(g,id):
		if not rank(g,id,k) and not f.rounds.has("east_trip"): continue
		var key="seek_"+k
		if not selected(g,id,key,"本地",g.guild.ROUTES[key]): return false
		f.rounds.ask575=int(s.clock+320)
		g.world_dirty=true
		return true
	return false

func arrive(g,id,job):
	var s=g.s
	var b=g.guild
	var f=s.folk[id]
	var k=f.mission.trim_prefix("seek_")
	var index=0 if job in TRIPS else 1
	var place=g.wild.pos[k][index]
	var a=b.actor(s,id)
	if f.work<1.35: return
	if not f.jobs or f.jobs[0]!=job or job not in [f.mission,"trace_"+k] or rank(g,id,k)!=index or a.pos.distance_to(place)>.82 or not g.clear(a.pos,place) or a.hp<=0:
		return b.fail(g,id,"遗迹线索已变，先回去核对")
	if index==1:
		if f.rations<1: return b.fail(g,id,"补给不够核对第二处遗迹，先回去备粮")
		# A friendly investigator may briefly wait for an approaching peer.
		# Nobody waits on a peer who has already started work.
		if f.work<4.5:
			for peer in b.IDS:
				if peer==id or f.trust.get(peer,0)<0: continue
				var other=s.folk[peer]
				if not other.jobs or other.jobs[0]!=job or other.work>0 or other.rations<1: continue
				var nearby=b.actor(s,peer)
				if nearby.hp>0 and nearby.pos.distance_to(place)<7 and g.clear(a.pos,nearby.pos): return
		f.rations-=1
	g.wild.research(g,id,k,index+1)
	if index==1:
		var witness=g.party.id(g)==id and s.p.hp>0 and g.in_reach(place,4.5)
		if witness:
			f.rounds["joint_"+k]=f.trips
			b.remember(g,id,"inquiry","和旅人在"+g.wild.SITE[k][1]+"核对过印记","player",1)
			var skill=g.wild.SKILL[k]
			if skill in g.study.skills(g,id) and skill in g.study.skills(g,"player") and g.study.study_hint(g,"player",skill):
				g.notice.emit(b.tag(id)+"与你核实了"+g.study.NAMES[skill]+"进阶笔记","collect")
		# A second investigator gets credit for cooperation only if also
		# present and independently working on the same investigation.
		for other in b.IDS:
			if other==id or f.trust.get(other,0)<0: continue
			var person=s.folk[other]
			if person.trust.get(id,0)<0 or person.rations<1: continue
			if not person.jobs or person.jobs[0]!=job or person.work<=0: continue
			var peer=b.actor(s,other)
			if peer.hp<=0 or peer.pos.distance_to(place)>.82 or not g.clear(peer.pos,place): continue
			b.remember(g,id,"inquiry","在"+g.wild.SITE[k][1]+"与"+b.tag(other)+"校对印记",other,1)
			b.remember(g,other,"inquiry","在"+g.wild.SITE[k][1]+"与"+b.tag(id)+"校对印记",id,1)
		f.xp+=1
	b.advance(g,f)
	g.save_next=true
