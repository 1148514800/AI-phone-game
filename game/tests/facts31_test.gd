extends SceneTree
# Offline contract checks only. Handwritten envelopes exercise validation,
# never provider behaviour or the accuracy of a model.
const World=preload("res://expedition.gd")
const Advisor=preload("res://ai.gd")
var passed=0
var failed=0

func check(ok,label):
	print("PASS " if ok else "FAIL ",label)
	if ok: passed+=1
	else: failed+=1

func fresh():
	var g=World.new("user://facts31-"+Crypto.new().generate_random_bytes(10).hex_encode())
	g.s.reach.seed=71
	for f in g.s.folk.values(): f.at=200.0
	return g

func chat(g,id,question):
	var ctx=g.plan_context(id,"chat",question)
	ctx.kind="chat"
	ctx.message=question
	ctx.allowed=ctx.options.keys()+["decline"]
	ctx.protocol=2
	ctx.trigger="journey"
	return ctx

func personal():
	var g=fresh()
	var f=g.s.folk.xia
	f.bag=["herb","seed","ore0","gate","ore3","east_wax","moss","herb","root"]
	f.rations=0
	f.coin=4
	g.s.food=9
	g.s.camp_stock=2
	g.s.trust=-2
	f.trust={"player":3,"smith":4,"tutor":1}
	g.guild.remember(g,"xia","news","石遥说他在西桥采了药","shi",0,"当面转述")
	f.known=["pipe","水闸keep"]
	f.rounds.pipe=1
	g.study.equip(g,"xia","shell")
	g.study.equip(g,"xia","guard")
	g.study.learn(g,"xia","gale")
	g.study.study_hint(g,"xia","gale")
	for i in g.study.NEED: g.study.practice(g,"xia","gale")
	var status=chat(g,"xia","你随身都有些什么？").status
	check(status.inventory=={"药草":2,"霜籽":1,"矿石":4,"蜜蜡":1,"寒苔":1},"Complete personal pack and grouped ore, even beyond six items")
	check(status.food==0 and status.coins==4 and status.stock==2 and status.traveller.meals==9,"Personal, player and camp supplies kept distinct")
	check(status.bonds["旅人"]==1 and status.bonds["岚铎"]==4 and status.bonds["铃禾"]==1 and status.actual_partner=="无","Named trust includes story history without making a team")
	check(status.checked_sites["回水铜管"]=="亲历" and status.checked_sites["保留冷却"]=="水闸公报" and "当面转述" in str(status.recent_outcomes),"Observed, reported and public facts are labelled")
	var growth=status.growth
	check(status.gear==f.tool and growth["护甲"]==g.study.GEAR.guard and growth["备用装备"]==g.study.GEAR.shell and growth["饰品"]=="无","Tool, worn gear, spare item and empty slot")
	check(g.study.FORMS.gale in growth["法术"] and g.study.FORMS.gale in growth["笔记"] and g.study.NAMES.fire not in growth["法术"],"Only learned spells and actual advancement")
	f.at=0.0
	var plan=g.plan_context("xia")
	check(plan.status.inventory==status.inventory and plan.status.growth==growth and plan.status.bonds==status.bonds,"Same authoritative facts for planning and speech")
	g.guild.remember(g,"xia","invite","当面邀请旅人一起行动","player")
	check(chat(g,"xia","你跟谁一队？").status.last_team=="无结伴记录","Invitation is not a past agreement")
	g.guild.remember(g,"xia","join","应邀和旅人同行","player")
	g.guild.remember(g,"xia","leave","旅人提前离开队伍","player")
	status=chat(g,"xia","现在的同伴是谁？").status
	check("旅人" in status.last_team and status.actual_partner=="无","Past agreement separate from current companion")

