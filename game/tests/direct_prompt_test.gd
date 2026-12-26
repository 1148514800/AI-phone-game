extends SceneTree
# No model, HTTP connection, project saves or credentials.
const P = preload("res://direct_prompt.gd")
const Registry = preload("res://registry.gd")
var errors := 0
var total := 0

func check(ok: bool, title: String):
	total += 1
	if not ok:
		errors += 1
		print("FAIL ", title)

func context(id: String, kind: String, state: Dictionary, options: Dictionary) -> Dictionary:
	var person = Registry.PEOPLE[id]
	return {"trigger": "journey", "protocol": 2, "kind": kind, "name": person[0],
		"goal": person[2], "traits": person[3], "status": state, "memories": ["上次练习"],
		"options": options, "allowed": options.keys() + ["decline"],
		"message": "你准备去哪儿？" if kind == "chat" else ""}

func reply(ctx, proposal):
	var content = proposal if proposal is String else JSON.stringify(proposal)
	return P.parse(ctx, {"choices": [{"finish_reason": "stop",
		"message": {"content": content, "reasoning_content": "不应执行"}}]})

func _initialize():
	call_deferred("run")

func run():
	for id in Registry.IDS:
		var ctx = context(id, "chat", {"growth": {"credit": 0}, "food": 0, "stock_personal": 0,
			"inventory": {}, "checked_sites": [], "company": "同行", "last_trade": "盐"}, {"talk": "交谈"})
		var original = ctx.duplicate(true)
		var payload = P.build(ctx, "deepseek-flash")
		var data = JSON.parse_string(payload.messages[1].content)
		check(ctx == original and data.name == Registry.CAST[id] and data.traits == ctx.traits and
			data.status.has_all(["inventory", "checked_sites", "food"]) and not data.status.has("stock_personal"), "identity " + id)
		check("last_trade" in payload.messages[0].content and payload.messages[1].role == "user"
			and payload.thinking.type == "disabled" and payload.reasoning_effort == "low"
			and payload.response_format.type == "json_object" and payload.max_tokens == 240, "payload " + id)
	var event = {"trigger": "event", "allowed": ["scout", "decline"], "message": "", "protocol": 2}
	var generic = P.build(event, "test", false)
	check("夏芒" in generic.messages[0].content and not generic.has("thinking")
		and not generic.has("reasoning_effort"), "other compatible providers")
	check(reply(event, {"action": "scout", "say": "我去看看。"}).get("action") == "scout", "companion")
	var social = context("mi", "field", {"negotiation": {"leader": "shi"}}, {"counter": "改分配"})
	check("counter只改分配" in P.build(social, "test").messages[0].content, "negotiation")
	check(reply(social, {"action":"counter","say":"我想多分一份。"}).get("action") == "counter", "counter")
	var review = context("tao", "field", {"horizon": {"money": 2}}, {"career_trade": "商贸"})
	check("长期方向" in P.build(review, "test").messages[0].content, "career")
	var offer = context("wan", "field", {"shore": true, "同伴提议": "yan", "关系": {"yan": -1}}, {"reserve": "考虑"})
	var terms = JSON.parse_string(P.build(offer, "test").messages[1].content).status["邀约条件"]
	check(terms["邀请者"] == Registry.CAST.yan and terms["对邀请者的实际信任(-9至9)"] == -1, "shore offer")
	chat_cases()
	plan_cases()
	print("direct_prompt_test checks=", total, " failures=", errors)
	quit(1 if errors else 0)

