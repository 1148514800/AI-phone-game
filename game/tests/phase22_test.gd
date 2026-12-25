extends SceneTree
# Deterministic state-machine tests only. Separate logs cover Android storage and real requests.
const World=preload("res://expedition.gd")
const Link=preload("res://link_session.gd")
var errors=0
var passed=0

class Storage:
	var pair={}
	var writes=0
	func available(): return true
	func restore(): return pair.duplicate()
	func store(url,token):
		pair={"url":url,"token":token}
		writes+=1
		return true
	func forget():
		pair.clear()
		return true

class Channel:
	var source="local"
	var url=""
	var token=""
	var failure=""
	var mode=""
	var pending={}
	var starts=0
	func flights(): return []
	func configure(endpoint,key):
		url=endpoint
		token=key
		source="checking" if url else "local"
		starts+=1
		return true

func check(ok,what):
	if ok: passed+=1
	else: errors+=1
	print("PASS " if ok else "FAIL ",what)

func fresh():
	return World.new("user://check22-"+Crypto.new().generate_random_bytes(9).hex_encode())

func run_for(g,seconds):
	for i in roundi(seconds*50): g.tick(0.02,Vector2.ZERO,false)

func storage_test():
	var l=Link.new()
	var store=Storage.new()
	var ai=Channel.new()
	l.storage=store
	l.setup(ai)
	check(not l.saved and ai.starts==0,"No surprise login on first launch")
	check(not l.permitted("http://public.example","a".repeat(26)) and not l.permitted("https://test.example","sk-"+"a".repeat(26)) and not l.permitted(Link.LOOP,"arbitrary"),"Pairing restrictions")
	check(l.parts("test.example   \tcode  ").size()==2,"One-line input")
	l.begin(ai,"https://test.example","a".repeat(28),true)
	l.tick(ai,0)
	check(store.writes==0,"Do not store before handshake")
	ai.source="configured"
	l.tick(ai,1)
	check(store.writes==1 and l.saved,"Explicit opt-in on verified pair")
	l=Link.new()
	l.storage=store
	l.setup(ai)
	check(l.attempt and l.saved and l.restoring,"Cold auto handshake")
	ai.source="fallback"
	ai.failure="网关不可用"
	l.tick(ai,100)
	check(l.retry_at==5100 and store.writes==1,"Transient error keeps stored endpoint")
	l.tick(ai,5099)
	check(ai.starts==2,"Backoff respected")
	l.tick(ai,5100)
	check(ai.starts==3 and l.restoring,"Timed retry")
	ai.source="fallback"
	ai.failure="令牌无效"
	l.tick(ai,5200)
	l.tick(ai,100000)
	check(ai.starts==3 and not l.attempt and l.retry_at==0,"Auth refusal stops retries")
	l.begin(ai,"https://other.example","b".repeat(27),false)
	ai.source="configured"
	l.tick(ai,110000)
	check(store.writes==1 and store.pair.url=="https://test.example","One session cannot silently replace a saved pair")
	l.remember=true
	l.retry(ai,true)
	ai.source="configured"
	l.tick(ai,120000)
	check(store.writes==2 and store.pair.url==ai.url,"Explicit reconnect updates both values")
	l.drop_link(ai,false)
	check(l.saved and not ai.token and not l.active,"Disconnect current session")
	l.drop_link(ai,true)
	check(not l.saved and store.pair.is_empty(),"Forget cancels login")

func conversations():
	var g=fresh()
	for id in g.guild.IDS:
		for n in 5: g.council.local_chat(g,id,"private-line-"+id+str(n))
		var history=g.radio.context(id)
		check(history.size()==4 and history.front()["旅人"]=="private-line-"+id+"1" and history.back()["来源"]=="本地","Four most recent turns for "+id)
	check("private-line-" not in str(g.vault.restore()),"Raw prompt never serialized by the journal")
	check(World.new(g.vault.folder).radio.threads.is_empty(),"Previous journey cannot leak a chat thread")
	g=fresh()
	g.s.p.pos=g.CAMP
	g.meet(true,35)
	check(g.council.local_chat(g,"xia","别守住这里") and g.s.mode=="follow","Negative statement is not an order")
	check(g.council.local_chat(g,"xia","守住这里") and g.s.mode=="hold","Letter can issue an applicable party order")
	check(g.council.local_chat(g,"xia","跟我走") and g.s.mode=="follow","Release hold through conversation")
	check(g.accept_plan("xia","decline","先让我歇歇。","模拟","chat") and not g.accept_plan("xia","party_hold","守住。","模拟","chat"),"Refusal locks chat commands")

func rendezvous():
	var g=fresh()
	var f=g.s.folk.wu
	f.jobs=["seed","report","sleep"]
	f.mission="seed"
	check(g.accept_plan("wu","meet_up","一起去找霜籽？","模拟","field"),"Offer creates a detour")
	check(f.jobs.front()=="meet" and f.jobs[1]=="seed" and g.s.market.team=="","No instant enlistment or lost route")
	g=World.new(g.vault.folder)
	check(g.s.folk.wu.jobs.front()=="meet","Rendezvous survives restart")
	run_for(g,3)
	check(g.radio.active(g) and g.radio.card.get("invite",false) and g.in_reach(g.guild.actor(g.s,"wu").pos,2),"Visible invitation after arrival")
	check(g.guild.join(g,"wu") and g.s.market.team=="wu" and g.s.folk.wu.jobs.front()=="seed","Player joins an ongoing route")
	var h=fresh()
	h.s.folk.wu.jobs=["seed","report","sleep"]
	h.s.folk.wu.mission="seed"
	h.accept_plan("wu","meet_up","去找霜籽吗？","模拟","field")
	h.s.clock+=23
	h.guild.run_job(h,"wu",0.02)
	check(h.s.market.team=="" and h.s.folk.wu.jobs.front()=="seed" and not h.plan_context("wu","field").get("options",{}).has("meet_up"),"Expired detour resumes mission without invitation spam")
	var j=fresh()
	j.s.folk.wu.jobs=["seed","report","sleep"]
	j.s.folk.wu.mission="seed"
	j.guild.actor(j.s,"wu").pos=j.s.p.pos
	j.vault.folder+="/missing"
	check(not j.guild.join(j,"wu") and j.s.market.team=="" and j.radio.card.is_empty(),"No join card if disk commit fails")

func queued_cards():
	var g=fresh()
	var radio=g.radio
	radio.show(g,"shi","模拟","我会先去桥头。","交谈",9,true)
	radio.show(g,"mi","模拟","我会小心走。","谨慎行进")
	check(radio.card.id=="shi" and radio.waiting.size()==1,"Field action queued behind a direct reply")
	run_for(g,2.5)
	check(radio.card.id=="mi" and radio.card.verb=="谨慎行进" and radio.waiting.is_empty(),"Queued decision surfaces during play")
	radio.show(g,"wu","模拟","还得找霜籽。","交谈",9,true)
	radio.show(g,"mi","模拟","我回去。","折返休养")
	radio.clear()
	run_for(g,3)
	check(not radio.active(g) and radio.waiting.is_empty(),"Disconnected session drops pending cards")
	g.guild.remember(g,"shi","pair","和弥朔组队去西桥","mi")
	check("弥朔" in g.council.ground(g,"shi","talk","没结伴，独自过的西桥。"),"Partner history corrects false denial")

func _init():
	queued_cards()
	storage_test()
	conversations()
	rendezvous()
	print("PHASE22 pass=",passed," fail=",errors)
	quit(0 if not errors else 1)
