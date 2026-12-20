extends RefCounted
# Each stop uses the same arrival, visibility, combat and rest rules as local jobs.
const MISSIONS=["east_reed","east_wax","east_pump","east_cache","east_vault","east_echo","east_forge","east_inn"]
const JOBS=["east_pier","east_market","east_home"]
const SITES={"east_reed":"reed","east_wax":"hive","east_pump":"mill","east_cache":"glade",
	"east_vault":"vault","east_echo":"rift","east_forge":"smith","east_inn":"inn",
	"east_pier":"pier","east_market":"smith"}
const PROFILES={
	"shi":{"east_reed":"给药箱添一味药","east_cache":"沿着旧树根找药引","east_pump":"替采药人探清水路"},
	"mi":{"east_wax":"给种匣封蜡","east_reed":"试试能在暗处发芽的种穗","east_echo":"找出地底育苗的旧刻纹"},
	"wu":{"east_cache":"抢先寻到树洞里的琥珀","east_vault":"查明封库还埋着什么","east_forge":"让铁匠教我磨箭头"},
	"xia":{"east_pump":"核对风轮和回水管的走向","east_echo":"亲手拓下回声碑","east_vault":"把封库的铸印和水闸比一比"},
	"tao":{"east_inn":"学一道能带上山的干粮","east_wax":"给药罐换上防潮的封蜡","east_forge":"找铁匠学修汤锅"}}
const FINDS={
	"east_reed":"在鸣铃林割了一束荧穗","east_wax":"在林中蜂巢采到了蜜蜡","east_pump":"在风轮泵画下了水路图",
	"east_cache":"摸到树洞深处，找到了琥珀","east_vault":"在沉钟地宫拓下了封库铸印","east_echo":"在沉钟地宫拓下了回声碑文",
	"east_forge":"跟岚铎打铁，锻出了铜钉","east_inn":"在灯岸客栈学做了麦饼"}
const TOOLS={"shi":"嵌铜短斧","mi":"鸣铃霜杖","wu":"角背猎弓","xia":"刻度勘察刀","tao":"厚底铜锅"}

static func valid(id,f,has_reach):
	if f.mission in MISSIONS and (not has_reach or not f.mission in PROFILES[id]): return false
	var route=[]
	for k in f.jobs:
		if k in MISSIONS or k in JOBS: route.append(k)
	if route.is_empty(): return true
	if f.mission not in MISSIONS: return false
	# Invitations and other detours can interrupt the itinerary, but can
	# neither reorder the remaining eastern stops nor manufacture a sample.
	var order=["east_pier",f.mission,"east_market","east_home"]
	if route!=order.slice(-route.size()): return false
	if route.front()=="east_market" and f.mission not in f.bag: return false
	if route.front()=="east_home" and (f.mission in f.bag or not f.mission in f.known): return false
	return true

func destination(f):
	return f.mission if f.mission in MISSIONS and "east_home" in f.jobs and not f.lost else ""

func location(g,job):
	if job=="east_home": return g.DESK
	return g.reach.SITES[SITES[job]][0]

# Stable for the lifetime of a proposal, including after a reload. Two eastern
# candidates leave space for local goals and variants with a party invitation.
func offer(g,id,options):
	var s=g.s
	if not s.has("reach") or g.guild.actor(s,id).hp<45: return
	var f=s.folk[id]
	var weights={}
	for key in PROFILES[id]:
		if f.rounds.get(key,-1)==s.market.season: continue
		var roll=hash([s.reach.seed,id,key,f.trips,s.market.season])%100
		if key not in f.known: roll+=110
		if key in ["east_echo","east_vault"] and f.xp<2: roll-=45
		if key=="east_reed" and s.market.herbs==0: roll+=35
		if key=="east_inn" and f.rations<4: roll+=45
		weights[key]=roll
	var ranked=weights.keys()
	ranked.sort_custom(func(a,b):return weights[a]>weights[b])
	for key in ranked.slice(0,2):
		options[key]=g.guild.ROUTES[key]+"，"+PROFILES[id][key]+"。备粮经灯河镇，回镇交换后返驿"

