extends RefCounted
# Navigation is shared by the HUD and the paused map. Selection never signs
# a contract, teleports anyone, or ends a party just to view a different route.
const TINT={"voyage":Color("fbe691"),"current":Color("ffcf7f"),"wild":Color("90f3db"),"sea":Color("8ff4dd"),"echo":Color("aaefff"),"freight":Color("ffd279"),"saga":Color("ffb375"),"study":Color("9bf0ff"),"east":Color("ffad77"),"story":Color("ffcf67"),"quest":Color("75eac9"),"hunt":Color("ff9280"),"person":Color("d9baff"),"team":Color("8bddff")}
const KIND={"voyage":"探访","current":"异象","wild":"寻迹","sea":"潮绫","echo":"传闻","freight":"商路","saga":"小队","study":"研习","east":"远行","story":"主线","quest":"委托","hunt":"悬赏","person":"追踪","team":"同行"}
const PLAYER=Color("76ecff")
const PAPER=Color("fff4d7")
const NAVY=Color("0d2633")
const NATURE=preload("res://tiles/TilesetNature.png")
const HOUSE=preload("res://tiles/TilesetHouse.png")
const PAD=72
const PIX=4
var wide=false
var terrain
var map_id=0
var route_key=[]
var path=[]
var features=[]
var visible_props=[]
var frame_key=[]
var field=Rect2()
var origin=Vector2.ZERO
var scale=Vector2.ONE
var blocks=[]
var pins=[]
var dest_label=Rect2()
var start_label=Rect2()
var roadmap=[]
var last_walk=0

static func kind(g):
	if preload("res://first_path.gd").focus(g): return "story"
	var m=g.s.market
	var explicit=g.s.get("navigation","auto")
	if explicit=="current" and g.s.currents.open: return "current"
	if explicit=="voyage" and g.s.voyages.pin!="": return "voyage"
	if explicit=="wild" and g.s.wild.pin!="": return "wild"
	if explicit=="sea": return "sea"
	if explicit=="echo" and g.s.echo.pin!="": return "echo"
	if explicit=="freight" and g.s.society.pin: return "freight"
	if explicit=="saga" and g.s.saga.event: return "saga"
	if explicit=="study" and g.s.study.pin!="": return "study"
	if explicit=="east": return "east"
	if explicit=="story": return "story"
	if explicit=="quest" and m.commission!="": return "quest"
	if explicit=="person" and m.track in g.guild.IDS: return "person"
	if explicit=="hunt" and g.s.hunt_state!="": return "hunt"
	if m.team!="" and (explicit=="team" or not g.s.folk[m.team].jobs.is_empty() or g.guild.actor(g.s,m.team).hp<=0): return "team"
	if m.track in g.guild.IDS: return "person"
	if m.commission!="": return "quest"
	if g.s.hunt_state!="": return "hunt"
	return "story"

static func goal(g,key):
	var s=g.s
	var m=s.market
	match key:
		"current": return g.currents.target(g)
		"voyage": return g.voyages.goal(g)
		"wild": return g.wild.aim(g,s.wild.pin)
		"sea": return g.sea.goal(g)
		"echo": return g.echo.goal(g)
		"freight": return g.society.goal(g)
		"saga": return g.tales.goal(g)
		"study": return g.study.goal(g)
		"east": return g.reach.goal(g)
		"team": return g.guild.goal(g)
		"person":
			var person=g.guild.actor(s,m.track)
			if s.has("annals"):
				var meal=g.Social.page(g,"meal/"+m.track)
				if meal and meal.state=="pledged":
					var hint="见闻交粮" if g.in_reach(person.pos,3.2) else "送粮给"+g.guild.tag(m.track)
					return [hint+" · %d秒"%maxi(0,ceili(meal.until-s.clock)),person.pos]
			return ["去找"+g.guild.tag(m.track),person.pos]
		"quest":
			if m.commission=="herb":
				if "herb" in m.pocket: return ["去柜台交药",g.DESK]
				return ["西桥采药",g.guild.PLOT]
			if s.done.has("pipe") or s.done.has("note"): return ["回柜台交情报",g.DESK]
			return ["查回水铜管",g.guild.LOC.pipe]
		"hunt":
			if s.hunt_state=="active":
				var boss=g.by_id(s.hunt_target)
				if boss!=null: return ["追击 · "+g.NAMES[(s.hunt-1)%3]+"兽王",boss.pos]
			return ["回柜台领赏",g.DESK]
	if preload("res://first_path.gd").active(g): return preload("res://first_path.gd").step(g).slice(0,2)
	return g.story_target()

