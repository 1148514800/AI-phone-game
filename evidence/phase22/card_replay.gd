extends SceneTree
# UI-only regression. Feed the original response timings into the unmodified
# exported card system. This makes no model calls and performs no world actions.
func _init():
	var g=preload("res://expedition.gd").new("user://card-replay-"+Crypto.new().generate_random_bytes(9).hex_encode())
	var events=JSON.parse_string(FileAccess.get_file_as_string("res://events.json"))
	var shown={}
	var expected=0
	for e in events:
		while g.s.clock<e.game_s:
			g.s.clock=minf(e.game_s,g.s.clock+0.05)
			if g.radio.has_method("tick"): g.radio.tick(g)
			if g.radio.active(g): shown[g.radio.card.line]=true
		if e.kind=="player_question":
			g.radio.card.clear()
		elif e.kind=="accepted":
			expected+=1
			g.radio.show(g,e.actor,"模拟",e.say,e.choice,9.0 if e.mode=="chat" else 6.2,e.mode=="chat")
			if g.radio.active(g): shown[g.radio.card.line]=true
	print("Visible messages at original timings ",shown.size(),"/",expected)
	for e in events:
		if e.kind=="accepted" and not shown.has(e.say): print("Hidden ",e.actor," ",e.game_s," ",e.choice)
	quit(0 if expected>0 and expected==shown.size() else 1)
