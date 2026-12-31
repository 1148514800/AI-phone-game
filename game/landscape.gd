extends Node2D
const Valley=preload("res://valley.gd")
const TEX={
"House":preload("res://tiles/TilesetHouse.png"),"Nature":preload("res://tiles/TilesetNature.png"),
"Element":preload("res://tiles/TilesetElement.png"),"Pipes":preload("res://tiles/Pipes.png"),
"Floor":preload("res://tiles/TilesetFloor.png"),"Water":preload("res://tiles/TilesetWater.png"),
"mi":preload("res://actors/mi.png"),"wu":preload("res://actors/wu.png"),
"tao":preload("res://actors/tao.png"),"shi":preload("res://actors/shi.png")}
var g
var map
var camera
var bounds
var freight_badge=Vector2.ZERO
var ground=TileMapLayer.new()
var details=TileMapLayer.new()
var scenery_rows={}
var font:Font
var t=0.0
var low=false
var terrain=preload("res://daylight_art.gd").new()
var spell_art=preload("res://spell_art.gd").new()
var east=preload("res://reach_art.gd").new()
const Traveler=preload("res://traveler512.gd")
const Moon=preload("res://echo_art.gd")
const CHEST=preload("res://tiles/Chest.png")
const GOLD=Color("ffdc81")
const INK=Color("142934")

func setup(world,face):
	g=world
	east.land=self
	map=g.map
	var canopy=preload("res://canopy_art.gd").new()
	canopy.bake(self)
	for prop in map.props:
		var row=int(prop[0].y)
		if not scenery_rows.has(row): scenery_rows[row]=[]
		scenery_rows[row].append(canopy.prop(self,prop))
	font=face
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	var tiles=TileSet.new()
	tiles.tile_size=Vector2i(16,16)
	# Register only the atlas cells actually placed in a TileMapLayer.
	# Large scenery and chests are drawn from texture regions separately.
	for spec in [["Nature",2,Rect2i(0,10,10,3)],["House",3,Rect2i(10,16,3,1)]]:
		var src=TileSetAtlasSource.new()
		src.texture=TEX[spec[0]]
		src.texture_region_size=Vector2i(16,16)
		tiles.add_source(src,spec[1])
		var region=spec[2]
		for y in range(region.position.y,region.end.y):
			for x in range(region.position.x,region.end.x): src.create_tile(Vector2i(x,y))
	terrain.install(self,tiles)
	for layer in [ground,details]:
		layer.tile_set=tiles
		# Fit the visible 27x15 cells more closely without multiplying batches.
		layer.rendering_quadrant_size=8
		layer.position=Vector2(-8,-8)
		layer.z_index=-2 if layer==ground else -1
		add_child(layer)
	var rng=RandomNumberGenerator.new()
	rng.seed=4311
	for y in range(-11,145):
		for x in range(-22,102):
			var q=Vector2i(x,y)
			var snow=y<29+sin(x*0.3)*2
			var r=rng.randf()
			# Advance the old detail stream for exactly the same cells. Its
			# original off-map fringe has been replaced by the east.
			var flower=-1
			if r<0.15 and x>=45 and map.legacy_detail.has(q):
				flower=rng.randi_range(0,5)
			if x>=Valley.SIZE.x: continue
			terrain.west(self,q,snow)
			if map.water.has(q):
				if map.bridges.has(q):
					var u=10 if not map.bridges.has(q+Vector2i.LEFT) else (12 if not map.bridges.has(q+Vector2i.RIGHT) else 11)
					details.set_cell(q,3,Vector2i(u,16))
				elif r<0.10 and map.water.has(q+Vector2i.UP) and map.water.has(q+Vector2i.DOWN) and not map.spans.has(q):
					ground.set_cell(q,terrain.index,Vector2i(rng.randi_range(2,4),terrain.LILY))
			elif not map.roads.has(q):
				if r<0.15 and not map.grove.has(q) and (x<45 or flower>=0):
					var v=[Vector2i(4,11),Vector2i(1,11),Vector2i(0,11),Vector2i(5,11),Vector2i(2,11),Vector2i(1,10)]
					if x<45: flower=rng.randi_range(0,5)
					details.set_cell(q,2,Vector2i(flower+4,12) if snow else v[flower])
	preload("res://reach_tiles.gd").new().install(self,tiles)
	terrain.coast(self)
	update_camera()

