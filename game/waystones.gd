extends RefCounted
# A road keeper can lend a counterweight to one traveller OR run the local works.
# No seeded rolls, navigation pins, or extra items. See expertise511 for long-term evidence.
const Craft=preload("res://expertise511.gd")
const R=preload("res://registry.gd")
const POST={"dew":Vector2(39,97),"echo":Vector2(100,89),"wake":Vector2(166,110)}
const NAME={"dew":"分水鹿","echo":"听风梭","wake":"迎潮舟"}
const PLACE={"dew":"第一道浅槽北岸","echo":"鸣铃林南口的岔道","wake":"南灯龛以南的栈桥"}
const HUE={"dew":"8affe3","echo":"ffd57c","wake":"a9cfff"}
const STORY={
	"dew":"药农把泉分给三户，水轮替他们记着各家的份额。",
	"echo":"铸铃人把梭子留在林口，借两侧的风给矿车探路。",
	"wake":"灯船不认星辰。摆渡人用三根桩上的盐痕算潮高。"}
const RULE={"dew":"满渠六份，每孔一份。扣上那家，余下两家共得四份。",
	"echo":"梭上每根羽毛都吃风。轻端两倍，恰与重端相抵。取轻端。",
	"wake":"潮每退一格就露出一道刻痕，取第二个露顶的桩。"}
const MARK={"dew":"泉孔","echo":"风羽","wake":"水下刻痕"}
const BARS={"dew":[3,2,1],"echo":[2,1,3],"wake":[2,3,1]}
const HINT={"dew":"六份扣去四份，找与差额相同的泉孔。","echo":"找一对数，大数恰是小数的两倍。","wake":"从少到多排，取中间的那根。"}
# Tone suggestions describe perception, never a past event or a promised action.
const VOICE={
	"shi":"少说形容词，先看落脚处、分量和退路；不稳妥就直说。",
	"mi":"用田野笔记般的短句，分清看到的和仍待验证的，偏爱比较细微变化。",
	"wu":"爽快好胜，喜欢从另一条路想办法；危险时也得承认拿不准。",
	"xia":"像一起走山路的熟人，先关心对方的处境，再提自己不同的看法。",
	"tao":"热心而务实，会留意大家手里的补给和代价，不把关心说成说教。",
	"xiu":"直觉敏锐，留心水纹、声音与方向；不用家世作开场。",
	"lian":"精打细算，先说谁承担风险，再谈回报。报价要有依据。",
	"yan":"谨慎好问，爱找反例，区分文字记载、传闻和亲眼所见。",
	"wan":"温和有主意，会替落单的人想一想，也敢拒绝勉强的约定。"}
const TRAIN={"scout":"辨迹","guard":"折锋","weave":"续咏","aid":"同袍"}
const EFFECT={"scout":"循迹处置能加强复查，护送引火多十八秒","guard":"三段剑收招可震落近身飞刺","weave":"术理共鸣后，下一次施法更快就绪","aid":"三段剑同时护住身边的同伴"}
const GIFT={"dew":"guard","echo":"weave","wake":"aid"}
var error=""
var failed=0

func setup(c):
	c.merge({"stones":{},"habits":{}})
	error=""
	failed=0

static func valid(c,now=INF):
	var stones=c.get("stones",{})
	var habits=c.get("habits",{})
	if not stones is Dictionary or not habits is Dictionary: return false
	if c.has("stones")!=c.has("habits"): return false
	var carried=0
	for k in stones:
		if not k in POST or not stones[k] in ["local","carry"]: return false
		carried+=int(stones[k]=="carry")
	if carried>1: return false
	for id in habits:
		if id not in R.OWNERS or not habits[id] is Array or habits[id].size()>6: return false
		for act in habits[id]:
			if act not in TRAIN: return false
	return Craft.valid(c,now)

static func specialty(s,id):
	return s.currents.get("expertise",{}).get(id,{}).get("best","")

static func trained(s,id,key):
	return Craft.trained(s,id,key)

static func deployed(s,id,key):
	return style(s,id)==key and Craft.applied(s,id,key)

static func adventure(g,id,key):
	if id not in R.OWNERS or key not in TRAIN: return false
	var track=g.s.currents.get("expertise",{}).get(id,{}).get("skills",{}).get(key,{})
	if "venture" in track.get("deeds",[]): return false
	record(g,id,key,"venture")
	return true