func local_choice(g,id,options,preferred):
	var s=g.s
	var f=s.folk[id]
	if id=="wu" and s.market.owner=="player" and not "botany" in f.known and options.has("botany"):
		return "botany"
	var east=options.keys().filter(func(k):return k in MISSIONS)
	if not east or preferred in MISSIONS: return preferred
	# Preserve a first local errand and newly opened crossings. Head east
	# sooner when the traveller has already taken the road out of the valley.
	if preferred in ["bridge","seed","remedy"] and preferred not in f.known and not f.retry_route: return preferred
	if id=="tao" and preferred=="supplies" and f.rations<4: return preferred
	if f.retry_route and f.mission in MISSIONS: return preferred
	if f.trips==0 and s.p.pos.x<70 and s.clock<110: return preferred
	if f.rounds.get("east_trip",-1)==f.trips and s.p.pos.x<70: return preferred
	return east.front()

func plan(f):
	# The well and stove are shared even when the innkeeper is out of town.
	if f.rations<2: f.jobs.append_array(["supplies","cook"])
	f.jobs.append_array(["east_pier",f.mission,"east_market","east_home","sleep"])

func account(f):
	for i in range(f.mem.size()-1,-1,-1):
		var e=f.mem[i]
		if e.key in MISSIONS: return e.result
	return ""

func describe(f,id):
	var key=destination(f)
	var last=account(f)
	if key=="": return last
	return ("此行想"+PROFILES[id][key]+"。"+last).left(64)

func complete(g,id,job):
	var b=g.guild
	var s=g.s
	var f=s.folk[id]
	var mission=f.mission
	if job=="east_pier":
		if f.rations<1: return b.fail(g,id,"到灯河车站时已无行粮，折返备饭")
		f.rations-=1
		b.remember(g,id,job,"在灯河车站吃了一份干粮，接着"+b.ROUTES[mission])
	elif job in MISSIONS:
		# These samples are personal. The player's chest and gathering flags
		# are untouched even when both travellers arrive together.
		if job not in f.bag: f.bag.append(job)
		if job not in f.known: f.known.append(job)
		f.rounds[job]=s.market.season
		f.xp+=1
		var shared=s.market.team==id and g.in_reach(b.actor(s,id).pos,4.5)
		var line=("跟旅人一起" if shared else "")+FINDS[job]
		b.remember(g,id,job,line,"player" if shared else "",int(shared))
		b.announce(g,id,line+"，现在去找岚铎。")
		g.reach.news(g,b.tag(id)+line)
	elif job=="east_market":
		if mission not in f.bag: return b.fail(g,id,"样品不在身上，没能换到补给")
		f.bag.erase(mission)
		if s.market.team==id and g.in_reach(b.actor(s,id).pos,4.5): f.rounds.east_escort=f.trips+1
		var first=not f.rounds.has(job)
		f.rounds[job]=s.market.season
		f.tool=TOOLS[id]
		f.rations+=1
		var subsidy=2 if g.society.draw(g,2) else 0
		g.study.profile(g,id).credit+=subsidy
		var goods=b.GOODS[mission]
		var service="换上" if first else "修好"
		b.remember(g,id,job,"用"+goods+"向岚铎换了口粮"+("和 2 灯铢" if subsidy>0 else "")+"，"+service+f.tool,"smith",1)
		f.mem.back().swap={"对方":"岚铎","交出":goods,"换回":"口粮 1 份、2 灯铢" if subsidy>0 else "口粮 1 份",service:f.tool}
	elif job=="east_home":
		f.trips+=1
		f.xp+=2
		f.rounds.east_trip=f.trips
		var a=b.actor(s,id)
		var host=b.actor(s,"tao")
		var met=id!="tao" and host.hp>0 and a.pos.distance_to(host.pos)<3.3 and g.clear(a.pos,host.pos)
		if met:
			b.remember(g,"tao","news",b.tag(id)+"告诉我，"+FINDS[mission],id,1,"当面转述")
		b.remember(g,id,job,"从"+b.LABEL[mission]+"回驿"+("，跟陶茵说了沿路见闻" if met else "休整"),"tao" if met else "",int(met))
		b.finish_escort(g,id)
		b.announce(g,id,"到家了。"+FINDS[mission]+"！")
	b.advance(g,f)
