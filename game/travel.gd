extends RefCounted
const Vault = preload("res://vault.gd")
const HOME = Vector2(39,120)
const DESK = Vector2(35,118)
const CAMP = Vector2(42,118)
var vault
var s: Dictionary
signal notice(message, sound)

func body(at,health):
	return {"pos":at,"hp":health,"look":Vector2.DOWN,"walk":false,"swing":0.0,"cast":0.0,"hurt":0.0,"cd":0.0}

func _init(path = "user://journey"):
	vault = Vault.new(path)
	s = vault.restore()
	if s.is_empty():
		s = fresh()

func fresh():
	return {"world":Crypto.new().generate_random_bytes(12).hex_encode(),"schema":1,"clock":0.0,
	"p":body(HOME,100),"x":body(CAMP,82),"energy":100.0,"water":3,"food":3,"pack":[],
	"desk":[],"xia_pack":[],"events":[],"done":{},"trust":0,"conflict":"","joined":false,
	"mode":"idle","pledge":"","limit":35,"warned":false,"plan":1,"loot":{},"monsters":[],
	"trough":{},"ice":{},"shots":[],"roll":0.0,"dash":Vector2.DOWN,"dodge":0.0,
	"channel":0.0,"lever":"","upgrade":"","took":false,"paid":false,"sample":false,
	"share":false,"caught":false,"owned":false,"expedition":0,"route":"","rank":0}

func together(distance=5.0):
	return s.joined and s.x.hp>0 and s.x.pos.distance_to(s.p.pos)<=distance

func record(id,what,seen=false,where=null):
	s.events.append({"id":id,"time":int(s.clock),"pos":(s.p.pos if where==null else where).round(),"text":what,"xia":seen})

func commit(before,id,msg,seen=false,where=null):
	if not id.is_empty():
		if s.done.has(id):
			s = before
			return false
		s.done[id] = true
		record(id,msg,seen,where)
	if not vault.write(s):
		s = before
		notice.emit("保存失败，操作已撤回。请检查空间后重试。","")
		return false
	notice.emit(msg,"success")
	return true

func save():
	if not vault.write(s):
		notice.emit("保存失败，请检查存储空间","")
		return false
	return true

func meet(share: bool,limit: int):
	if s.sample and not s.paid:
		notice.emit("先交接本次样本，之后可以重新约定。","")
		return false
	if s.joined or s.x.pos.distance_to(s.p.pos)>2.5 or s.x.hp<=0:
		return false
	if s.trust<0 and not share:
		notice.emit("夏芒想先把上次的分歧说清。请约定共同署名。","")
		return false
	var before = s.duplicate(true)
	s.expedition+=1
	s.joined=true
	s.plan+=1
	s.warned=false
	s.mode="follow"
	s.limit=limit
	s.pledge="共同署名" if share else "样本归驿"
	var note="与夏芒约定继续勘察山谷" if s.paid else "与夏芒约定查清支渠，%s，体力低于%d提醒撤退"%[s.pledge,limit]
	return commit(before,"team%d"%s.expedition,note,true)

func at_desk():
	return s.p.pos.distance_to(DESK)<2.5

func finish(share):
	if not at_desk() or not s.sample or s.paid or not "frost" in s.pack:
		return false
	if s.joined and not together(3.5):
		notice.emit("等夏芒回到身边再交接。可在伙伴页召回。","")
		return false
	if share and not s.joined:
		return false
	var prev = s.duplicate(true)
	s.pack.erase("frost")
	s.share=share
	if share:
		s.xia_pack.append("frost")
	else:
		s.desk.append("frost")
	if s.joined:
		if share==(s.pledge=="共同署名"):
			s.trust+=2
			s.conflict=""
		else:
			s.trust-=2
			s.conflict="署名与约定不符"
	s.rank+=1
	s.paid=true
	s.food+=2
	s.plan+=1
	var msg="共同署名，夏芒收下霜晶" if share else "霜晶已存驿站，调查归档"
	if not commit(prev,"settled",msg+"，获得两份干粮与术式研习资格",s.joined):
		return false
	# Keep two copies of the irreversible exchange where space permits.
	save()
	return true