func barter():
	var g=fresh()
	var b=g.guild
	var f=g.s.folk.mi
	b.remember(g,"mi","east_market","上次拿荧穗换了口粮","smith",1)
	var question="最近一次在岚铎的铁铺用什么换了口粮？"
	check(chat(g,"mi",question).status.last_trade=="上次拿荧穗换了口粮","Legacy unstructured exchange survives")
	f.mission="east_wax"
	f.jobs=["east_wax","east_market","east_home","sleep"]
	for _step in 2:
		f.actor.pos=b.route(g,"mi")
		b.run_job(g,"mi",1.5)
	var actual=f.mem.back()
	var ctx=chat(g,"mi",question)
	check(ctx.status.last_trade==actual.result and ctx.status.exchange["交出"]=="蜜蜡" and ctx.status.exchange["换上"]==f.tool,"Exchange recorded by actual market job")
	check("蜜蜡" not in ctx.status.inventory and ctx.status.food==1 and ctx.status.growth["灯铢"]==5,"Paid sample no longer carried, proceeds accounted for")
	check("荧穗" not in str(ctx.memories) and "荧穗" not in str(ctx.status.recent_outcomes) and actual.result in ctx.memories.front(),"No older competing trade in recollections")
	b.remember(g,"mi","equip_guard","付 4 灯铢向岚铎买下并换上蜡纹轻甲","smith",1)
	f.mem.back().swap={"对方":"岚铎","交出":"4 灯铢","换回":"蜡纹轻甲"}
	b.remember(g,"mi","study_fire","付 3 灯铢向铃禾学会了火球","tutor",1)
	f.mem.back().swap={"对方":"铃禾","交出":"3 灯铢","换回":"火球"}
	check(chat(g,"mi","最近与岚铎的交易是什么？").status.exchange["换回"]=="蜡纹轻甲","Retrieve most recent exchange with this person")
	check(chat(g,"mi","你给铃禾交了多少学费？").status.exchange["交出"]=="3 灯铢","Tuition queried separately")
	check(chat(g,"mi",question).status.exchange["交出"]=="蜜蜡","Purpose distinguishes provisioning from gear purchases")
	check(not chat(g,"shi",question).status.has("last_trade"),"Never borrow another traveller's exchange")
	check(g.save() and chat(World.new(g.vault.folder),"mi",question).status.exchange==ctx.status.exchange,"Structured trade survives reload")
	g.s.p.pos=b.actor(g.s,"wu").pos
	g.s.pack=["ore1","ore2"]
	g.s.folk.wu.bag=["seed"]
	check(b.trade(g,"wu") and chat(g,"wu","和我换了什么？").status.exchange["交出"]=="霜籽","Merchant gives seed to player for ore")
	g.s.p.pos=b.actor(g.s,"mi").pos
	check(b.trade(g,"mi") and chat(g,"mi","跟我交换了什么？").status.exchange["换回"]=="霜籽","Gardener receives seed from player")

func pending(ai,g,id,line,words):
	var ctx=chat(g,id,line)
	ai.mode="mock"
	ai.chat_serial=g.s.folk[id].dialog_version
	ai.deadline=Time.get_ticks_msec()+8000
	ai.pending={"world_id":g.s.world,"actor_id":id,"request_id":"offline","plan_id":"1","save_epoch":ai.epoch,"version":ctx.revision,"ttl":8,"context":ctx}
	var reply=ai.pending.duplicate(true)
	reply.erase("context")
	reply.merge({"say":words,"action":"talk","source":"mock"})
	return reply

