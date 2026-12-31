extends RefCounted
# Shared across native and gateway requests. Values are competing motives,
# never claims about the world and never a prescribed reply or action.
const VALUES={
	"shi":"宁可折返也要给下一个采药人留退路。想清谁负重、在哪落脚。",
	"mi":"在乎能不能再来验证。拿两处小迹象作比较，留意根、土和湿气。",
	"wu":"急着抢先探路，但不肯白搭上同伴。想个别人没想到的分工。",
	"xia":"关心同伴，也怕传闻被当成证据。追问一个能当场查明的细节。",
	"tao":"在意少一份口粮由谁挨饿。用手边能做的一件小事表示关心。",
	"xiu":"肯替同伴探险。看不清时先听声辨方向，说清哪种信号才可信。",
	"lian":"宁可少赚也不坏约。先算误期和撤回的代价由谁担，不虚报价格。",
	"yan":"宁可拆开重试也不盲信旧法。想一项能推翻自己判断的小试验。",
	"wan":"嘴硬护短，怕人瞒伤逞强。留意手还能不能用、谁能搭把手。"
}
static func describe(g,id,data,kind):
	if id not in VALUES or not g.s.has("currents"): return
	var road=g.currents.road
	var tone=VALUES[id]
	var proof=road.proof(g.s,id)
	if proof!="": tone+=" 已有专长："+proof.left(32)+"。"
	var note=data.status
	if kind=="chat":
		tone+="像熟人说话，不报家门。假设只谈会怎么做。不同意可提出另一条路；答应办事必须选择对应动作。"
	elif note.get("inquiry",{}).has("个人调查"):
		tone+="传闻还没查过。只说这次选的路及代价，邀请要先问，拒绝不要许下额外承诺。"
	elif note.has("异象调查"):
		tone+="说清一个实际取舍，向打算同行的人说明需要什么。拒绝也可解释顾虑。"
	elif note.has("negotiation"):
		tone+="算上彼此的余粮和信任，只说一条动机，不自行加条件。"
	elif note.has("stage"):
		tone+="若上次受挫，先比较条件有无改变，再决定换办法、暂缓还是坚持。"
	else:
		tone+="挑一件眼下有代价的事主动商量，别复述志向。"
	data.traits=(data.traits.left(65)+"。"+tone).left(236)

static func reason(text):
	# Keep a character's dissent but never publish an invented agreement.
	if text.length()>0 and RegEx.create_from_string("不(去|接|想|打算|愿|行|成|能|方便|同意|合适|值|够)|先缓|再议|改天|算了|别去|拒绝|暂缓|等一等|走不开").search(text):
		if not RegEx.create_from_string("说好了|约定|一言为定|记我一份|交由我|我包了|放心交|保证|包在|送到|算我|有我|准时|一定|到时|说好|替你|留给|等我|明[天早晚日]|回头.{0,5}[送带给找去来]|[一二两三四五六七八九十]+[枚份袋斤个壶]|答应|成交|没问题|说定|我(这就|马上|会|去|来|负责|已经|已)|一起去|跟你走|交给我|给你|[0-9]|灯铢|铜钱|平分|已(经|完成|收到)").search(text):
			return text
	return ""

static func question(g,id,thread):
	var e=g.s.currents.open
	var f=g.s.folk[id]
	if not thread:
		if e and id in e.crew:
			return ["商量"+g.currents.TITLE[e.k],"这次调查你觉得最棘手的是什么？打算怎么办？"]
		if f.arc.state=="review": return ["问上次受挫","上次卡在哪里？你想换个什么办法？"]
		if g.currents.road.proof(g.s,id)!="": return ["问拿手本事","你现在最拿手的是哪一招，怎么练出来的？"]
	return g.wild.question(g,id,thread)

static func itinerary(g,id):
	# Only ordinary posted guild legs already visible on the member card.
	# Never disclose an unaccepted proposal or a private ruin coordinate.
	var b=g.guild
	var s=g.s
	var f=s.folk[id]
	var a=b.actor(s,id)
	if a.hp<=0 or f.lost or not f.jobs or f.work>0 or f.stuck>0 or f.stance=="wait" or f.mind.mode!="": return ""
	var first=f.jobs[0]
	if first not in ["supplies","report","cook","buy","meet","aid","watch","forage","survey","east_pier","east_home","east_market"]: return ""
	if not first in b.LABEL or not b.viable(g,f): return ""
	var distance=a.pos.distance_to(b.route(g,id))
	if distance<3: return ""
	return "往%s · 最快约%d秒"%[b.LABEL[first],ceili(distance/b.speed(s,id))]
