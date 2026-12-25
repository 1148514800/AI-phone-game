extends "res://tests/play55.gd"
# Input pilot. Reads the scene and passable grid, presses visible controls only.
# Route tokens are goals, not a recorded solution. No action or state setters.
const HOME=" well desk:forge echo_lamp:song_lamp "
const VALLEY=" !rill storm pipe relic_rill relic_rill relic_rill relic_rill echo_mirror:song_mirror echo_mirror:song_mirror cache wind spring valve:handle sign2 note camp berry leak garden_shop:garden_craft vent frost:take garden_bed:garden_collect plume view garden_nut:garden_fix garden_gate:garden_split garden_bed:garden_collect garden_roof:garden_read camp spring well desk:joint desk:learn_ice "
const LAND=" far_post far_caravan far_pier far_hall:take_pump far_inn:far_rest far_smith:buy_guard far_tutor far_gate far_campfire:far_rest talk !chime relic_chime far_reed echo_tree:song_tree relic_chime far_hive far_mill:flow_wood relic_chime relic_chime far_pond talk far_glade far_steps far_mouth far_rift far_west:far_tune far_east:far_tune far_west:far_tune echo_choir:song_choir far_bell:far_ring far_vault far_campfire:far_rest far_hall:far_pay far_inn:far_rest far_smith:make_blade "
const ISLES=" sea_loom:sea_begin sea_pool:sea_salt sea_loom:sea_learn sea_first:sea_cast sea_second:sea_cast sea_sail:sea_school sea_loom:sea_award sea_well:sea_eat !foam relic_foam sea_cache:sea_read relic_foam relic_foam relic_foam sea_pool:sea_mail sea_port:sea_board "
var route=[]
var goal=""
var since=0
var retry=0
var walking=0
var fighting=0
var tabs=0
var delay=0
var target=""
var turns=0
var last_pos=Vector2.ZERO
var moves=0.0
var using=""
var planned=""
var stuck=0
var choose=""
var attempts=0
var awaiting={}

func buttons():
	return app.hud.hits.map(func(r):return r[1])

func tap(k,seconds=.42):
	if k not in buttons(): return [.2]
	return [seconds,k]

func advance():
	if goal!="": print("route ",frames," end=",goal," at=",app.g.s.p.pos," team=",app.g.party.id(app.g)," elapsed=",(frames-since)/30)
	if not route:
		route=Array(("desk:bounty hunt desk:bounty well meet sea_ship:sea_board sea_well:sea_eat sea_pool:sea_salt sea_trade:sea_sell far_hall:take_bell far_mill far_pond far_rift far_bell:far_ring far_hall:far_pay far_inn:far_rest well garden_gate garden_bed garden_roof garden_shop garden_nut frost view desk:rest").split(" ",false))
	goal=route.pop_front()
	since=frames
	retry=0
	attempts=0
	using=""
	stuck=0
	planned=goal.get_slice(":",1)
	print("aim56 ",frames," ",goal)

func panel_input(g,s):
	var page=app.page
	var b=buttons()
	var k=""
	var act={"title":"intro","pause":"close","overture":"turn","first_letter":"first_accept","first_rope":"first_kit","first_sign":"first_read","first_pipe":"first_copy","first_listen":"first_copy","first_back":"first_paid","first_end":"close","map":"close","invite":"join"}
	if goal=="talk" and page=="exchange":
		k="ask" if "ask" in b else "follow_up"
		advance()
	elif goal=="talk" and page=="team": k="chat"
	elif goal=="talk" and page.begins_with("folk_"): k="exchange"
	elif page=="garden_split" and "garden_confirm" in b: k="garden_confirm"
	elif page in act: k=act[page]
	elif page=="trails56":
		k="track56_"+goal.trim_prefix("!")
		advance()
	elif page.begins_with("relic_"):
		var key=page.trim_prefix("relic_")
		var t=s.wild.trails[key]
		var dial=["west","east","mid"][t.dial]
		for op in ["trace","water","ice",dial,"help","gale","fire","lift","tide","light","share","archive"]:
			if "wild56_"+op in b:
				k="wild56_"+op
				break
		if k=="": k="close"
		# A tap can be rejected during recovery. Inspect the next live frame
		# before consuming a waypoint, including the final reward.
		if k.begins_with("wild56_"): awaiting={"key":key,"step":t.step}
	elif page.begins_with("sea_talk"):
		k="sea_yes"+page.right(1)
		if k not in b: k="folk_"+s.sea.crew[int(page.right(1))]
	elif page.begins_with("folk_"):
		for op in ["accept_meet","escort","invite"]:
			if op in b:
				k=op
				break
		if k!="invite": advance()
	elif planned!="" and planned in b:
		k=planned
		advance()
	else:
		if page=="desk" and "station" in b: k="station"
		elif page=="end" and "learn_ice" in b: k="learn_ice"
		elif page=="valve" and "turn" in b: k="turn"
		else: k="close"
		if using!="" and goal!="lesson": advance()
	if k not in b: k="close"
	print("panel56 ",frames," ",page," ",k," ",b)
	if k in ["handle","garden_fix"]: return tap(k,4.3)
	return tap(k,5.8 if page in ["title","overture"] else 2.6 if page.begins_with("first_") else 1.6)

