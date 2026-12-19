extends SceneTree
# The same world-space dummy on both versions isolates energy economy from boss mechanics.
const Game=preload("res://expedition.gd")

func run(policy):
	var g=Game.new("user://energy-"+Crypto.new().generate_random_bytes(10).hex_encode())
	var s=g.s
	s.monsters.clear()
	var m=g.make_enemy("range",Vector2(44,120),true,2000)
	m.cd=50
	s.monsters.append(m)
	var casts=0
	var rolls=0
	var meals=s.food
	var lowest=100
	var energy5=0
	for step in 600:
		if policy=="dodge":
			if s.dodge==0:
				g.dodge(Vector2.LEFT if rolls%2==0 else Vector2.RIGHT)
				if s.roll>0: rolls+=1
		else:
			if s.spell_cd==0 and g.spell("fire"): casts+=1
			if policy=="meal" and s.energy<24 and s.food==meals: g.eat()
		lowest=mini(lowest,roundi(s.energy))
		g.tick(.02,Vector2.ZERO,false)
		if step==249: energy5=roundi(s.energy)
	print("SAMPLE ",JSON.stringify({"policy":policy,"seconds":12,"casts":casts,"dodges":rolls,"energy_min":lowest,"energy_5":energy5,"energy_end":roundi(s.energy),"hp":s.p.hp,"meal_used":meals-s.food,"damage":2000-m.hp}))

func _init():
	for policy in ["spam","meal","dodge"]: run(policy)
	quit()
