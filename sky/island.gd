extends RefCounted
# Original faceted meshes. Static scenery is batched by primitive and palette.
var economy=false
var cache={}
var groups={}
var root
var random=RandomNumberGenerator.new()
const DARK="233047"
const RED="da483b"
const GOLD="ffd476"
const TEAL="20546a"
const WHITE="fff2d9"

func model(kind,col):
	var key=kind+col
	if cache.has(key): return cache[key]
	var m
	match kind:
		"box": m=BoxMesh.new()
		"ball":
			m=SphereMesh.new()
			m.radial_segments=6 if economy else 8
			m.rings=3 if economy else 4
		_:
			m=CylinderMesh.new()
			m.height=1
			m.top_radius={"roof":0.16,"cone":0.01,"pole":0.5,"skirt":0.32}.get(kind,0.5)
			m.bottom_radius=0.5
			m.radial_segments=4 if kind=="roof" else 8
	var material=StandardMaterial3D.new()
	material.albedo_color=Color(col)
	material.roughness=0.94
	if economy or col in [GOLD,"78ffff","ffeaa4"]:
		material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.material=material
	cache[key]=m
	return m

func part(p,kind,col,at,size,rot=Vector3.ZERO):
	var a=MeshInstance3D.new()
	p.add_child(a)
	a.mesh=model(kind,col)
	a.position=at
	a.rotation=rot
	a.scale=size
	return a

func add(kind,col,at,size,rot=Vector3.ZERO):
	var mesh=model(kind,col)
	if mesh not in groups: groups[mesh]=[]
	groups[mesh].append(Transform3D(Basis.from_euler(rot).scaled_local(size),at))

var sections=[]
func bake(center=null,extent=Vector2.ZERO):
	var nodes=[]
	for m in groups:
		var batch=MultiMesh.new()
		batch.transform_format=MultiMesh.TRANSFORM_3D
		batch.mesh=m
		batch.instance_count=groups[m].size()
		for i in batch.instance_count: batch.set_instance_transform(i,groups[m][i])
		var node=MultiMeshInstance3D.new()
		root.add_child(node)
		node.multimesh=batch
		nodes.append(node)
	if center!=null: sections.append([center,extent,nodes])
	groups.clear()

func tree(p,scale_,pink):
	add("skirt","704650",p+Vector3.UP*1.38*scale_,Vector3(.5,3,.5)*scale_)
	if pink:
		for i in 5:
			var pos=Vector3(sin(i*2.4)*1.6,2.7+i*.36,cos(i*2.4))*scale_
			add("ball",["d75481","f88da0","ffbbbd"][i%3],p+pos,Vector3(3.8,2,3)*scale_)
			add("pole","704650",p+pos*.6,Vector3(.27,2.7,.27)*scale_,Vector3(0,0,-.5*sign(pos.x)))
	else:
		for i in 3:
			add("cone",["155468","287672","479276"][i],p+Vector3.UP*(2.5+i*1.18)*scale_,Vector3(3.6-i*.6,3.8,3.6-i*.6)*scale_)

func lantern(p):
	add("box",DARK,p+Vector3.UP*.52,Vector3(.23,1,.23))
	add("box",RED,p+Vector3.UP*.94,Vector3(.61,.1,.61))
	add("box",GOLD,p+Vector3.UP*1.2,Vector3(.47,.48,.47))
	add("roof",DARK,p+Vector3.UP*1.56,Vector3(1.2,.32,1.2),Vector3(0,PI/4,0))
	add("ball",GOLD,p+Vector3.UP*1.76,Vector3.ONE*.16)