func edge(q,data):
	var u=0 if not data.has(q+Vector2i.LEFT) else (2 if not data.has(q+Vector2i.RIGHT) else 1)
	var v=0 if not data.has(q+Vector2i.UP) else (2 if not data.has(q+Vector2i.DOWN) else 1)
	return Vector2i(u,v)

func update_camera(shot=null,elapsed=0.0):
	var size=get_viewport_rect().size
	# Assigning even an identical transform dirties the entire CanvasItem
	# subtree. Compare the actual rounded screen offset, not the actor state.
	if scale!=Vector2(3,3): scale=Vector2(3,3)
	camera=g.s.p.pos if g.guild.watch=="" else g.guild.actor(g.s,g.guild.watch).pos
	if shot!=null: camera=shot
	var offset=(size*0.5-camera*48).round()
	if position!=offset: position=offset
	bounds=Rect2(camera-size/96,size/48).grow(5)
	t=g.s.clock+elapsed
	queue_redraw()

func mark(pt,c):
	var p=pt.round()
	draw_texture_rect_region(east.atlas.texture,Rect2(p-Vector2(3,4),Vector2(7,9)),east.tiles.pin,INK)
	draw_texture_rect_region(east.atlas.texture,Rect2(p-Vector2(2,3),Vector2(5,7)),east.tiles.pin,c)

func scenery(s):
	var visible_pixels=Rect2(bounds.position*16,bounds.size*16).grow(-78)
	for row in range(floori(bounds.position.y),ceili(bounds.end.y)):
		if scenery_rows.has(row): scenery_row(scenery_rows[row],s,visible_pixels)