static func proof(s,id):
	var best=specialty(s,id)
	return TRAIN[best]+" · "+Craft.facts(s,id,best) if best!="" else ""

static func style(s,id):
	var c=s.currents
	if id=="player":
		for k in c.get("stones",{}):
			if c.stones[k]=="carry": return GIFT[k]
		var picked=c.get("expertise",{}).get(id,{}).get("pick","")
		if picked!="": return picked
	var best=specialty(s,id)
	return best if best!="" else habit(s,id)

static func habit(s,id):
	var h=s.currents.get("habits",{}).get(id,[])
	if h.size()<2: return ""
	var best=""
	var n=1
	for key in h:
		if h.count(key)>=n and h.count(key)>1:
			best=key
			n=h.count(key)
	return best

static func record(g,id,key,deed="",drill=true):
	var s=g.s
	var c=s.currents
	if not c.has("habits") or id not in R.OWNERS or key not in TRAIN: return
	var old=style(s,id) if id=="player" else specialty(s,id)
	if drill:
		if not c.habits.has(id): c.habits[id]=[]
		var h=c.habits[id]
		h.append(key)
		if h.size()>6: h.pop_front()
	elif not c.get("expertise",{}).get(id,{}).get("skills",{}).has(key): return
	var advanced=deed!="" and Craft.applied(s,id,key)
	var learned=deed!="" and Craft.add(s,id,key,deed,drill)
	var applied=deed!="" and not advanced and Craft.applied(s,id,key)
	var now=style(s,id) if id=="player" else specialty(s,id)
	if id=="player":
		if applied: g.notice.emit(TRAIN[key]+"活用 · "+Craft.USE[key],"success")
		elif learned: g.notice.emit("练成"+TRAIN[key]+" · "+Craft.ADVANTAGE[key],"success")
		elif now!="" and now!=old: g.notice.emit(TRAIN[now]+" · "+EFFECT[now],"collect")
	elif now!="" and now!=old:
		g.guild.remember(g,id,"discipline","凭"+Craft.facts(s,id,now)+"练就"+TRAIN[now])
	elif applied:
		g.guild.remember(g,id,"discipline",TRAIN[key]+"活用 · "+Craft.facts(s,id,key))
	g.world_dirty=true

# Share a page the teacher has actually mastered. It cannot teach a missing
# spell, grant a cast or complete an untested experiment.
static func tutor(g,teacher,pupil,k):
	if teacher==pupil or style(g.s,teacher)!="aid" or not trained(g.s,teacher,"aid"): return
	for spell in g.currents.lab.PAIR.get(k,[k]):
		if spell not in g.study.skills(g,pupil) or not g.study.advanced(g,teacher,spell): continue
		if not g.study.study_hint(g,pupil,spell): continue
		var note=g.guild.tag(teacher)+"传下"+g.study.NAMES[spell]+"进阶笔记"
		if pupil=="player": g.notice.emit(note,"collect")
		else: g.guild.remember(g,pupil,"discipline",note,teacher)
		g.world_dirty=true
		return

static func sweep(g,id,a):
	var s=g.s
	# The swing is a sword habit. Automatic shielding must not train itself.
	record(g,id,"guard")
	var active=style(s,id)
	var reacted=false
	if active=="guard":
		var peer=g.party.id(g)
		var shielded=null
		if peer!="" and id in ["player",peer] and Craft.applied(s,id,"guard"):
			var b=s.p if id==peer else g.party.member(g)
			if b.hp>0 and a.pos.distance_to(b.pos)<4 and g.clear(a.pos,b.pos): shielded=b
		for i in range(s.shots.size()-1,-1,-1):
			var p=s.shots[i].pos
			var cover=shielded!=null and p.distance_squared_to(shielded.pos)<2.25 and g.clear(p,shielded.pos)
			if (cover or p.distance_squared_to(a.pos)<7.84) and g.clear(p,a.pos):
				s.shots.remove_at(i)
				reacted=true
				if cover: g.combat._effect(s,"vortex59",shielded.pos,.42,shielded.look)
		if reacted:
			if trained(s,id,"guard"): a.protected_until=maxf(a.get("protected_until",0),s.clock+.55)
			g.combat._effect(s,"vortex59",a.pos,.42,a.look)
	elif active=="aid":
		var peer=g.party.id(g)
		if peer=="" or not id in ["player",peer]: return
		var b=s.p if id==peer else g.party.member(g)
		if b.hp>0 and a.pos.distance_to(b.pos)<4 and g.clear(a.pos,b.pos):
			b.protected_until=maxf(b.get("protected_until",0),s.clock+.85)
			g.combat._effect(s,"mantle59",b.pos,.6,b.look)
			reacted=true
	if reacted and g.near(a.pos,10): g.combat._label(g,a,TRAIN[active])