static func target(g):
	return goal(g,kind(g))

func action(app,id):
	if id=="map":
		wide=false
		app.show_page("map")
		return true
	if not id.begins_with("atlas_"): return false
	if app.page!="map": return true
	var g=app.g
	var m=g.s.market
	var mode=id.trim_prefix("atlas_")
	if mode=="zoom":
		wide=not wide
		return true
	if mode=="orders":
		app.show_page("quests")
		return true
	if mode=="quest" and m.commission=="": return true
	if mode=="hunt" and g.s.hunt_state=="": return true
	if mode=="team" and m.team=="": return true
	var before=g.s.get("navigation","auto")
	var old=m.track
	if mode in g.guild.IDS:
		m.track=mode
		mode="person"
	elif mode in ["story","team","hunt","quest"]:
		m.track=m.team if mode=="team" else ""
	elif mode=="clear":
		m.track=""
		mode="auto"
	else: return true
	g.s.navigation=mode
	if not g.save():
		g.s.navigation=before
		m.track=old
	wide=false
	app.hud.route_time=-1.0
	return true

func destination(g,k,p):
	if k=="current": return g.currents.target(g)[0]
	if k=="voyage": return g.voyages.goal(g)[0]
	if k=="wild": return g.wild.aim(g,g.s.wild.pin)[0]
	if preload("res://first_path.gd").focus(g): return target(g)[0]
	if k=="sea": return g.sea.goal(g)[0]
	if k=="echo": return g.echo.goal(g)[0]
	if k=="freight": return g.society.goal(g)[0]
	if k=="study": return g.study.goal(g)[0]
	if k=="east": return g.reach.SITES[g.reach.next_site(g)][1]
	if k=="person": return g.guild.tag(g.s.market.track)
	if k=="hunt" and g.s.hunt_state=="active": return g.NAMES[(g.s.hunt-1)%3]+"兽王"
	if k=="team" and p==g.guild.actor(g.s,g.s.market.team).pos: return g.guild.tag(g.s.market.team)
	if k=="story" and "夏芒" in g.story_target()[0]: return "夏芒"
	if g.guild.PLOT==p: return "西桥药圃"
	for id in g.Valley.POINTS:
		if p==g.Valley.POINTS[id][0]: return g.Valley.POINTS[id][1]
	if k=="team": return g.guild.state(g,g.s.market.team)
	if p==Vector2(39,111): return "驿站北门"
	if p==Vector2(22,101): return "西木桥"
	if p==Vector2(39,106): return "溪南浅槽"
	if p==Vector2(36,75): return "支渠浅槽"
	if p.y in [101.0,69.0]: return "北岸"
	var gate=g.by_id("gate")
	if gate!=null and gate.pos==p: return "北门兽"
	return g.map.area(p)

# A cached pixel map of this world's real terrain. Temporary ice and opened
# bridges are drawn separately so they follow the same state as pathfinding.
var draft59
var row59=-20
var rng59=RandomNumberGenerator.new()
var draft_map59=0

func warm(g):
	if terrain==null or map_id!=g.map.get_instance_id(): build(g,4)

