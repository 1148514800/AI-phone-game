extends RefCounted
# Temporary conversation history is scoped to a single open journey and
# endpoint. Only game-validated replies and facts are written to the vault.
var threads={}
var card={}
var waiting=[]
var previous={}
var next_signal=0.0

func clear():
	threads.clear()
	waiting.clear()
	card.clear()
	previous.clear()
	next_signal=0.0

func remember(id,question,answer,origin):
	if question.is_empty(): return
	var list=threads.get(id,[])
	list.append({"旅人":question.strip_edges().left(160),"答复":answer.left(80),"来源":origin})
	if list.size()>4: list.pop_front()
	threads[id]=list

func context(id):
	return threads.get(id,[]).duplicate(true)

func dismiss_message():
	if not card.get("invite",false): card.clear()

func dismiss_invite(id=""):
	if card.get("invite",false) and (id=="" or card.id==id): card.clear()

func _valid(g,item):
	var id=item.id
	if item.get("invite",false):
		return g.guild.offered(g,id) and item.until==g.s.folk[id].invite_until
	if item.get("join",false) and (g.party.id(g)!=id or g.guild.actor(g.s,id).hp<=0): return false
	return item.get("agenda",-1) in [-1,g.s.folk[id].agenda]

func _queue(g,item):
	var id=item.id
	waiting=waiting.filter(func(other):return other.id!=id or (other.reply and not item.reply))
	item.expires=g.s.clock+12.0
	waiting.append(item)

# Only the live meeting owns an acceptance button. Ordinary replies can wait
# behind it, but they must never reset the absolute arrival deadline.
func _invite(g,id):
	if not g.guild.offered(g,id): return
	var f=g.s.folk[id]
	if card.get("reply",false) and not card.get("invite",false) and card.until>g.s.clock and card.id!=id:
		_queue(g,card)
	waiting=waiting.filter(func(item):return item.id!=id or item.reply)
	card={"id":id,"source":"现场","line":"一起去吗？我会在这里等你。","verb":"邀你去"+g.guild.invitation_target(f),
		"until":f.invite_until,"invite":true,"reply":true}

func show(g,id,source,say,verb,seconds=7.0,reply=false,joining=false):
	var s=g.s
	if say.is_empty(): return
	if not reply and previous.get(id,"")==say and next_signal>s.clock: return
	if not card.is_empty() and not _valid(g,card): card.clear()
	var item={"id":id,"source":source,"line":say,"verb":verb,"reply":reply,"until":s.clock+seconds,"join":joining,
		"agenda":-1 if reply and verb=="交谈" else s.folk[id].agenda}
	if card.get("invite",false):
		if reply or source in ["云端","本机模型","模拟"]: _queue(g,item)
		return
	# A slow planning response can land while the player is reading a letter.
	# Keep one current decision per person, without overwriting a direct reply.
	waiting=waiting.filter(func(item): return item.id!=id or (reply and verb=="交谈"))
	if reply and card.get("reply",false) and card.id!=id and card.until>s.clock and source in ["云端","本机模型","模拟"]:
		_queue(g,item)
		card.until=minf(card.until,s.clock+2.5)
		return
	if not reply and card.get("reply",false) and card.until>s.clock:
		if source in ["云端","本机模型","模拟"]:
			_queue(g,item)
			card.until=minf(card.until,s.clock+2.25)
		return
	card=item
	previous[id]=say
	next_signal=s.clock+8

func tick(g):
	if not card.is_empty() and (not _valid(g,card) or card.until<=g.s.clock): card.clear()
	if not card.get("invite",false):
		for id in g.guild.IDS:
			if g.s.folk[id].invite_until>g.s.clock and g.guild.offered(g,id):
				_invite(g,id)
				break
	if waiting.is_empty() or card.get("until",0)>g.s.clock: return
	while not waiting.is_empty():
		var item=waiting.pop_front()
		if item.expires<=g.s.clock or not _valid(g,item): continue
		show(g,item.id,item.source,item.line,item.verb,5.0,item.reply,item.get("join",false))
		break

func update(g,id,verb):
	var s=g.s
	var b=g.guild
	if verb=="invite":
		_invite(g,id)
		return
	var close=g.in_reach(b.actor(s,id).pos,7) or b.watch==id or s.market.team==id
	if not close and verb not in ["cancel_aid","donate"]: return
	var cases={"pair":"西口碰头了。你开路，我盯住桥边。","share":"药草分好了，回柜台去。","donate":"拿着，留点力气应付下一波。","cancel_aid":"咱们错过了，我先回原路。","supply":"火塘添了一份干粮，路上记得取。","join":"路上互相照应，走散了我会等你。","remedy":"我把采回的药草做成了药，受伤了就回驿。"}
	if verb in cases:
		show(g,id,"现场",cases[verb],b.state(g,id),5.2,verb=="donate",verb=="join")

func active(g):
	return not card.is_empty() and card.until>g.s.clock and (g.guild.watch=="" or g.guild.watch==card.id) and _valid(g,card)

func draw(ui):
	var g=ui.g
	if not active(g): return
	var id=card.id
	var danger=g.combat.boss.nearby(g)!=null or g.enemy(ui.p,6)!=null
	var who=g.guild.tag(id)
	var color=ui.game.board.ACCENT[id]
	var speech=card.line
	if danger:
		var at=Vector2(ui.size.x-ui.safe-103,213)
		ui.box(Rect2(at-Vector2(99,31),Vector2(198,62)),ui.PANEL,14,Color(color,0.7))
		ui.text(at-Vector2(0,11),who+" · "+card.source,16,color,true,false,174)
		ui.text(at+Vector2(0,12),card.verb+"   ›",19,ui.PAPER,true,false,179)
		ui.hits.append([Rect2(at-Vector2(99,31),Vector2(198,62)),"road_reply"])
		return
	var x=ui.center.x
	var y=159+ui.top_pad
	if g.guild.watch!="": y=179+ui.top_pad
	var rect=Rect2(x-293,y-48,586,96)
	ui.box(rect,Color("0f2c38f5"),19,Color(color,0.75))
	ui.game.board.portrait(ui,id,Vector2(x-237,y),32)
	var two_lines=speech.length()>18
	var start=Vector2(x-185,y-27 if two_lines else y-20)
	ui.text(start,who+"   ·   "+card.source+"   /   "+card.verb,19,color,false,false,343)
	if two_lines:
		# Put exchanges and lessons on their own line after the reward split.
		var cut=speech.find("。")+1
		if cut==0 or cut>18 or speech.length()-cut>18: cut=18
		var rest=speech.substr(cut)
		ui.text(start+Vector2(0,27),speech.left(cut),20,ui.PAPER,false,false,367)
		ui.text(start+Vector2(0,54),rest if rest.length()<=18 else rest.left(17)+"…",20,ui.PAPER,false,false,367)
	else: ui.text(start+Vector2(0,38),speech,20,ui.PAPER,false,false,367)
	ui.button(Vector2(x+235,y),92,"同行 %d"%ceili(card.until-g.s.clock) if card.get("invite",false) else "回话","road_reply",true,59)
	ui.hits.append([rect,"road_reply"])