func _draw():
	if g==null: return
	low=Engine.get_meta("mt_low",false)
	terrain.glints(self)
	var s=g.s
	var story=s.get("saga",{})
	var team=story.get("team",{})
	var event=story.get("event",{})
	for q in map.spans:
		if not bounds.has_point(q): continue
		var i=map.spans[q]
		var r=Rect2(Vector2(q)*16-Vector2(8,8),Vector2(16,16))
		if i==3:
			if s.done.has("valve"):
				draw_texture_rect_region(TEX.House,r,Rect2((q.x-53+10)*16,256,16,16))
			else:
				draw_texture_rect_region(TEX.Pipes,r,Rect2(80,16,16,16))
		elif s.ice.has(i):
			draw_rect(r,Color("8ae3fa"))
			draw_texture_rect_region(TEX.Water,r,Rect2(224,16,16,16))
			draw_line(r.position+Vector2(3,9),r.position+Vector2(10,2),Color.WHITE,1)
			if s.ice[i]<3 and sin(t*12)>0: draw_rect(r,Color("f8a66399"))
		else:
			draw_rect(r,Color("388ab8ac") if s.trough.has(i) else Color("317f958c"))
			for j in 3:
				var z=r.position+Vector2(0,2+5*j)
				draw_line(z,z+Vector2(16,0),Color("bdf7fb") if s.trough.has(i) else Color("83cad7"),1.0)
			if int(q.x)==int(Valley.FORDS[i].x):
				var mid=r.get_center()
				var tip=mid+Vector2(0,3 if s.p.pos.y<Valley.FORDS[i].y else -3)
				draw_line(mid-Vector2(3,0),tip,Color.WHITE,1)
				draw_line(tip,mid+Vector2(3,0),Color.WHITE,1)
	scenery(s)
	east.paint(self)
	preload("res://sea_art.gd").paint(self)
	preload("res://sunlit511.gd").paint(self)
	east.titles()
	g.chapter.paint(self)
	garden_items(s)
	Moon.sites(self)
	# The restored branch feeds a spout at the well, not a bar over the desk.
	if s.done.has("valve") and bounds.has_point(Valley.POINTS.well[0]):
		var lip=Valley.POINTS.well[0]*16+Vector2(5,0)
		for j in 3:
			var drip=fposmod(t*8+j*2.5,8)
			draw_rect(Rect2(lip+Vector2(j,roundf(drip)),Vector2(2,2)),Color("9adfeb",.89-drip*.08))
	for key in Valley.POINTS:
		var p=Valley.POINTS[key][0]
		if not bounds.has_point(p): continue
		var done=s.done.has(key) or (key=="frost" and s.sample)
		if key in Valley.CHESTS:
			var tint={"storm":Color("ffed82"),"wind":Color("87ffbf"),"plume":Color("baefff")}[key]
			if not done:
				draw_circle(p*16,17,Color(tint,0.27+0.11*sin(t*4)))
				for j in 8:
					var off=Vector2(sin(9*j+t*2)*12,-fmod(t*13+j*11,31))
					draw_rect(Rect2(p*16+off,Vector2.ONE*1.7),tint)
			draw_texture_rect_region(CHEST,Rect2(p*16-Vector2(12,16),Vector2(24,24)),Rect2(16 if done else 0,0,16,16))
			if not done: mark(p*16+Vector2(0,-21+sin(t*3)*2),tint)
			continue
		if key=="vent" and (s.get("primed") or s.get("vent_time",0)>0):
			draw_circle(p*16,13,Color("78f9ff99"))
			draw_arc(p*16,14,0,TAU,6,Color.WHITE,1.4)
		if not done: mark(p*16+Vector2(0,-19+sin(t*3)*2),Color("81ffff") if key in Valley.SPRINGS else GOLD)
	for pos in s.loot.values():
		if not bounds.has_point(pos): continue
		draw_texture_rect_region(TEX.Nature,Rect2(pos*16-Vector2(8,9+sin(t*3)),Vector2(16,16)),Rect2(32,224,16,16))
	if event and bounds.has_point(event.at):
		var spot=event.at*16
		var tint=Color("70f7d4") if team and team.phase=="return" else Color("ffbf73")
		# Four short dashes leave the centre and combat warnings unobstructed.
		for k in 4:
			var start=k*PI/2+0.2
			draw_arc(spot,21+sin(t*3),start,start+0.78,8,Color(tint,0.8),1.4)
	freight_badge=Vector2.ZERO
	if s.has("econ"): freight_site(s)
	g.wild.draw(self)
	g.currents.UI.draw(self)
	g.currents.road.draw(self)
	g.voyages.draw(self)
	for m in s.monsters:
		if m.hp<=0 or not bounds.has_point(m.pos): continue
		if m.warn>0:
			var start=m.pos*16
			var end=start+m.aim*16*m.get("reach",10.3 if m.thorn else 6.0)
			draw_line(start,end,Color("ff532f66"),13.0)
			draw_line(start,end,Color("fff0b2"),1.0)
			spell_art.charge(self,m,start,end)
			if m.thorn and m.get("fan",false):
				for side in [-1,1]:
					var ray=(end-start).rotated(g.combat.FAN*side)
					for i in 7:
						draw_line(start+ray*(i+.3)/7,start+ray*(i+.8)/7,Color("ffc573bc"),1.4)
			if not m.thorn and not m.get("elite",false):
				for i in range(1,7):
					var dest=m.pos+m.aim*i
					if not map.open(dest):
						draw_arc((dest-m.aim*.55)*16,6,0,TAU,8,Color("a6ffea"),2)
						break
			draw_arc(start,13,0,TAU*(1-m.warn/(m.get("tell",0.8)+0.01)),24,Color("ffcf55"),2)
		actor(m,"thorn" if m.thorn else "boar")
		if m.get("echo",0)>0 and not m.thorn and m.get("elite",false):
			for sector in 6:
				var ray=Vector2.RIGHT.rotated(sector*PI/3+t)
				var tip=m.pos*16+ray*18
				draw_line(tip,tip+ray.rotated(.6)*5,Color("89ffdf"),2)
				draw_line(tip,tip+ray.rotated(-.6)*5,Color("89ffdf"),2)
		if event and m.id in event.foes:
			mark(m.pos*16-Vector2(0,29),Color("ffbf73"))
	for shot in s.shots:
		if not bounds.has_point(shot.pos): continue
		draw_line(shot.pos*16,shot.pos*16-shot.v*1.7,Color("7b2438"),4)
		draw_circle(shot.pos*16,3,Color("ffd644"))
	for id in g.guild.IDS:
		var a=g.guild.actor(s,id)
		if team and id in team.ids and bounds.has_point(a.pos):
			var tint=GOLD if team.lead==id else Color("7ff4d3")
			draw_arc(a.pos*16+Vector2(0,3),10,0.3,PI-0.3,12,INK,2.8)
			draw_arc(a.pos*16+Vector2(0,3),10,0.3,PI-0.3,12,tint,1.5)
		actor(a,id)
	actor(s.p,"hero")
	g.voyages.escort(self)
	if s.has("econ"):
		for order in s.econ.orders:
			if order.stage!="carry": continue
			var leader=order.crew[0]
			var bearer=s.p if leader=="player" else g.guild.actor(s,leader)
			if bounds.has_point(bearer.pos) and bearer.hp>0:
				var side=-1 if bearer.look.x>0 else 1
				crate(bearer.pos*16+Vector2(9*side,-4+sin(t*10)*int(bearer.walk)),GOLD)
	if s.lever!="":
		var z=Valley.POINTS.valve[0]*16-Vector2(16,28)
		draw_rect(Rect2(z,Vector2(32,4)),INK)
		draw_rect(Rect2(z+Vector2.ONE,Vector2(30*s.channel/3,2)),GOLD)
	preload("res://lore_art.gd").markers(self)
	spell_art.paint(self)
	Moon.trail(self)
	if s.mode in ["scout","gather"] and s.task_time>0 and not s.readings.has(s.task_id):
		draw_arc(s.x.pos*16,13,0,TAU*minf(1,s.task_time/0.65),16,Color("90ffe3"),1.8)
	for e in g.fx:
		var z=e[0]*16
		if e.size()==4:
			var col=Color("e1ffff") if e[2]=="ice" else Color("5adfff")
			draw_arc(z,3+(.45-e[1])*36,0,TAU,32,col,1.6)
			draw_line(e[3]*16,z,col,1+e[1]*4)
			for j in 8: draw_circle(z+Vector2.RIGHT.rotated(j*PI/4+t)*e[1]*36,1.5,col)
		else:
			if not bounds.has_point(e[0]): continue
			var pos=z+Vector2(-8+sin(z.y)*4,-42+e[1]*29)
			draw_string_outline(font,pos,e[2],0,-1,11,3,INK)
			draw_string(font,pos,e[2],0,-1,11,Color("ffe7a6"))
	if camera.x>=Valley.SIZE.x and camera.y<100:
		if not low and camera.x<132 and camera.y>=48: drift("leaf")
		return
	var snow=camera.y<32 and s.garden.mode!="flow"
	if not low and camera.y>105 and camera.x<132: drift("petal")
	for j in ((30 if low else 76) if snow else (8 if low else 21)):
		var v=Vector2(fposmod(j*61+sin(t+j)*7+t*4,640)-320,fposmod(j*73+t*(15+j%7),300)-150)
		var p=camera*16+v
		draw_rect(Rect2(p.round(),Vector2(2,1+j%2)),Color(1,1,1,0.9) if snow else Color(1,0.93,0.62,0.7))