func gate(p):
	for i in [-1,1]:
		var q=p+Vector3.RIGHT*i*3.0
		add("pole",RED,q+Vector3.UP*2.9,Vector3(.51,5.8,.51))
		add("pole",DARK,q+Vector3.UP*.63,Vector3(.59,1.28,.59))
		for y in [1.26,4.15,5.36]: add("pole",GOLD,q+Vector3.UP*y,Vector3(.61,.12,.61))
		add("box",DARK,p+Vector3(4.5*i,5.99,0),Vector3(2.2,.3,.92),Vector3(0,0,i*.21))
		add("ball",GOLD,p+Vector3(2.35*i,3.62,0),Vector3(.5,.69,.5))
		add("pole",DARK,p+Vector3(2.35*i,4.11,0),Vector3(.04,.5,.04))
	for y in [4.5,5.51]:
		add("box",RED,p+Vector3.UP*y,Vector3(8.8,.34,.48))
	add("box",DARK,p+Vector3.UP*5.78,Vector3(7.2,.33,.91))
	add("box",GOLD,p+Vector3.UP*4.99,Vector3(.83,1.22,.53))
	add("box",TEAL,p+Vector3.UP*4.99,Vector3(.68,1.09,.55))
	add("box",GOLD,p+Vector3(0,5,.32),Vector3(.32,.32,.06),Vector3(0,0,.78))
	for i in 9: add("box",WHITE,p+Vector3((i-4)*.52,4+abs(i-4)*.062,0),Vector3(.13,.48,.07),Vector3(0,0,.32))

func hall(p,n):
	add("box",DARK,p+Vector3.UP*.18,Vector3(6.5,.4,5.2))
	for i in n:
		var b=p+Vector3.UP*i*2.45
		var w=5.4-i*.62
		add("box","a53c37",b+Vector3.UP*1.52,Vector3(w,2.48,w*.68))
		for k in 5:
			add("box",GOLD if k!=2 else DARK,b+Vector3((k-2)*w/5,1.52,w*.346),Vector3(w*.13,1.64,.18))
		for j in 2:
			add("roof",TEAL if j else DARK,b+Vector3.UP*(3.25+j*.23),Vector3(w+2.5-j*.2,1.55,w+2.5-j*.2)*Vector3(1.4,1,1.15),Vector3(0,PI/4,0))
	add("cone",GOLD,p+Vector3.UP*(n*2.45+2.1),Vector3(.43,2.2,.43))

func build(scene,g):
	root=scene
	random.seed=184
	var env=Environment.new()
	env.background_mode=Environment.BG_SKY
	env.sky=Sky.new()
	var sky=ProceduralSkyMaterial.new()
	sky.sky_top_color=Color("3981ca")
	sky.sky_horizon_color=Color("ffe8c6")
	sky.sky_curve=.22
	sky.ground_horizon_color=Color("ffd8a8")
	env.sky.sky_material=sky
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("e4e7ff")
	env.ambient_light_energy=.68
	env.fog_enabled=true
	env.fog_light_color=Color("cbe5f6")
	env.fog_density=.006
	var world=WorldEnvironment.new()
	scene.add_child(world)
	world.environment=env
	var light=DirectionalLight3D.new()
	light.rotation_degrees=Vector3(-52,-35,0)
	light.light_color=Color("ffe4bf")
	light.light_energy=1.15
	scene.add_child(light)
	add("box","2fa9b7",Vector3(0,-1.34,0),Vector3(420,.2,420))
	for i in (20 if economy else 54):
		var angle=TAU*i/(20 if economy else 54)
		var p=Vector3(cos(angle),0,sin(angle))*random.randf_range(108,145)
		var h=random.randf_range(5,24)
		add("cone","478194" if i%2 else "59799e",p+Vector3.UP*(h*.5-2),Vector3(22,h,22))
		if h>15: add("cone","f7ebea",p+Vector3.UP*(h*.87-2),Vector3(6,.27*h,6))
		add("ball","fff2ec",p+Vector3.UP*random.randf_range(14,31),Vector3(random.randf_range(8,22),2.7,7))
	land(g)
	bake()

