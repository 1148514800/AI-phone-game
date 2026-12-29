extends SceneTree
# Follow-up fixtures only. Deliberately stage the last 64 seconds of an event.
const Game=preload("res://expedition.gd")
var screen=""
var failures=0
func check(ok,label):
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures+=1

func _initialize(): call_deferred("run")

func run():
	var slot="user://followup510-"+Crypto.new().generate_random_bytes(8).hex_encode()
	var g=Game.new(slot)
	var s=g.s
	s.first={"active":true,"chart":true}
	s.p.pos=Vector2(39,114)
	s.x.pos=Vector2(39,113)
	s.x.hp=82
	s.joined=true
	var beast=g.by_id("gate")
	s.monsters=[beast]
	beast.warn=1.3
	beast.volley=1
	check(not g.guild.battle(g,"xia",1.0/60),"first full tell with ally")
	beast.hp-=1
	check(g.guild.battle(g,"xia",1.0/60),"ally engages after contact")
	s.first.active=false
	g.panel.connect(func(id):screen=id)
	var c=s.currents
	for k in g.currents.TYPES:
		var point=g.currents.SITES[k][2][1]
		s.p.pos=point
		c.n+=1
		c.after[k]={"strength":2,"v":0,"won":true,"serial":c.n,"audit":s.clock+64,"until":s.clock+310}
		c.book.append({"n":c.n,"k":k,"v":0,"actors":["shi"],"player":false})
		screen=""
		g.interact("audit_"+k)
		check(screen=="research59" and g.currents.lab.active==k,"on-site research opens "+k)
		for key in g.currents.lab.PAIR[k]: g.study.learn(g,"player",key)
		s.spell_cd=0
		s.energy=25
		check(not g.currents.lab.reinforce(g,k) and s.energy==25,"denied without focus "+k)
		s.energy=100
		check(g.currents.lab.reinforce(g,k) and s.energy==74 and c.after[k].strength==4,"actual cost and reinforcement "+k)
		check(not c.book.back().player and c.book.back().actors==["shi"],"no retroactive joint credit "+k)
		check(not g.currents.lab.reinforce(g,k) and c.book.back().trials.size()==1,"single receipt "+k)
		screen=""
		g.interact("audit_"+k)
		check(screen=="","finished point removed "+k)
		c.after[k].strength=2
		c.after[k].audit=s.clock
		g.interact("audit_"+k)
		check(screen=="","expired point removed "+k)
	var charger=g.make_enemy("charge",s.p.pos,false,70)
	var found=false
	for x in range(15,64):
		for y in range(75,100):
			if not g.map.open(Vector2(x,y)) or g.map.open(Vector2(x+1,y)): continue
			charger.pos=Vector2(x+.35,y)
			charger.aim=Vector2.RIGHT
			charger.rush=.5
			g.combat.hostile(g,charger,.04)
			if charger.get("stagger",0)>0:
				found=true
				break
		if found: break
	check(found and charger.rush==0 and charger.hp==70,"real terrain stops rush without free damage")
	print("FOLLOWUP failures=",failures)
	quit(int(failures>0))