static func resonance(g,id,body,k=""):
	record(g,id,"weave","duo_"+k if k in POST else "")
	if style(g.s,id)!="weave": return
	if id=="player": g.s.spell_cd=maxf(0,g.s.spell_cd-.5)
	else: body.spell_ready31=maxf(g.s.clock,body.get("spell_ready31",0)-.5)
	if g.near(body.pos,10): g.combat._label(g,body,"续咏")

static func correct(k,i):
	var a=BARS[k]
	match k:
		"dew": return a.reduce(func(x,y):return x+y,0)-a[i]==4
		"echo": return a[i]*2 in a
		_: return a[i]>a.min() and a[i]<a.max()

static func close_to(g,k):
	return k in POST and g.s.p.hp>0 and g.in_reach(POST[k],2.25) and not preload("res://first_path.gd").focus(g)

func page(g,k):
	if k.begins_with("trail_"): return g.currents.relief.page(g,k.trim_prefix("trail_"))
	var s=g.s
	var stones=s.currents.stones
	var act=style(s,"player")
	var partner=g.party.id(g)
	var lines=[]
	var opts=[]
	if k=="skills":
		var id="player"
		lines.append("首门靠相关经历入门，兼修须活用。两轮实践相隔45秒。")
		for key in TRAIN:
			var label="活用" if Craft.applied(s,id,key) else "已学" if trained(s,id,key) else "待习"
			var tip=Craft.USE[key] if label=="活用" else Craft.LESSON[key]
			if specialty(s,id)=="": tip=Craft.BEGIN[key]
			lines.append(TRAIN[key]+" · "+label+"　"+tip)
		lines.append("险途中的实际贡献也能与相关经历相印证。")
		return ["习艺   /   仅当前身手生效",lines,[["回到印记","stone_guide"],["回到旅途","close"]]]
	if k=="guide":
		var best=specialty(s,"player")
		var carrying="carry" in stones.values()
		if best=="":
			lines.append("近六次常用成习。到「习艺」查看怎样用相关经历练成专长。")
		else:
			lines.append("专长 · "+proof(s,"player")+"　近习 · "+TRAIN.get(habit(s,"player"),"未定"))
		var source="借印" if carrying else "身手"
		lines.append(source+" · "+TRAIN.get(act,"尚在摸索")+"　"+EFFECT.get(act,"两次同类经历可成习"))
		if trained(s,"player",act): lines.append("精通 · "+Craft.ADVANTAGE[act])
		if partner!="": lines.append(g.guild.tag(partner)+" · "+TRAIN.get(style(s,partner),"尚在摸索"))
		for key in POST:
			lines.append(PLACE[key]+" · "+NAME[key]+"　"+{"carry":"随身","local":"镇守"}.get(stones.get(key,""),"传闻有三道刻印"))
		var other=Craft.next_style(s)
		if other!="": opts.append(["改用"+TRAIN[other],"stone_practice"])
		opts.append_array([["习艺","stone_skills"],["回到寻迹","trails56"]])
		if other=="": opts.append(["回到旅途","close",1])
		return ["守路人的印记",lines,opts]
	lines=[STORY[k]]
	var tip=g.currents.relief.hint(g,k)
	if tip!="": lines.append(tip)
	if k in stones:
		var loan=stones[k]=="carry"
		lines.append("驻守 · 当地异象复查强度加一，下一次异象间隔延长。")
		lines.append("借印 · "+TRAIN[GIFT[k]]+"，"+EFFECT[GIFT[k]]+"。")
		lines.append("身上只能留一印，借新印会送还旧印。随时可回来交换。")
		opts=[["归还镇守" if loan else "借印同行","stone_swap",1],["三地传闻","stone_guide"],["离开","close"]]
		return [NAME[k]+"  /  "+("随身" if loan else "镇守当地"),lines,opts]
	lines.append(RULE[k])
	lines.append("从左到右 · "+MARK[k]+"　　　　"+"　　　　　".join(BARS[k].map(func(n):return "◆".repeat(n))))
	if error==k: lines.append("铜扣弹开了。"+(HINT[k] if failed>1 else "再看看三道印的差别。"))
	for i in 3: opts.append([["左印","中印","右印"][i],"stone_"+str(i)])
	return [NAME[k]+"  /  试着扣合一印",lines,opts]