func walk(g,at,fast=false,button=""):
	var p=g.s.p.pos
	var v=p.direction_to(at)
	if not g.clear(p,at):
		var nav=g.map.nav.get_id_path(Vector2i(p.round()),Vector2i(at.round()))
		if nav.size()>1:
			for n in range(mini(6,nav.size()-1),0,-1):
				var step=Vector2(nav[n])
				if g.clear(p,step):
					v=p.direction_to(step)
					break
	if stuck>8:
		v=v.rotated(1.2 if stuck%10<5 else -.9)
		if stuck>24: stuck=0
	var strength=61 if fast else 31+6*sin(frames*.006)
	var row=[.23,153,567,v.x*strength,v.y*strength]
	for hit in app.hud.hits:
		if hit[1]==button: row.append_array([hit[0].get_center().x,hit[0].get_center().y])
	return row

func fight(g,m):
	var s=g.s
	fighting+=1
	var d=m.pos.distance_to(s.p.pos)
	var dir=m.pos.direction_to(s.p.pos)
	if dir==Vector2.ZERO: dir=Vector2.RIGHT
	var close=m.get("pulse",0)>.25 and m.wild=="chime"
	if m.get("pulse",0)>.15 and not close or m.warn>0 and m.warn<.52:
		var v=dir if m.get("pulse",0)>0 else m.aim.orthogonal()
		return walk(g,s.p.pos+v*2,true,"dash" if s.dodge<=0 and s.energy>18 else "")
	if "sea_cast" in buttons() and s.sea.tide<=s.clock and d<5 and s.energy>21 and m.wet<=0: return tap("sea_cast")
	if s.spell_cd<=0 and s.p.cast<=0 and s.energy>=27 and not close:
		for key in (["bolt","fire","gale"] if m.wet>0 else ["gale","fire","bolt"] if fighting%4==0 else ["fire","bolt","gale"]):
			if key in buttons() and s.energy>=g.combat.cost(g,key): return tap(key)
	if d>1.5: return walk(g,m.pos,true,"attack" if d<2.6 else "")
	return tap("attack",.5)

