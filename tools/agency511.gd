extends SceneTree
# Synthetic boundary checks only. Never creates a network client.
const V=preload("res://voice511.gd")
const W=preload("res://expedition.gd")
const Pool=preload("res://request_pool.gd")
var issues=[]
var count=0
func test(value,label):
	count+=1
	if not value: issues.append(label)
	print("PASS " if value else "FAIL ",label)

func _initialize(): run.call_deferred()
func run():
	var dir="user://agency511-"+Crypto.new().generate_random_bytes(8).hex_encode()
	var g=W.new(dir)
	var s=g.s
	var ai=Pool.new()
	var voices=[]
	for id in g.guild.IDS:
		var d=g.council.detail(g,id,"chat","下雾天要怎么走？")
		V.describe(g,id,d,"chat")
		test(V.VALUES[id] in d.traits and d.traits not in voices and d.traits.length()<241,"context "+id)
		voices.append(d.traits)
		test(not V.itinerary(g,id),"no private itinerary "+id)
	test(V.reason("我先不去，得看清脚下。")!="","can disagree")
	for v in ["我这就来！","先不去，答应给你两份。","不想拖，我已经到了","我不去，但我负责扛。","我不去，成交"]:
		test(V.reason(v)=="","no false promise "+v)
	var f=s.folk.shi
	var line="我不去，得看清脚下。"
	test(g.council.apply(g,"shi","decline",line,"模拟","chat"),"synthetic refusal")
	test(f.dialog.back().text==line and g.council.blocked(g,"shi"),"words bound to decision")
	test(not g.council.apply(g,"shi","meet_up","我来","模拟","chat"),"no meeting while blocked")
	test(g.vault.restore().folk.shi.dialog.back().text==line,"dissent persists")
	var a=s.folk.wu.arc
	a.state="review"
	test(not ai.reconsider(g,"wu",4),"local failure has no special paid lane")
	a.origin="云端"
	test(ai.reconsider(g,"wu",4),"unresolved cloud goal")
	ai.reviewed.wu=[s.world,a.version]
	test(not ai.reconsider(g,"wu",4),"same receipt not repeated")
	a.version+=1
	test(ai.reconsider(g,"wu",4),"new failure eligible")
	s.folk.wu.mind.cloud_errors=1
	test(not ai.reconsider(g,"wu",4),"no accelerated transport retry")
	var c=s.currents
	c.open={"phase":"scout","stage":2,"rethink":"旅人"}
	ai.priority_times=[Time.get_ticks_msec()]
	test(ai.urgent(g),"fresh refusal eligible under shared cap")
	ai.last_priority=g.currents.stamp(g)
	test(not ai.urgent(g),"no retry")
	c.open.stage+=1
	ai.priority_times.append_array([Time.get_ticks_msec(),Time.get_ticks_msec()])
	test(not ai.urgent(g),"global limit respected")
	s.saga.dialog={"a":"shi","b":"wu","offer":"rally","split":"equal"}
	var agree=g.council.parley.spoken(g,"wu","agree","我怕误了山口的风。")
	test("平分" in agree and "我怕" in agree,"nonbinding motive and authoritative terms")
	var conflict=g.council.parley.spoken(g,"wu","agree","我想先多拿两份。")
	test("平分" in conflict and "两份" not in conflict,"no invented price")
	print("AGENCY511 tests=",count," failed=",issues.size()," provider=none")
	quit(int(not issues.is_empty()))