func build(g,rows=10000):
	var world=g.map.EXTENT
	if draft59==null or draft_map59!=g.map.get_instance_id():
		draft_map59=g.map.get_instance_id()
		draft59=Image.create((world.x+2*PAD)*PIX,(world.y+2*PAD)*PIX,false,Image.FORMAT_RGBA8)
		draft59.fill(Color("184247"))
		row59=-20
		rng59.seed=14363
	var rng=rng59
	var img=draft59
	var floor_=[Color("b9d8ce"),Color("66987b"),Color("679358"),Color("8ca857")]
	var forest=[Color("6f9d9c"),Color("2a6457"),Color("265d45"),Color("436931")]
	var stop59=mini(row59+rows,world.y+24)
	for y in range(row59,stop59):
		var zone=0 if y<30 else 1 if y<60 else 2 if y<105 else 3
		for x in range(-18,world.x+18):
			var q=Vector2i(x,y)
			var px=(q+Vector2i.ONE*PAD)*PIX
			var water=g.map.water.has(q)
			var c=floor_[zone]
			if x>=80:
				c=Color("c49663") if y>=100 else Color("39846c") if y>=48 else Color("746492")
				if g.map.walls.has(q): c=Color("443655") if y<48 else Color("13474a")
				if g.map.roads.has(q): c=Color("e5b374") if y>=100 else Color("b4b878") if y>=48 else Color("a69bb9")
			if x>=132 and not water: c=Color("eebf80") if g.map.roads.has(q) else Color("8cb59e") if y<100 else Color("dca074")
			if water: c=Color("277e93") if not g.map.bridges.has(q) else Color("d5aa69")
			elif x>=80: pass
			elif g.map.grove.has(q) or x<5 or y<6 or y>=126: c=forest[zone]
			elif g.map.walls.has(q): c=Color("43574b")
			elif g.map.roads.has(q): c=Color("c7b587") if y>30 else Color("e4e5ca")
			var shade=rng.randf_range(-0.05,0.05)
			img.fill_rect(Rect2i(px,Vector2i(4,4)),c.lightened(shade))
			if water and not g.map.bridges.has(q):
				if not g.map.water.has(q+Vector2i.UP): img.fill_rect(Rect2i(px,Vector2i(4,1)),Color("285b6c"))
				elif not g.map.water.has(q+Vector2i.DOWN): img.fill_rect(Rect2i(px+Vector2i(0,3),Vector2i(4,1)),Color("74d0dc"))
				elif rng.randf()<0.22: img.fill_rect(Rect2i(px+Vector2i(1,2),Vector2i(3,1)),Color("56b9ca"))
			elif rng.randf()<0.30: img.set_pixelv(px+Vector2i(1,1),c.lightened(0.18))
	row59=stop59
	if stop59<world.y+24: return
	map_id=draft_map59
	draft59=null
	terrain=ImageTexture.create_from_image(img)
	features.clear()
	for prop in g.map.props:
		if prop[1]=="Nature" and prop[2].size.x>=48 and int(prop[0].x+prop[0].y)%4==0:
			features.append([prop[0],NATURE,prop[2],rng.randf_range(3.4,3.9),Color("b7d7bb"),rng.randf()])
		elif prop[1]=="House" and prop[2].size.y>=64:
			features.append([prop[0],HOUSE,prop[2],4.7,Color.WHITE,0.0])
	frame_key=[]

func point(v):
	return (origin+Vector2(v)*scale).round()

func update_path(g,p,dest):
	var a=Vector2i(p.round())
	var b=Vector2i(dest.round())
	var key=[g.map.get_instance_id(),a,b,g.map.flags.duplicate()]
	if route_key!=key:
		route_key=key
		path=[]
		if g.map.open(p) and g.map.open(dest):
			path=g.map.nav.get_id_path(a,b)
		last_walk=0
		var length=0.0
		for i in range(1,path.size()): length+=Vector2(path[i]).distance_to(path[i-1])
		last_walk=roundi(length)

func position_map(g,p,dest):
	update_path(g,p,dest)
	var limits=Rect2(p,Vector2.ZERO).expand(dest)
	for q in path: limits=limits.expand(q)
	var max_width=field.size.x-158
	var max_height=field.size.y-165
	var scale_y=clampf(max_height/maxf(1,limits.size.y),3.75,11.5)
	if wide: scale_y=3.85
	var scale_x=minf(max_width/maxf(1,limits.size.x),maxf(scale_y,6.15))
	if wide: scale_x=minf(scale_y,(field.size.x-80)/float(g.map.EXTENT.x))
	scale=Vector2(scale_x,scale_y)
	var center=limits.get_center()
	if wide: center=Vector2(g.map.EXTENT)/2
	var span=field.size/scale/2
	if not wide:
		center.x=clampf(center.x,minf(100,span.x-6),maxf(100,200-span.x+6))
		center.y=clampf(center.y,minf(66,span.y-7),maxf(66,132-span.y+7))
	origin=field.get_center()-center*scale
	roadmap=[]
	for q in path: roadmap.append(point(q))