func drift(id):
	# Slow foreground leaves use world coordinates so they do not stick to
	# the screen on long walks. Do not cross the player's aiming point.
	var center=camera*16
	for j in 12:
		var phase=t*1.6+j*7
		var x=j*101+sin(phase)*11+t*(7+j%4)
		var y=j*57+sin(phase*0.6)*6+t*(9+j%6)
		var d=Vector2(fposmod(x-center.x+240,480)-240,fposmod(y-center.y+152,304)-152)
		var opacity=smoothstep(32,55,d.length())
		if opacity>0.01: east.icon(id,center+d,0.8+0.2*sin(phase),Color(1,1,1,0.81*opacity))

func crate(at,c):
	var p=at.round()-Vector2(6,5)
	draw_rect(Rect2(p,Vector2(13,11)),INK)
	draw_rect(Rect2(p+Vector2.ONE,Vector2(11,9)),Color("a45333"))
	draw_rect(Rect2(p+Vector2(1,1),Vector2(11,3)),Color("ffb057"))
	draw_rect(Rect2(p+Vector2(1,5),Vector2(11,1)),INK)
	for x in [3,9]: draw_rect(Rect2(p+Vector2(x,1),Vector2(1,9)),c)
	draw_rect(Rect2(p+Vector2(5,4),Vector2(3,3)),Color("ffefaf"))