func person(p,coat,hero):
	var a=Node3D.new()
	root.add_child(a)
	a.position=p
	var body=Node3D.new()
	a.add_child(body)
	part(body,"skirt",coat,Vector3(0,.87,0),Vector3(.75,.75,.59))
	part(body,"pole",DARK,Vector3(0,.87,0),Vector3(.72,.14,.58))
	part(body,"box",GOLD,Vector3(0,.88,-.28),Vector3(.17,.14,.05))
	var hair="472e3e" if hero else "283558"
	part(body,"ball","ffcca0",Vector3(0,1.57,0),Vector3(.75,.77,.71))
	part(body,"ball",hair,Vector3(0,1.75,.065),Vector3(.88,.65,.84))
	part(body,"ball",hair,Vector3(0,1.59,.21),Vector3(.82,.74,.53))
	part(body,"ball",hair,Vector3(0,2.03,.21),Vector3(.41,.38,.42))
	part(body,"pole",GOLD,Vector3(0,1.93,.21),Vector3(.38,.1,.39))
	part(body,"pole",RED,Vector3(0,1.27,0),Vector3(.72,.2,.67))
	part(body,"box",RED,Vector3(-.24,1.15,.42),Vector3(.19,.14,.8),Vector3(.32,-.29,0))
	part(body,"box",coat,Vector3(0,.89,.33),Vector3(.7,.79,.08),Vector3(-.29,0,0))
	part(body,"box",GOLD,Vector3(0,1,.37),Vector3(.18,.18,.06),Vector3(-.29,0,.78))
	var joints=[]
	for i in [-1,1]:
		part(body,"ball",DARK,Vector3(i*.142,1.55,-.323),Vector3(.085,.142,.061))
		part(body,"ball",hair,Vector3(i*.34,1.59,-.13),Vector3(.14,.51,.24))
		var leg=Node3D.new()
		body.add_child(leg)
		leg.position=Vector3(.18*i,.59,0)
		part(leg,"pole",DARK,Vector3(0,-.27,0),Vector3(.23,.5,.23))
		part(leg,"box","674438",Vector3(0,-.5,-.025),Vector3(.26,.18,.37))
		var arm=Node3D.new()
		body.add_child(arm)
		arm.position=Vector3(.39*i,1.16,0)
		part(arm,"skirt",coat,Vector3(0,-.22,0),Vector3(.28,.5,.32))
		part(arm,"ball","ffcca0",Vector3(0,-.51,0),Vector3.ONE*.22)
		if i==1 and hero:
			part(arm,"box",GOLD,Vector3(0,-.51,-.16),Vector3(.32,.09,.12))
			part(arm,"box","b8eeff",Vector3(0,-.51,-.73),Vector3(.13,.054,1.1))
		joints.append_array([leg,arm])
	part(a,"pole","526448",Vector3(0,.035,0),Vector3(.94,.013,.62))
	return [a,body,joints]

const C=preload("res://coast.gd")
var blockers=[]
static func height(p):
	return 3.85*smoothstep(113,95,p.y)+.42*smoothstep(173,183,p.x)

static func project(p):
	return Vector3((p.y-107)*1.95,height(p),(163-p.x)*1.95)