func draw_world(ui):
	var g=ui.g
	if terrain==null or map_id!=g.map.get_instance_id(): build(g)
	ui.box(field.grow(3),Color("6e9888"),4)
	var uv=Rect2(((field.position-origin)/scale+Vector2.ONE*(PAD+0.5))*PIX,field.size/scale*PIX)
	ui.draw_texture_rect_region(terrain,field,uv)
	# A few silhouettes from the same CC0 tilesets as the playable valley.
	var key=[origin,scale,field]
	if key!=frame_key:
		frame_key=key
		visible_props=[]
		for item in features:
			var at=point(item[0])
			var span=scale.y*item[3]
			if scale.y<6.2 and item[5]>0.34: continue
			var rect=Rect2((at-Vector2(span/2,span*0.75)).round(),Vector2.ONE*roundf(span))
			if field.encloses(rect): visible_props.append([item[1],rect,item[2],item[4]])
	for item in visible_props: ui.draw_texture_rect_region(item[0],item[1],item[2],item[3])
	for pair in [[Vector2(22,103.5),4],[Vector2(13,72),5],[Vector2(51,33),3]]:
		var at=point(pair[0])
		var d=pair[1]*scale.y+4
		var r=Rect2(at-Vector2(scale.x*1.5,d/2),Vector2(scale.x*3,d))
		if not field.encloses(r): continue
		ui.draw_rect(r,Color("84564a"))
		for j in pair[1]:
			ui.draw_rect(Rect2(r.position+Vector2(2,j*scale.y+2),Vector2(r.size.x-4,scale.y-1)),Color("ffcc7e"))
	for loc in g.map.spans:
		var at=point(loc)
		var cell=Rect2(at-scale*0.5,scale+Vector2.ONE)
		if field.encloses(cell):
			var open=g.map.open(Vector2(loc))
			var color=Color("8ceaf2") if g.map.spans[loc]!=3 else Color("feca79")
			ui.draw_rect(cell,color if open else Color("2b6177"))
	for loc in g.Valley.FORDS:
		var at=point(loc)
		if field.grow(-19).has_point(at):
			ui.draw_circle(at,13,NAVY)
			ui.icon(at,"ice",0.48,PLAYER)

func draw_path(ui,hue):
	if roadmap.size()<2: return
	ui.line(roadmap,Color("0a2132cd"),12)
	ui.line(roadmap,hue,7)
	var traveled=0.0
	for i in range(1,roadmap.size()):
		traveled+=roadmap[i].distance_to(roadmap[i-1])
		if traveled<71 or i>=roadmap.size()-3: continue
		var d=roadmap[i-1].direction_to(roadmap[i])
		var tip=roadmap[i]
		var pts=[tip-d*7+d.orthogonal()*8,tip+d*2,tip-d*7-d.orthogonal()*8]
		ui.line(pts,NAVY,8)
		ui.line(pts,Color.WHITE,4)
		traveled=0

func spot(r):
	if not field.grow(-8).encloses(r): return false
	for block in blocks:
		if r.grow(4).intersects(block): return false
	return true

