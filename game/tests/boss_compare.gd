extends SceneTree
# Same input policy and enemy anchors across releases. No inventory change
# or damage outside the game API after creating each isolated encounter.
const Game=preload("res://expedition.gd")
var nonce=Crypto.new().generate_random_bytes(6).hex_encode()

func trial(id,style,offset):
	var g=Game.new("user://bosscompare-"+nonce+id+style+str(offset))
	var s=g.s
	if style=="ally":
		s.p.pos=g.CAMP
		g.meet(true,35)
	var m=g.by_id(id)
	for other in s.monsters:
		if other.id!=id: other.hp=0
	s.p.pos=g.map.safe(m.pos+Vector2(offset,3.0))
	if s.joined: s.x.pos=g.map.safe(s.p.pos+Vector2(-1,0))
	s.skills=["fire","bolt","gale"]
	s.in_field=true
	var start=s.p.pos
	var spent=0
	var costs=0
	var lost=false
	var hits=0
	var dodges=0
	var old_hp=s.p.hp
	var phase=false
	var phase_at=-1.0
	var waves=0
	var volleys=0
	var broken=0
	var previous_open=false
	var previous_wave=false
	var previous_volley=false
	for i in 2500:
		var dir=g.map.step_to(s.p.pos,m.pos)
		var danger=m.warn>0 or m.get("root_warn",0)>0 or m.get("roar",0)>0 or m.get("stomp",0)>0
		if style=="react":
			var dist=s.p.pos.distance_to(m.pos)
			var out=m.pos.direction_to(s.p.pos)
			if out.is_zero_approx(): out=Vector2.DOWN
			if m.get("roar",0)>0 or m.get("stomp",0)>0:
				dir=out if dist<3.6 else Vector2.ZERO
			elif m.get("root_warn",0)>0 and s.p.pos.distance_to(m.patch)<2.4:
				dir=out
			elif m.warn>0 and m.warn<0.45:
				dir=m.aim.orthogonal()
				if not g.clear(s.p.pos,s.p.pos+dir*2.3): dir=-dir
			if m.get("echo",0)>0 and not m.thorn: dir=-out
			if ((m.warn>0 and m.warn<0.24) or (m.get("roar",0)>0 and m.roar<0.25 and dist<3.0)) and s.dodge<=0 and s.energy>=20:
				dodges+=1
				g.dodge(dir)
			if s.p.cast<=0 and s.spell_cd<=0 and s.energy>=50 and not m.thorn and m.wet==0 and m.hp>50 and m.warn>0:
				g.cast(false)
		if s.spell_cd<=0 and s.energy>=26 and style!="sword":
			var attack="fire"
			if style=="react" and not m.thorn:
				if m.wet>0: attack="bolt"
				elif m.get("opening",0)>0: attack="gale"
				else: attack=""
			if attack!="" and g.spell(attack): costs+=1
		g.tick(0.02,dir,true)
		spent+=1
		if not phase and m.hp*2<=m.max_hp:
			phase=true
			phase_at=spent*0.02
		if not previous_open and g.combat.boss.open(m): broken+=1
		previous_open=g.combat.boss.open(m)
		if not previous_wave and m.get("echo",0)>0: waves+=1
		previous_wave=m.get("echo",0)>0
		if not previous_volley and m.warn>0: volleys+=1
		previous_volley=m.warn>0
		if s.p.hp<old_hp: hits+=1
		old_hp=s.p.hp
		if s.p.pos.distance_to(start)>25: lost=true; break
		if m.hp<=0: break
	print("SIM ",JSON.stringify({"boss":id,"max_hp":m.max_hp,"offset":offset,"style":style,"cleared":m.hp==0,"seconds":spent*0.02,"lost":lost,"hp":s.p.hp,"ally_hp":s.x.hp if s.joined else 0,"boss_hp":m.hp,"casts":costs,"hits":hits,"dodges":dodges,"energy":roundi(s.energy),"phase2":phase,"phase_s":phase_at,"attacks":volleys,"echo":waves,"openings":broken}))

func _init():
	for id in ["watcher","briar"]:
		for style in ["sword","burn","react","ally"]:
			for offset in [-1,0,1]: trial(id,style,offset)
	quit()