func chat_cases():
	var scene = {"个人线索": ["亲见蓝沙脚印", "与旅人共研浮灯归巢"], "刚说过": ["我去渡口。"]}
	var ctx = context("xiu", "chat", {"shore": true, "同行现场": scene, "与旅人结伴": true,
		"同行目的地": "铃林", "任务": "晒盐", "route": "港口"}, {"talk": "交谈"})
	ctx.memories.append("旅人答应一同查访海湾")
	var data = JSON.parse_string(P.build(ctx, "test").messages[1].content)
	check(data.goal == "铃林" and data.memories == ["上次练习"] and not data.status.has("route")
		and data.status["长期愿望"] == ctx.goal and ctx.memories.size() == 2, "current itinerary")
	for line in ["蓝沙脚印不指向盐封织谱。", "蓝沙脚印通向浮灯归巢。", "你已经拿到干粮了吗？"]:
		var p = {"action": "talk", "say": line}
		check(reply(ctx, p) == p, "valid speech")
	for line in ["蓝沙脚印指向盐封织谱。", "我从未见过蓝沙脚印。", "浮灯归巢，我们没研究过。",
		"我，去渡口！", "已经拿到干粮了？", "已　经拿到干粮。", "获得了２份干粮", "我去\n看看", "看<b>", "测试sK-", "hello"]:
		check(reply(ctx, {"action":"talk", "say":line}).get("code") == "model_text", "invalid speech")
	for broken in [{}, {"error": {}}, {"choices": []}, {"choices": [null]}, {"choices": [{"finish_reason":"stop","message":null}]}]:
		check(P.parse(ctx, broken) == {"code":"model_format"}, "malformed response")
	for finish in [null, 1, [], {}, true, "tool_calls"]:
		check(P.parse(ctx, {"choices":[{"finish_reason": finish}]}) == {"code":"model_format"}, "invalid finish")
	check(P.parse(ctx, {"choices":[{"finish_reason":"length"}]}) == {"code":"model_truncated"}, "truncation")
	check(reply(ctx, {"action":"mint","say":"好啊"}).get("code") == "model_action", "unavailable")
	for bad in [null, {}, "[]", "text", '{"action":"talk","say":"走吧",}', r'{"action":"talk","say":"走吧\u0000"}',
			'{"action":"talk","say":"走吧","extra":"多余"}', '{"action":"talk","say":"走吧","say":"重复"}',
			'{"action":"talk","say":"走吧","s\\u0061y":"重复"}', '{"action":"talk","say":"说\\n话"}{}']:
		check(reply(ctx, bad) == {"code":"model_format"}, "strict JSON")

func plan_cases():
	var state = {"agent53": true, "shore": true, "tools": {"salt":"采盐","sell":"售盐"}, "利弊评分": 3}
	var ctx = context("lian", "field", state, {"compose":"自主规划"})
	var simple = {"goal":"攒一盐贝", "steps":["salt","sell"]}
	check(reply(ctx, simple) == {"action":"compose","say":simple.goal,"steps":simple.steps}, "program")
	check(reply(ctx, {"goal":"先缓一缓","steps":[]}).get("action") == "decline", "empty program")
	for bad in [["salt","salt"],["mint"],[null],["salt","sell","a","b","c","d"]]:
		check(reply(ctx, {"goal":"攒一盐贝","steps":bad}).has("code"), "illegal step")
	state.merge({"agent54":true, "stage":{"state":""}, "metrics":{"cash":"收入","survey":"观察"},
		"caps":{"cash":1}})
	var data = JSON.parse_string(P.build(ctx, "test").messages[1].content)["现况"]
	check(data["能直接促成各项成果的工具"].cash == ["sell"] and data["本轮允许的decision"] == ["start"]
		and not data.metrics.has("survey") and state.metrics.has("survey"), "scope of goals")
	var goal = simple.merged({"decision":"start", "amount":1, "metric":"cash", "reason":"留钱过夜"})
	var result = reply(ctx, goal)
	check(result.get("contract", {}).get("amount") == 1 and result.get("steps") == simple.steps, "goal")
	for change in [{"decision":"revise"}, {"amount":2}, {"amount":"1"}, {"goal":"赚取铜钱"}, {"reason":"任务完成"}]:
		check(reply(ctx, goal.merged(change, true)).has("code"), "invalid goal")
	check(reply(ctx, JSON.stringify(goal).replace('"amount":1', '"amount":1.0')).has("code"), "strict integer")
	state.stage = {"state":"review", "amount":1, "metric":"cash", "previous":"salt,sell", "advanced":false}
	goal.decision = "continue"
	check(reply(ctx, goal).has("code"), "no replay of failed route")
	goal.decision = "pause"
	goal.steps = []
	check(reply(ctx, goal).get("contract", {}).get("decision") == "pause", "paused goal")