func freight_site(s):
	# Show only the current stop. Leave the middle clear for combat and actors.
	var watch=g.guild.watch
	var job=g.society.assignment(g,watch if watch!="" else "player")
	if watch=="" and s.navigation=="freight" and s.society.pin:
		job=g.supply.order(g,s.society.pin)
	if not job: return
	var loc=g.society.destination(g,job)
	if not bounds.has_point(loc): return
	var p=loc*16
	var c=Color("80ffce") if job.stage=="carry" else GOLD
	draw_set_transform(p,0,Vector2(1,0.54))
	var radius=24+sin(t*4)
	draw_arc(Vector2.ZERO,radius,0,TAU,40,INK,3)
	draw_arc(Vector2.ZERO,radius,0,TAU,40,c,1.5)
	draw_set_transform(Vector2.ZERO)
	var icon=p+Vector2(21,14+sin(t*4))
	freight_badge=to_global(icon)
	draw_circle(icon,11,INK)
	draw_arc(icon,10,0,TAU,24,c,1.5)
	crate(icon,c)
	mark(icon-Vector2(0,16),c)

func foot(a,friend,key):
	# Match the camera's output-pixel snap. Snapping this a second time to
	# 16px cells moved a walking hero a pixel either side of screen centre.
	var p=(a.pos*48).round()/3.0
	if friend and g.guild.watch!=key and a.pos.distance_to(camera)<1.1:
		# Keep both silhouettes readable at a shared mechanism.
		p.x+=signf(-1 if a.pos.x<=camera.x else 1)*round((1.1-a.pos.distance_to(camera))*15)
	return p