func land(g):
	var m=g.map
	for x in range(124,196):
		for y in range(83,126):
			var q=Vector2i(x,y)
			var v=Vector2(q)
			var p=project(v)
			if x<132 and (abs(y-118)>3 or x<125): continue
			var deck=m.bridges.has(q) or x<132
			if not m.open(v):
				if m.water.has(q) and random.randf()<.014:
					add("ball","64ced1",p*Vector3(1,0,1)+Vector3.DOWN*1.21,Vector3(3,.2,.8))
				continue
			var path=m.roads.has(q) or deck
			var col=("bc7853" if x%2 else "d79762") if deck else ("f5ce8e" if path else ["8dbf72","95c875","90c37b"][posmod(13*x+y,3)])
			var h=height(v)+1.42
			add("box",col,p-Vector3.UP*h*.5,Vector3(1.96,h,1.96))
			if deck and (x+y)%4==0 and (not m.open(v+Vector2.RIGHT) or not m.open(v+Vector2.DOWN)):
				add("pole",DARK,p+Vector3(.68,.22,.68),Vector3(.18,1,.18))
				add("ball",GOLD,p+Vector3(.68,.81,.68),Vector3.ONE*.28)
			if path: continue
			if random.randf()<.13: add("ball","ffedbf",p+Vector3.UP*.12,Vector3(.55,.26,.34))
			if not m.open(v+Vector2.LEFT) and random.randf()<(.14 if economy else .32) and not m.roads.has(q+Vector2i(1,0)) and not m.walls.has(q+Vector2i(1,0)):
				var canopy=p+Vector3(0,0,2.43)
				if m.water.has(Vector2i(x-1,y)):
					add("ball","85af68",canopy-Vector3.UP*.72,Vector3(3,1.5,3))
					tree(canopy,random.randf_range(.56,.88),y>101)
					blockers.append(canopy)
	bake()
	for pair in [[150,114],[156,112],[160,118],[170,114],[187,89],[183,114]]:
		var p=project(Vector2(pair[0],pair[1]))
		var n=3 if pair[0]==187 else 1
		for k in n:
			var b=p+Vector3.UP*k*2.3
			var deep=5.3-k*.8
			add("box",DARK,b+Vector3.UP*1.16,Vector3(1.86,2.44,deep))
			for side in [-1,1]:
				add("box","f8cc91",b+Vector3(side*.94,1.47,0),Vector3(.04,1.26,deep-.2))
				for j in 6:
					add("box","a54636",b+Vector3(side,1.2,(j-2.5)*(deep-.12)/5),Vector3(.12,2.5,.17))
			for sign_ in [-1,1]:
				add("box",TEAL,b+Vector3(sign_*.71,2.96,0),Vector3(2.18,.41,deep+1.2),Vector3(0,0,-sign_*.45))
				add("pole",GOLD,b+Vector3(sign_*1.22,2.04,deep*.43),Vector3(.43,.7,.43))
		add("box",GOLD,p+Vector3.UP*(n*2.3+1.16),Vector3(.25,.26,6.22))
		bake(p,Vector2(2.45,3.8))
	for key in ["port","pool","cache","trade","loom","well","first","second","sail"]:
		var p=project(C.at(key))
		if key in ["first","second","sail"]:
			bake()
			var gate_at=p+Vector3(0,0,-2.1)
			gate(gate_at)
			bake(gate_at,Vector2(4.5,.78))
		else:
			lantern(p+Vector3.RIGHT*1.38)
			add("box",RED,p+Vector3(-1.51,1.52,0),Vector3(.06,3.1,.06))
			add("box","fff4de",p+Vector3(-1.5,2.28,0),Vector3(.07,1.48,.71))
			add("box","de575c",p+Vector3(-1.5,2.26,0),Vector3(.1,.38,.38),Vector3(.72,0,0))
		for j in 16:
			add("box",GOLD,p+Vector3(cos(j*PI/8)*1.23,.07,sin(j*PI/8)*1.23),Vector3(.14,.09,.14))
	for i in 8:
		var p=project(Vector2(169+i%4,119+int(i/4)))
		add("cone","ffefeb",p+Vector3.UP*.38,Vector3(1.65,.85,1.51))
	for p in [Vector3(29,-1.2,23),Vector3(40,-1.2,8),Vector3(31,-1.2,-33)]:
		add("skirt","853e33",p+Vector3.UP*.31,Vector3(3,1.25,7))
		add("pole",DARK,p+Vector3.UP*3,Vector3(.18,6,.18))
		add("box",WHITE,p+Vector3.UP*3.7,Vector3(.11,3.8,3.5))
		add("box",RED,p+Vector3.UP*4,Vector3(.13,1,1),Vector3(.8,0,0))