func mark(ui,at,word,color,role):
	var important=role in ["goal","start"]
	var n=23 if important else 19
	var ext=Vector2(ui.font.get_string_size(word,0,-1,n).x+(25 if important else 21),42 if important else 32)
	var radius=12 if important else 6
	var dirs=[Vector2.RIGHT,Vector2.LEFT,Vector2.UP,Vector2.DOWN,Vector2(1,-1),Vector2(-1,-1),Vector2(1,1),Vector2(-1,1)]
	if role=="start": dirs=[Vector2.LEFT,Vector2.DOWN,Vector2.RIGHT,Vector2.UP,Vector2(-1,1),Vector2(1,1),Vector2(-1,-1),Vector2(1,-1)]
	for gap in [9,27,52,78]:
		for d in dirs:
			var r=Rect2((at+d*(ext/2+Vector2.ONE*(radius+gap))-ext/2).round(),ext)
			if not spot(r): continue
			var anchor=at.clamp(r.position,r.end)
			if gap<52 and roadmap.any(func(v):return r.grow(5).has_point(v)): continue
			blocks.append(r)
			pins.append([anchor,at,r,word,color,role,n])
			return r
	return Rect2()

func paint_labels(ui,k,hue,name_):
	var g=ui.g
	var m=g.s.market
	var start=point(g.s.p.pos)
	var end=point(target(g)[1])
	blocks=[Rect2(start-Vector2.ONE*14,Vector2.ONE*28),Rect2(end-Vector2(19,56),Vector2(50,73)),
			Rect2(field.position,Vector2(248,72)),Rect2(field.position+Vector2(0,field.size.y-82),Vector2(field.size.x,82)),
			Rect2(field.position+Vector2(field.size.x-88,0),Vector2(88,96))]
	pins=[]
	dest_label=mark(ui,end,name_,hue,"goal")
	start_label=mark(ui,start,"我",PLAYER,"start")
	for id in g.guild.IDS:
		if k=="person" and m.track==id or name_==g.guild.tag(id): continue
		var at=point(g.guild.actor(g.s,id).pos)
		if not field.grow(-9).has_point(at): continue
		mark(ui,at,g.guild.tag(id),ui.game.board.ACCENT[id],"person")
	for key in ["hall","mill","bell","post","campfire","pier","mouth","smith","tutor","inn","reed","hive","pond","steps","rift","vault","west","east"]:
		var site=g.reach.SITES[key]
		var at=point(Vector2(110,105) if wide and key=="hall" else site[0])
		if name_==site[1] or not field.grow(-20).has_point(at): continue
		var label={"hall":"灯河镇","mill":"鸣铃林","bell":"沉钟地宫"}.get(key,site[1]) if wide else site[1]
		if wide and key not in ["hall","mill","bell","post"]: continue
		var mark_rect=Rect2(at-Vector2(57,18),Vector2(114,36))
		if not spot(mark_rect) or roadmap.any(func(v): return mark_rect.grow(7).has_point(v)): continue
		blocks.append(mark_rect)
		ui.box(mark_rect,Color("192f38dd"),9)
		ui.text(at,label,19,Color("ffcf8a"),true,false,108)
	for id in ["desk","camp","pipe","note","frost","valve","garden_gate","storm","vent","garden_shop"]:
		var site=g.Valley.POINTS[id]
		var at=point(site[0])
		if name_==site[1] or not field.grow(-22).has_point(at): continue
		if id in g.Valley.CHESTS and g.s.done.has(id): continue
		var r=Rect2(at-Vector2(60,14),Vector2(120,28))
		if not spot(r) or roadmap.any(func(v):return r.grow(7).has_point(v)): continue
		blocks.append(r)
		ui.text(at,site[1],20,Color("f6ead0"),true,true)
	for pin in pins:
		var c=pin[4]
		ui.draw_line(pin[0],pin[1],NAVY,5,true)
		ui.draw_line(pin[0],pin[1],c,2,true)
		if pin[5]=="person":
			ui.draw_circle(pin[1],7,NAVY)
			ui.draw_circle(pin[1],4,c)
	for pin in pins:
		var main=pin[5]!="person"
		ui.box(pin[2],pin[4] if main else NAVY,9,NAVY if main else Color(pin[4],0.85),3 if main else 1)
		ui.text(pin[2].get_center(),pin[3],pin[6],NAVY if main else pin[4],true)
	ui.draw_circle(end,18,NAVY)
	ui.draw_circle(end,14,hue)
	ui.draw_circle(end,8,NAVY)
	ui.draw_line(end,end+Vector2(0,-51),NAVY,7)
	ui.draw_line(end,end+Vector2(0,-51),Color("fff6d8"),3)
	var corners=PackedVector2Array([end+Vector2(0,-52),end+Vector2(33,-41),end+Vector2(0,-30)])
	ui.draw_colored_polygon(corners,hue)
	ui.line([corners[0],corners[1],corners[2],corners[0]],NAVY,3)
	ui.draw_circle(start,13,NAVY)
	ui.draw_circle(start,10,PLAYER)
	ui.draw_circle(start,5,Color.WHITE)