func actor(a,key):
	if not bounds.has_point(a.pos): return
	var player=key=="hero"
	var friend=key in g.guild.IDS
	var p=foot(a,friend,key)
	if friend and g.party.id(g)==key and a.hp>0:
		var badge=p+Vector2(0,-31+sin(t*3))
		draw_arc(p+Vector2(0,1),12,0.12,PI-0.12,15,Color("80fff1cf"),1.25)
		draw_colored_polygon(PackedVector2Array([badge+Vector2(-3,0),badge+Vector2(3,0),badge+Vector2(0,4)]),Color("99fff0"))
	var mob=not player and not friend
	var c=Color.WHITE
	var col=0 if a.look.y>=0 else 1
	if absf(a.look.x)>absf(a.look.y): col=2 if a.look.x<0 else 3
	var stride=t*10.0
	var row=[0,1,0,2][int(stride)%4] if a.walk else 0
	if a.swing>0: row=3
	if a.cast>0: row=4
	if player:
		row=Traveler.pose(a,g.s.roll,row)
		if g.s.roll>0: spell_art.dash(self,p,col)
	if a.hp<=0: row=5
	if a.hurt>0 and sin(t*34)>0: c=Color(1,0.43,0.36,0.8)
	if mob and a.frozen>0: c=Color("8deaef")
	var elite=mob and a.get("elite",false)
	var width=32 if elite else 24
	var lift=0.5+0.5*sin(t*3+p.x*0.01) if row<3 else 0.0
	var step=Vector2.ZERO
	if a.walk and row<3:
		lift=1.5*absf(sin(stride*PI/2))
	elif player and g.s.roll>0:
		lift=4*sin(PI*g.s.roll/0.26)
	elif player and row==Traveler.HURT:
		step=-a.look*3*sin(PI*clampf((a.hurt-0.62)/0.16,0,1))
	elif a.swing>0:
		step=a.look*4*sin(PI*clampf(a.swing/0.24,0,1))
	elif a.cast>0:
		step=a.look*2*sin(PI*clampf(a.cast/0.31,0,1))
	if mob and a.warn>0 and not a.thorn:
		# Plant the feet and coil away from the locked rush direction.
		step-=a.aim*clampf(1-a.warn/a.get("tell",0.8),0,1)*3
	if mob and a.hurt>0: step-=a.look*3*sin(PI*a.hurt/0.16)
	var body=p+((step+Vector2(0,-lift))*3).round()/3.0
	if player:
		east.glow(p+Vector2(0,5),43,GOLD,0.44)
		if row!=5 and g.s.roll<=0:
			var turn=1 if a.look.x>=0 else -1
			var flutter=sin(t*(15.7 if a.walk else 5))
			draw_set_transform(body+Vector2(-7*turn,-4),turn*flutter*0.24,Vector2(turn,1))
			east.icon("sash",Vector2(-6 if a.walk else -4,0),1.45 if a.walk else 1.1)
			draw_set_transform(Vector2.ZERO)
	elif friend and row<3 and key in east.tiles:
		var side=1 if a.look.x>=0 else -1
		draw_set_transform(body+Vector2(-10*side,-3),-0.4*side,Vector2(side,1))
		east.icon(key,Vector2.ZERO,1.2)
		draw_set_transform(Vector2.ZERO)
	elif elite:
		spell_art.mantle(self,a,body,c)
	if not mob and a.walk and row in [1,2] and not low:
		var phase=fposmod(stride,1)
		var trail=p-a.look*(6+phase*8)+a.look.orthogonal()*(4 if row==1 else -4)+Vector2(0,6-phase*3)
		var dust=Color("97dcc5") if camera.x>=80 and camera.y<100 else Color("ffe7ae")
		east.pixel(Rect2(trail.round(),Vector2(3,2)),Color(dust,0.72-phase*0.6))
		east.pixel(Rect2((trail-a.look*4+Vector2.UP*phase*3).round(),Vector2(2,1)),Color(dust,0.6-phase*0.5))
	draw_texture_rect_region(east.atlas.texture,Rect2(p-Vector2(9,-3),Vector2(18,7)),east.tiles.shadow,Color(1,1,1,0.42-0.035*lift))
	var dest=Rect2(body-Vector2(width/2.0,width-7),Vector2(width,width))
	if mob and a.id=="ironjaw512": preload("res://encounters512.gd").ironjaw(self,a,body,c)
	elif mob and a.has("wild"): preload("res://encounters512.gd").guardian(self,a,body,c)
	elif mob and a.id.begins_with("reef_"): preload("res://sea_art.gd").beast(self,a,p,c)
	elif mob and a.id=="nightglass": Moon.spirit(self,a,p,c)
	elif mob and a.get("breed","")=="prism": preload("res://lore_art.gd").prism(self,a,p,c)
	elif mob and a.get("breed","") in ["moth","bell","warden"]: east.monster(a,p+step,c)
	elif mob and a.id=="watcher": east.sprite("rime",dest,col,row,c)
	elif mob and a.thorn:
		var scale=1.33 if elite else 1.02
		east.icon("bramble",body+Vector2(0,-5+round(sin(t*5)*1.45)),scale+0.08*int(a.warn>0),c)
	else: east.sprite(key,dest,col,row,c)
	if player: Traveler.gear(self,body,a,row,c)
	if elite:
		east.icon("crest",body+Vector2(0,-24),1.0,Color("ffc369") if a.hp*2<=a.max_hp else Color.WHITE)
	if not mob and row!=5:
		var road=g.currents.road
		var habit=road.style(g.s,"player" if player else key)
		if habit!="":
			var hue=Color("ff95ab") if habit=="scout" else Color(road.HUE[road.GIFT.find_key(habit)])
			var hem=body.round()+Vector2(-7 if a.look.x>=0 else 7,-3)
			draw_rect(Rect2(hem-Vector2(2,2),Vector2(4,5)),INK)
			draw_rect(Rect2(hem-Vector2(1,1),Vector2(2,3)),hue)
			if habit=="aid": draw_rect(Rect2(hem-Vector2(2,0),Vector2(4,1)),hue)
			if habit=="weave": draw_rect(Rect2(hem+Vector2(0,-4),Vector2(1,2)),hue)
			if a.cast>0 or a.swing>0:
				draw_arc(p+Vector2(0,3),12,-t*5,PI-t*5,12,hue,1.2)
	if a.swing>0 and not mob: spell_art.slash(self,a,p,key)
	if a.cast>0 and not mob: spell_art.weave(self,a,body)
	if mob:
		var color=Color("f4815c")
		if a.wet>0 or a.frozen>0:
			color=Color("81f3ff")
			draw_arc(p,13,0,TAU,6 if a.frozen>0 else 32,color,1.4)
		var height=32 if elite else 27 if a.get("breed","") in ["bell","prism"] or a.id=="reef_mother" or a.has("wild") else 22
		if a.get("breed","")=="bell" and g.s.reach.tuned.size()==2: color=Color("75f7da")
		draw_rect(Rect2(p-Vector2(10,height),Vector2(20,3)),INK)
		draw_rect(Rect2(p-Vector2(9,height-1),Vector2(18.0*a.hp/a.get("max_hp",52 if a.thorn else 70),1)),color)
	if friend:
		if a.hp<(82 if key=="xia" else 108 if key=="shi" else 90):
			draw_rect(Rect2(p-Vector2(10,23),Vector2(20,2)),INK)
			draw_rect(Rect2(p-Vector2(10,23),Vector2(20.0*a.hp/(82 if key=="xia" else 108 if key=="shi" else 90),2)),Color("78edbe"))
		elif key=="xia" or g.s.market.team==key:
			mark(p+Vector2(0,-24),Color("6bffe0") if a.hp>0 else Color.RED)

