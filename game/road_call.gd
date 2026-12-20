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

func show(g,id,source,say,verb,seconds=7.0,reply=false):
	var s=g.s
	if say.is_empty(): return
	if not reply and previous.get(id,"")==say and next_signal>s.clock: return
	# A slow planning response can land while the player is reading a letter.
	# Keep one current decision per person, without overwriting a direct reply.
	waiting=waiting.filter(func(item): return item.id!=id or (reply and verb=="交谈"))
	if not reply and card.get("reply",false) and card.until>s.clock:
		if source in ["云端","模拟"]:
			waiting.append({"id":id,"source":source,"line":say,"verb":verb,"expires":s.clock+12})
			if not card.get("invite",false): card.until=minf(card.until,s.clock+2.25)
		return
	card={"id":id,"source":source,"line":say,"verb":verb,"until":s.clock+seconds,"reply":reply}
	previous[id]=say
	next_signal=s.clock+8

func dismiss_invite(id):
	if card.get("invite",false) and card.id==id: card.clear()

func tick(g):
	if card.get("invite",false) and not g.guild.offered(g,card.id): card.clear()
	if waiting.is_empty() or card.get("until",0)>g.s.clock: return
	while not waiting.is_empty():
		var item=waiting.pop_front()
		if item.expires<g.s.clock: continue
		show(g,item.id,item.source,item.line,item.verb,5.0)
		break

func update(g,id,verb):
	var s=g.s
	var f=s.folk[id]
	var b=g.guild
	var close=g.in_reach(b.actor(s,id).pos,7) or b.watch==id or s.market.team==id
	if not close and verb not in ["cancel_aid","donate"]: return
	var cases={"pair":"西口碰头了。你开路，我盯住桥边。","share":"药草分好了，回柜台去。","donate":"拿着，留点力气应付下一波。","cancel_aid":"咱们错过了，我先回原路。","invite":"我到了。要和我一起走一段吗？","supply":"火塘添了一份干粮，路上记得取。","join":"路上互相照应，走散了我会等你。","remedy":"我把采回的药草做成了药，受伤了就回驿。"}
	if verb in cases:
		show(g,id,"现场",cases[verb],b.state(g,id),5.2,verb in ["invite","donate"])
		if verb=="invite":
			card.invite=true
			card.until=f.invite_until
			card.verb="邀你去"+b.LABEL.get(f.mission,"冒险")
			card.line="一起去吗？我会在这里等你。"

func active(g):
	return not card.is_empty() and card.until>g.s.clock and (g.guild.watch=="" or g.guild.watch==card.id) and (not card.get("invite",false) or (g.guild.offered(g,card.id) and card.until==g.s.folk[card.id].invite_until))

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
	var y=ui.center.y-142
	if g.guild.watch!="": y=179
	var rect=Rect2(x-293,y-48,586,96)
	ui.box(rect,Color("0f2c38f5"),19,Color(color,0.75))
	ui.game.board.portrait(ui,id,Vector2(x-237,y),32)
	var start=Vector2(x-185,y-20)
	ui.text(start,who+"   ·   "+card.source+"   /   "+card.verb,19,color,false,false,343)
	ui.text(start+Vector2(0,38),speech.left(19)+("…" if speech.length()>19 else ""),20,ui.PAPER,false,false,367)
	ui.button(Vector2(x+235,y),92,"同行 %d"%ceili(card.until-g.s.clock) if card.get("invite",false) else "回话","road_reply",true,59)
	ui.hits.append([rect,"road_reply"])