func compass(ui):
	var at=field.position+Vector2(field.size.x-47,52)
	ui.draw_circle(at,32,Color("102a35e0"))
	ui.draw_arc(at,29,0,TAU,48,ui.GOLD,2,true)
	ui.text(at-Vector2(0,15),"北",15,ui.PAPER,true)
	ui.draw_colored_polygon(PackedVector2Array([at-Vector2(0,6),at+Vector2(12,19),at+Vector2(0,13),at+Vector2(-12,19)]),ui.GOLD)

func choose(ui,r,key,words,selected,button):
	var hue=TINT[key]
	ui.box(r,Color("254654") if not selected else NAVY.lerp(hue,0.185),14,hue if selected else Color("42606a"),3 if selected else 1)
	var v=r.position+Vector2(57,r.size.y/2)
	ui.text(v,KIND[key],22,hue,true)
	ui.draw_line(v+Vector2(49,-12),v+Vector2(49,12),Color("689397"),2)
	ui.text(v+Vector2(73,0),words,22,PAPER,false,false,r.size.x-199)
	var tick=Vector2(r.end.x-35,r.get_center().y)
	if selected:
		ui.draw_circle(tick,15,hue,true,-1,true)
		ui.line([tick+Vector2(-8,0),tick+Vector2(-2,6),tick+Vector2(8,-6)],NAVY,4)
	else:
		ui.line([tick+Vector2(-4,-9),tick+Vector2(5,0),tick+Vector2(-4,9)],ui.PALE,3)
	ui.hits.append([r,button])

func hint(g,k):
	if k=="current": return g.s.currents.open.cause
	if k=="person" and last_walk>2:
		var id=g.s.market.track
		var next=preload("res://voice511.gd").itinerary(g,id)
		return g.guild.tag(id)+" · "+(next if next!="" else g.guild.state(g,id))
	if k=="voyage": return g.voyages.guide(g)
	if k=="wild": return g.wild.hint(g,g.s.wild.pin)
	if path.is_empty(): return "通路已变，先寻找附近的安全落脚点"
	if last_walk<=2:
		if k=="person" or k=="team": return "就在身旁，回到旅途后可与对方互动"
		return goal(g,k)[0]
	var direct=Vector2(path[mini(5,path.size()-1)]-path[0])
	var dir=["东","东南","南","西南","西","西北","北","东北"][posmod(roundi(direct.angle()/(PI/4)),8)]
	var via=""
	for pt in path:
		if g.map.bridges.has(pt):
			via="沿木桥过河"
			break
		if g.map.spans.has(pt):
			via="从浮桥通过" if g.map.spans[pt]==3 else "趁冰桥未化过河"
			break
	return "先向"+dir+"走   ·   "+(via if via!="" else goal(g,k)[0])