func garden_items(s):
	for pair in [[g.guild.PLOT,s.market.patch,Color("65efac")],[g.guild.SEED,int(s.market.owner==""),Color("bddbff")]]:
		if not bounds.has_point(pair[0]): continue
		var z=pair[0]*16
		for k in 3:
			var v=z+Vector2((k-1)*11,6*abs(k-1))
			draw_circle(v,6,Color("68423d"))
			if k>=pair[1]: continue
			draw_rect(Rect2(v-Vector2(1,10),Vector2(2,11)),Color("285742"))
			for side in [-1,1]: draw_line(v+Vector2(0,-1),v+Vector2(side*4,-5),Color("78bd5c"),3)
			draw_circle(v-Vector2(0,10),4,Color("d8ffda"))
			draw_circle(v-Vector2(0,10),2,Color("ef9370"))
		if pair[1]: mark(z-Vector2(0,21+sin(t*3)),pair[2])

func scenery_row(props,s,visible_pixels):
	for prop in props:
		var at=prop[0]
		if not bounds.has_point(at): continue
		if camera.x>=Valley.SIZE.x and at.x<Valley.SIZE.x and at.y<48: continue
		var dst=prop[3]
		if not visible_pixels.intersects(dst): continue
		var shade=prop[4]
		if prop[5] or prop[6]:
			# Fade on approach instead of waiting for trunk overlap. This
			# also handles a watched ally and ordinary roads under two rows.
			var c=camera*16
			var cut=dst.grow(6)
			if cut.has_point(c):
				var d=minf(minf(cut.end.x-c.x,c.x-cut.position.x),minf(c.y-cut.position.y,cut.end.y-c.y))
				shade.a=1.0-smoothstep(0,14,d)*(0.7 if prop[5] else 0.58)
			elif prop[5] and at.y>camera.y and dst.has_point(s.x.pos*16): shade.a=0.52
			if prop[6]:
				for id in g.guild.IDS:
					var foot=g.guild.actor(s,id).pos*16
					if not cut.has_point(foot): continue
					var d=minf(minf(cut.end.x-foot.x,foot.x-cut.position.x),minf(foot.y-cut.position.y,cut.end.y-foot.y))
					shade.a=minf(shade.a,1.0-0.53*smoothstep(0,14,d))
		if prop[6] and shade.a<0.99:
			# Only the roof overhang can hide a traversable tile. Leave
			# doorways, walls and the collision footprint fully opaque.
			var cornice=dst.size.y-minf(37,floorf(dst.size.y*0.43))
			var roof=Vector2(dst.size.x,cornice)
			var offset=Vector2(0,cornice)
			draw_texture_rect_region(prop[1],Rect2(dst.position,roof),Rect2(prop[2].position,roof),shade)
			draw_texture_rect_region(prop[1],Rect2(dst.position+offset,dst.size-offset),Rect2(prop[2].position+offset,dst.size-offset))
		else:
			draw_texture_rect_region(prop[1],dst,prop[2],shade)
		if at==Valley.POINTS.pipe[0]: preload("res://first_path.gd").carving(self,at*16-Vector2(0,24),1.0)
		if prop[6]:
			var base=at*16
			for side in [-1,1]:
				var lamp=base+Vector2(side*25,-3)
				if not low: east.glow(lamp,34,GOLD,0.38+0.06*sin(t*2+at.x))
				east.icon("lantern",lamp+Vector2(side*2,0 if low else round(sin(t*2+at.x))))
