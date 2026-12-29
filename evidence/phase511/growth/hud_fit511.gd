extends SceneTree
# Offline, constructed but valid investigation. Run --headless on an imported
# copy. The dialog and button draw code are the actual game's. Instrument only
# text calls, font bounds and hit targets. No screenshot, pointer or OS input.
const W=preload("res://expedition.gd")
var failures=[]
var count=0

class HudCapture extends "res://hud.gd":
	var words=[]
	var labels=[]
	var last_bottom=0.0
	var overflows=[]
	var ready_to_read=false
	var full=""
	var used=0
	var measured=0.0
	var clipped=false
	func measure(word,n):
		var width=super.measure(word,n)
		if word==full:
			used=n
			measured=width
		elif word.ends_with("…"):
			clipped=true
		return width
	func text(at,word,n=22,c=PAPER,centered=false,shadow=false,limit=0):
		full=word
		used=n
		measured=0.0
		clipped=false
		super.text(at,word,n,c,centered,shadow,limit)
		if n!=23: return
		if clipped or measured<=0 or measured>limit: overflows.append([word,used,measured,limit])
		if centered: labels.append(word)
		else:
			words.append([at.y,word])
			last_bottom=maxf(last_bottom,roundf(at.y+used*.36)+font.get_descent(used))
	func _draw():
		center=size/2
		s=g.s
		p=s.p.pos
		time=s.clock
		hits.clear()
		labels.clear()
		words.clear()
		overflows.clear()
		last_bottom=0.0
		dialog()
		ready_to_read=true

func _initialize(): call_deferred("run")

func setup_case():
	var g=W.new("")
	var s=g.s
	s.clock=402.0
	s.p.pos=Vector2(33,90)
	s.joined=true
	s.x.pos=s.p.pos+Vector2.LEFT*.6
	s.currents.n=1
	s.folk.shi.jobs=[]
	s.market.patch=2
	s.market.herbs=1
	s.currents.open={"k":"dew","v":1,"load511":1,"cause":"药圃缺水","born":380.0,"end":630.0,"stage":0,"due":412.0,
		"crew":["shi"],"lead":"shi","steps":{"shi":{"leg":2,"work":0.0,"stall":0.0}},"phase":"offer","scan":true,"signed":false,
		"miss":[],"try":0,"way":"","source":"","said":"","share":false,"read":false,"tactic":"trace","clue":0}
	return g

func run():
	for width in [960,1280,1600]:
		for gear in [false,true]:
			for line in ["","来一起查渠吗？"]:
				var g=setup_case()
				if gear: g.study.equip(g,"player","guard")
				g.s.currents.open.said=line
				var view=HudCapture.new()
				view.setup({"g":g,"page":"current58"})
				view.size=Vector2(width,720)
				root.add_child(view)
				for i in 4:
					await process_frame
					if view.ready_to_read: break
				if not view.ready_to_read:
					print("FAIL no draw callback")
					quit(2)
					return
				var expected=g.currents.UI.copy(g)
				var ids=expected[2].map(func(a):return a[1])
				var hit_ids=[]
				var rows={}
				var top=INF
				var misses=[]
				var actions=view.hits.filter(func(h):return h[1]!="close")
				for h in actions:
					var r=h[0]
					top=minf(top,r.position.y)
					rows[r.position.y]=rows.get(r.position.y,0)+1
					hit_ids.append(h[1])
					var at=r.get_center()
					var targets=view.hits.filter(func(q):return q[0].has_point(at))
					if targets.size()!=1 or targets[0][1]!=h[1] or not Rect2(Vector2.ZERO,view.size).encloses(r): misses.append(h[1])
					if view.hits.any(func(q):return h[1]!=q[1] and r.intersects(q[0])): misses.append(h[1])
				var n=expected[1].size()
				var gap=top-view.last_bottom
				var advance=view.words[1][0]-view.words[0][0]
				var correct=g.currents.valid(g.s) and n==(6 if line=="" else 7) and ids.size()==(7 if gear else 6)
				var expected_ids=["cur58_yes","cur58_no","cur58_pair","cur58_spell","cur58_0","cur58_1"]
				if gear: expected_ids.insert(4,"cur58_gear")
				correct=correct and ids==expected_ids and ids==hit_ids and view.labels==expected[2].map(func(a):return a[0])
				correct=correct and view.words.map(func(q):return q[1])==expected[1]
				correct=correct and rows.values()==([4,3] if gear else [3,3]) and advance==(37 if n==7 else 43)
				correct=correct and gap>0 and not misses and not view.overflows
				count+=1
				if not correct: failures.append(count)
				print("CASE ",JSON.stringify({"case":count,"width":width,"height":720,"valid":g.currents.valid(g.s),"actions":hit_ids,"rows":rows.values(),
					"lines":n,"advance":advance,"last_text_bottom":view.last_bottom,"button_top":top,"gap":gap,"misses":misses,"clipped":view.overflows,"pass":correct}))
				view.queue_free()
	print("RESULT ",JSON.stringify({"count":count,"failed":failures}))
	quit(int(not failures.is_empty()))