func draw(ui):
	var g=ui.g
	var m=g.s.market
	var w=clampf(ui.size.x-2*ui.safe,1000,1400)
	var o=(ui.center-Vector2(w/2,338)).round()
	var mapw=roundf(w*0.534)
	var x=o.x+mapw+47
	var cw=w-mapw-77
	var k=kind(g)
	var hue=TINT[k]
	var task=target(g)
	var name_=destination(g,k,task[1])
	ui.draw_rect(Rect2(Vector2.ZERO,ui.size),Color("02141ec6"))
	ui.box(Rect2(o,Vector2(w,676)),Color("102d37fd"),23,Color("91b79baf"),2)
	field=Rect2(o+Vector2(20,20),Vector2(mapw,636))
	position_map(g,ui.p,task[1])
	draw_world(ui)
	draw_path(ui,hue)
	paint_labels(ui,k,hue,name_)
	compass(ui)
	ui.box(Rect2(field.position+Vector2(10,10),Vector2(231,54)),Color("102a35ee"),12)
	ui.icon(field.position+Vector2(42,36),"map",0.78,ui.GOLD)
	ui.text(field.position+Vector2(70,36),"行旅图  ·  "+g.map.area(ui.p),20,PAPER,false,false,159)
	ui.button(field.end-Vector2(91,44),154,"沿途放大" if wide else "世界全图","atlas_zoom",false,62)
	ui.button(Vector2(field.position.x+108,field.end.y-44),188,"远行手册","way_index",true,62)
	var right=Vector2(x,o.y)
	ui.box(Rect2(right+Vector2(0,24),Vector2(89,39)),hue,10)
	ui.text(right+Vector2(44,43),KIND[k],22,NAVY,true)
	ui.text(right+Vector2(109,44),g.map.area(task[1])+"   /   "+("路线暂不通" if path.is_empty() else "就在附近" if last_walk<=2 else "约 %d 步"%last_walk),22,ui.PALE,false,false,cw-114)
	ui.text(right+Vector2(0,100),name_,38,hue,false,false,cw)
	ui.text(right+Vector2(0,145),hint(g,k),23,PAPER,false,false,cw)
	if ui.game.opening.focus(g) and not g.s.first.get("rubbing",false):
		var task_info=ui.game.opening.step(g)
		ui.text(right+Vector2(0,224),"回水无声   /   第一封信",25,ui.GOLD)
		ui.text(right+Vector2(0,284),"山泉停流，去溪对岸查清回水铜管的状况。",22,PAPER,false,false,cw)
		ui.text(right+Vector2(0,330),"蓝点是你，金线通往目标。上北下南，左西右东。",22,PAPER,false,false,cw)
		ui.text(right+Vector2(0,376),"金线绕远时，留意附近的浅槽和木桥。",22,PAPER,false,false,cw)
		ui.text(right+Vector2(0,472),task_info[2],22,ui.JADE,false,false,cw)
		ui.button(right+Vector2(cw/2,617),cw,"记住路线，回到旅途","close",true,70)
		return
	var cards=["story","quest"]
	if g.s.hunt_state!="": cards.append("hunt")
	if m.team!="": cards.append("team")
	var h=260.0/cards.size()
	h=minf(89,h)
	var top=177+(260-cards.size()*h)/2
	for id in cards:
		var empty=id=="quest" and m.commission==""
		var caption="去公会接委托" if empty else goal(g,id)[0]
		choose(ui,Rect2(right+Vector2(0,top),Vector2(cw,h-8)),id,caption,id==k,"atlas_orders" if empty else "atlas_"+id)
		top+=h
	ui.text(right+Vector2(0,456),"追踪人物",22,TINT.person)
	ui.text(right+Vector2(114,456),"点头像切换路线",19,ui.PALE)
	var stride=(cw+10)/5.0
	ui.game.board.pager(ui,right+Vector2(cw-81,454))
	var ids=ui.game.board.page_ids()
	for j in ids.size():
		var who=ids[j]
		var r=Rect2(right+Vector2(j*stride,484),Vector2(stride-10,87))
		var active=k=="person" and m.track==who
		ui.box(r,Color("3d4259") if active else Color("203f49"),12,TINT.person if active else Color("395a64"),3 if active else 1)
		ui.game.board.portrait(ui,who,r.get_center()-Vector2(0,13),22)
		ui.text(r.get_center()+Vector2(0,26),g.guild.tag(who),20,TINT.person if active else PAPER,true)
		ui.hits.append([r,"atlas_"+who])
	var clear=k=="person" or g.s.get("navigation","auto")!="auto"
	if clear: ui.button(right+Vector2(cw*0.22,622),cw*0.44,"取消追踪" if k=="person" else "取消手动追踪","atlas_clear")
	ui.button(right+Vector2(cw*0.73 if clear else cw/2,622),cw*0.54 if clear else cw,"沿此路线出发" if clear else "回到旅途","close",true,69)