func action(app,id):
	if not id.begins_with("stone_"): return false
	var g=app.g
	if id=="stone_practice" and app.page=="post_guide":
		Craft.choose(g)
		return true
	if id=="stone_skills" and app.page=="post_guide":
		app.show_page("post_skills")
		return true
	var k=app.page.trim_prefix("post_")
	if id=="stone_guide" and (app.page in ["trails56","post_skills"] or (app.page.begins_with("post_") and close_to(g,k))):
		app.show_page("post_guide")
		return true
	if not app.page.begins_with("post_") or not close_to(g,k): return true
	var stones=g.s.currents.stones
	var old=stones.duplicate()
	if id=="stone_swap" and k in stones:
		var loan=stones[k]=="carry"
		for other in stones: stones[other]="local"
		if not loan: stones[k]="carry"
	elif not k in stones and id in ["stone_0","stone_1","stone_2"]:
		if not correct(k,int(id.right(1))):
			failed=failed+1 if error==k else 1
			error=k
			app.play("droplet")
			return true
		stones[k]="local"
	else: return true
	if not g.save():
		g.s.currents.stones=old
		return true
	error=""
	app.play("seal")
	g.combat._effect(g.s,g.currents.lab.FX[k],POST[k],.55)
	return true

static func draw(land):
	var s=land.g.s
	for k in POST:
		var p=POST[k]
		if not land.bounds.grow(2).has_point(p): continue
		var at=p*16
		var active=s.currents.get("stones",{}).get(k,"")=="local"
		var ink=Color("293243")
		var t=land.t
		var c=Color(HUE[k])
		# The lacquered crossbar casts a single shadow under the three pins.
		land.draw_rect(Rect2(at+Vector2(-22,2),Vector2(44,5)),Color("2c203779"))
		land.draw_rect(Rect2(at+Vector2(-20,0),Vector2(40,4)),ink)
		land.draw_rect(Rect2(at+Vector2(-19,1),Vector2(38,1)),Color("d58851"))
		if active:
			land.draw_arc(at,26+sin(t*2),0,TAU,28,Color(c,.45),1.0)
		for j in 3:
			var x=at+Vector2((j-1)*13,3)
			var n=BARS[k][j]
			var y=6+n*4
			land.draw_rect(Rect2(x-Vector2(5,2),Vector2(11,4)),Color("182c406f"))
			land.draw_rect(Rect2(x-Vector2(4,y),Vector2(8,y+1)),ink)
			land.draw_rect(Rect2(x-Vector2(3,y-1),Vector2(6,y-2)),Color("775249"))
			land.draw_rect(Rect2(x-Vector2(5,y),Vector2(10,3)),Color("f7bc71") if not active else c)
			for h in n:
				land.draw_rect(Rect2(x-Vector2(2,5+4*h),Vector2(4,2)),c)
			if active or j==int(t*1.4)%3:
				var tip=x-Vector2(0,y+6+roundf(2*sin(t*3+j)))
				land.draw_circle(tip,6,Color(c,.2))
				land.draw_rect(Rect2(tip-Vector2(1,3),Vector2(2,6)),c)
				land.draw_rect(Rect2(tip-Vector2(2,1),Vector2(4,2)),Color.WHITE)
		if not land.low:
			for j in 8:
				var phase=fposmod(t*.38+j*.381,1)
				var off=Vector2(sin(j*4+phase*4)*25,-phase*30)
				if k=="echo": off=Vector2(phase*60-30,-10+cos(t*3+j)*10)
				if k=="wake": off=Vector2(j*6-21,-9+sin(t*2+j)*5)
				land.draw_rect(Rect2(at+off.round(),Vector2(3,1)),Color(c,.7))