func freshness():
	var g=fresh()
	var f=g.s.folk.shi
	var ai=Advisor.new()
	var r=pending(ai,g,"shi","你有几份干粮？","我有0份干粮。")
	f.agenda+=1
	f.actor.pos=g.DESK
	check(ai.valid(g,r),"Unrelated movement and a job change do not cancel a reply")
	f.rations+=1
	check(ai.invalid_reason(g,r)=="facts_changed","Reject an obsolete ration count")
	r=pending(ai,g,"shi","你和岚铎换了什么？","没换过东西。")
	g.guild.remember(g,"shi","east_market","用琥珀向岚铎换了口粮","smith",1)
	check(ai.invalid_reason(g,r)=="facts_changed","A first trade invalidates a delayed denial")
	r=pending(ai,g,"shi","你和岚铎换了什么？","上次拿琥珀换了口粮。")
	g.guild.remember(g,"shi","east_market","用荧穗向岚铎换了口粮","smith",1)
	check(ai.invalid_reason(g,r)=="facts_changed","An intervening trade invalidates the old answer")
	r=pending(ai,g,"shi","你会什么法术？","我会地脉。")
	g.study.learn(g,"shi","bolt")
	check(ai.invalid_reason(g,r)=="facts_changed","Newly learned skill invalidates old list")
	r=pending(ai,g,"shi","你穿的护甲叫什么？","还没穿护甲。")
	g.study.equip(g,"shi","guard")
	check(ai.invalid_reason(g,r)=="facts_changed","Equipment slot changed in flight")
	r=pending(ai,g,"shi","你有几份干粮？","我有两份干粮。")
	check(ai.invalid_reason(g,r)=="fact_conflict","Explicitly contradictory quantity rejected")
	r=pending(ai,g,"shi","现在跟谁走？","我和陶茵同行。")
	check(ai.invalid_reason(g,r)=="fact_conflict","A merchant is not a party member")
	r=pending(ai,g,"shi","上次跟谁走？","上次我和弥朔同行。")
	check(ai.valid(g,r),"Past tense does not assert a present partner")
	r=pending(ai,g,"shi","你会哪些法术？","我会火球。")
	check(ai.invalid_reason(g,r)=="fact_conflict","A spell on offer is not a learned spell")
	r=pending(ai,g,"shi","你穿什么护甲？","我装备着晴岩甲。")
	check(ai.invalid_reason(g,r)=="fact_conflict","Explicit gear assertion checked against active slot")
	r=pending(ai,g,"shi","你对旅人的信任如何？","我还不熟悉你。")
	f.trust.player=2
	check(ai.invalid_reason(g,r)=="facts_changed","Trust changes invalidate only relevant answers")
	var words="干粮剩一份。我得留着赶路。"
	check(g.accept_plan("shi","talk",words,"模拟","chat") and f.dialog.back().text==words and g.s.dispatch_log.back().line==words and g.radio.card.line==words,"Accepted external speech is never replaced by a canned correction")
	ai.free()

func proposals():
	var categories={}
	var max_size=0
	for id in ["shi","mi","wu","xia","tao"]:
		var g=fresh()
		var b=g.guild
		var f=g.s.folk[id]
		f.at=0.0
		var p=g.plan_context(id)
		var opts=p.options
		var books=opts.keys().filter(func(k):return k in b.apprentice.BOOKS)
		check(opts.size()<=10 and books and opts.has("invite_"+books.front()) and opts.keys().any(func(k):return k.begins_with("invite_east_")),"Solo and shared book and eastern options "+id)
		if not books: continue
		for i in 4: g.radio.remember(id,"问".repeat(160),"答".repeat(80),"模拟")
		var ctx=chat(g,id,"问".repeat(512))
		max_size=maxi(max_size,JSON.stringify(ctx).to_utf8_buffer().size())
		check(ctx.options.has("invite_"+books.front()) and ctx.options.has("talk") and ctx.options.size()<=10,"Dialogue can also propose a real exploration "+id)
		var eligible=true
		for balance in [3,5]:
			f.study.credit=balance
			for key in g.plan_context(id).options:
				if key in b.apprentice.ACTIONS: categories[key.get_slice("_",0)]=true
				if key.begins_with("invite_") and key.trim_prefix("invite_") in b.apprentice.ACTIONS:
					if key.trim_prefix("invite_") not in b.apprentice.BOOKS: eligible=false
		check(eligible,"No invitation to a personal lesson or purchase "+id)
		f.study.credit=3
		var book=books.front()
		if id=="shi":
			check(g.accept_plan(id,"invite_"+book,"一起去读书吗？","模拟","plan") and f.jobs.front()=="meet" and g.s.market.team=="","Proposal starts a rendezvous, not a team")
			for i in 100:
				g.tick(0.04,Vector2.ZERO,false)
				if b.offered(g,id): break
			check(b.offered(g,id) and b.invitation_target(f)==b.LABEL[book] and b.pass_offer(g,id,f.invite_until) and book in f.jobs and not g.council.can_invite(g,id),"Physical invitation, refusal, solo continuation and cooldown")
		else:
			g.study.learn(g,id,b.apprentice.ACTIONS[book])
			check(not g.accept_plan(id,"invite_"+book,"一起去读书吗？","模拟","plan") and f.jobs.is_empty(),"Stale book proposal rejected "+id)
	print("Largest test chat context ",max_size," bytes")
	check(max_size+1024<16384,"Full conversation and question fit the gateway envelope")
	check(categories.has_all(["book","study","research","equip"]),"All growth actions can reach a model")

func _init():
	personal()
	barter()
	freshness()
	proposals()
	print("FACTS31 pass=",passed," fail=",failed)
	quit(int(failed>0))