func drive():
	var g=app.g
	var s=g.s
	var p=s.p.pos
	if awaiting:
		var changed=s.wild.trails[awaiting.key].step>awaiting.step
		awaiting={}
		if changed and goal.begins_with("relic_"): advance()
	if goal=="":
		route=Array((("lesson meet"+HOME+VALLEY+LAND+" sea_trade sea_port:sea_board sea_ship:sea_board "+ISLES) if OS.get_cmdline_user_args()[0]=="fresh" else ("meet sea_cache:sea_read talk !foam relic_foam relic_foam relic_foam relic_foam talk sea_well:sea_eat sea_first:sea_cast sea_second:sea_cast sea_sail:sea_school sea_loom:sea_award sea_pool:sea_mail sea_port:sea_board "+HOME+LAND+" well "+VALLEY)).split(" ",false))
		advance()
	if app.page!="":
		tabs+=1
		if choose!=app.page:
			choose=app.page
			return [3.6 if app.page!="map" else 2.4]
		return panel_input(g,s)
	choose=""
	var moved=p.distance_to(last_pos)
	if moved<5: moves+=moved
	if moved<.035: stuck+=1
	else: stuck=0
	last_pos=p
	var b=buttons()
	if s.p.hp<62 and s.food>0 and s.meal_cd<=0: return tap("eat")
	if frames-since>30*(240 if goal=="lesson" else 95) or (stuck>45 and goal!="lesson"):
		print("TIMEOUT56 ",goal," ",p," ",app.shown_site)
		advance()
	if goal=="lesson" and not app.opening.active(g):
		advance()
	var lesson=app.opening.step(g) if app.opening.active(g) else []
	var m=g.enemy(p,7.2)
	if m!=null and (not lesson or lesson[5]>=3): return fight(g,m)
	if not lesson and s.p.hp<90 and s.food>3 and s.meal_cd<=0: return tap("eat")
	if not lesson and app.shown_site in s.loot: return tap("use",.7)
	if goal.begins_with("!"): return tap("trails56")
	var key=goal.get_slice(":",0)
	var at=p
	if lesson:
		at=lesson[1]
		key=lesson[4]
		var input=lesson[3]
		if input=="dash": return walk(g,p+Vector2.LEFT,true,"dash")
		if input=="map": return tap("map")
		if input=="attack" and p.distance_to(at)<1.8: return tap("attack")
		if input in ["water","ice"] and input in b and s.p.cast<=0 and g.ford_index()>=0: return tap(input,.67)
	elif key=="talk":
		if "team" in b and g.party.id(g)!="": return tap("team")
		advance()
		return [.3]
	elif key=="meet":
		if g.party.id(g)!="":
			advance()
			return [1]
		if p.x>131:
			for i in 4:
				if g.Agent.invitation(g,s.sea.crew[i]): target="sea_talk"+str(i)
			if not target.begins_with("sea_talk"): target="sea_talk0"
			key=target
			at=g.guild.actor(s,s.sea.crew[int(key.right(1))]).pos
		else:
			key="xia"
			at=s.x.pos
			for item in g.nearby():
				if item[0].begins_with("folk_") and g.guild.can_join(g,item[0].substr(5)):
					key=item[0]
					at=item[2]
					break
	elif key.begins_with("relic_"):
		var k=key.substr(6)
		var t=s.wild.trails[k]
		if t.step==5:
			advance()
			return [.3]
		at=g.wild.aim(g,k)[1]
	elif key.begins_with("sea_"): at=g.sea.Coast.at(key.substr(4))
	elif key.begins_with("far_"): at=g.reach.SITES[key.substr(4)][0]
	elif key.begins_with("echo_"): at=g.echo.pos[key.substr(5)]
	elif key=="hunt":
		if s.hunt_state!="active":
			advance()
			return [.3]
		at=g.by_id(s.hunt_target).pos
	else: at=g.Valley.POINTS[key][0]
	if key=="vent" and g.in_reach(at,3.2):
		if s.get("vent_time",0)>0 or "ice" not in b and "water" not in b:
			advance()
			return [.2]
		return tap("ice" if "ice" in b else "water",.56)
	if app.shown_site==key and key!="":
		if planned=="sea_cast":
			if s.sea.tide>s.clock and "sea_cast" in b: return [.35]
			advance()
			return tap("sea_cast",.7)
		if using==key and not lesson and not key.begins_with("relic_"):
			advance()
			return [.2]
		using=key
		return tap("use",.65)
	if key!="" and "cycle" in b and g.nearby().any(func(x):return x[0]==key): return tap("cycle",.3)
	if g.in_reach(at,1.0) and not lesson:
		if key.begins_with("relic_") and s.wild.trails[key.substr(6)].step==3: return [.3]
		advance()
		return [.3]
	if s.p.pos.distance_to(at)>29 and frames-since>70 and retry==0:
		retry=1
		if "map" in b: return tap("map",.3)
	walking+=1
	return walk(g,at,not lesson and (s.sea.stage==4 or s.get("vent_time",0)>0) or lesson and (lesson[3]=="" or lesson[5]==5))

func read_input():
	super.read_input()
	if FileAccess.file_exists(out+"/route.txt"):
		route=Array(FileAccess.get_file_as_string(out+"/route.txt").strip_edges().split(" ",false))
		DirAccess.remove_absolute(out+"/route.txt")
		advance()
	if frames%900==0: print("stats56 ",frames," walks=",walking," fights=",fighting," menus=",tabs," dist=",moves," goal=",goal," trails=",app.g.s.wild," done=",app.g.s.done.keys())
	if frames>=until and not queue: queue.append(drive())
