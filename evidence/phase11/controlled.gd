extends SceneTree
const Game=preload("res://expedition.gd")
func _init():
	var g=Game.new("user://benchmark-"+str(Time.get_ticks_usec()))
	var initial=g.s.duplicate(true)
	# Replay an unmoving player, same clear path, one enemy, no ally.
	for key in ["boar","thorn","king","fire","frozen","timed_roll"]:
		g.s=initial.duplicate(true)
		var s=g.s
		for m in s.monsters: m.hp=0
		var a=s.monsters[0]
		s.p.pos=Vector2(37,120)
		a.pos=Vector2(41,120)
		a.home=a.pos
		a.thorn=(key=="thorn")
		a.elite=(key in ["king","timed_roll"])
		a.max_hp=145 if a.elite else 70
		a.hp=a.max_hp
		var bolts=0
		var peak=0
		for i in 220:
			if i==0 and key=="fire" and g.has_method("spell"): g.call("spell","fire")
			if i==0 and key=="frozen": g.cast(false)
			if i==22 and key=="frozen": g.cast(true)
			if i==40 and key=="timed_roll": g.dodge(Vector2.UP)
			g.tick(0.02,Vector2.ZERO,false)
			peak=maxi(peak,s.shots.size())
		print(key," 4.4s enemy_hp=",a.hp," player_hp=",s.p.hp," high_water_arrows=",peak)
	print("end")
	quit()
