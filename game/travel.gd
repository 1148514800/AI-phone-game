extends RefCounted
const Vault = preload("res://vault.gd")
const HOME = Vector2(39,120)
const DESK = Vector2(35,118)
const CAMP = Vector2(42,118)
var vault
var s: Dictionary
signal notice(message, sound)

# Scheduling belongs to the current journey, never to its serialized state.
# Urgent requests and transactions always take precedence over background work.
const WORLD_INTERVAL=4.0
const TRAVEL_INTERVAL=10.0
var save_next=false
var world_dirty=false
var checkpoint=0.0
var retry_in=0.0

func body(at,health):
	return {"pos":at,"hp":health,"look":Vector2.DOWN,"walk":false,"swing":0.0,"cast":0.0,"hurt":0.0,"cd":0.0}

func _init(path = "user://journey"):
	vault = Vault.new(path)
	s = vault.restore()
	if s.is_empty():
		s = fresh()
	# Additive schema migration. No reset of unique items, learned history or time.
	var legacy=s.schema==1
	s.merge({"skills":["fire"],"spell_cd":0.0,"spell_total":1.0,"missiles":[],"effects":[],
		"power":0,"tips":{},"task_id":"","task_time":0.0,"ai_cool":0.0,"readings":{},
		"trip":1,"answered":false,"hunt":0,"hunt_state":"","hunt_target":"","field_kit":false,
		"save_hint":legacy,"retreat_dispute":false,"seen_sites":{},"story11":false})
	s.merge({"in_field":s.p.pos.y<110,"warned_outside":false,"task_start":s.clock})
	s.merge({"retreat_armed":s.p.hp>s.limit and s.x.hp>s.limit})
	s.schema=2
	if legacy:
		s.answered=false
		s.retreat_dispute=s.conflict=="没能及时撤回"
		if s.retreat_dispute: s.conflict=""

func fresh():
	return {"world":Crypto.new().generate_random_bytes(12).hex_encode(),"schema":2,"clock":0.0,
	"p":body(HOME,100),"x":body(CAMP,82),"energy":100.0,"water":3,"food":3,"pack":[],
	"desk":[],"xia_pack":[],"events":[],"done":{},"trust":0,"conflict":"","joined":false,
	"mode":"idle","pledge":"","limit":35,"warned":false,"plan":1,"loot":{},"monsters":[],
	"trough":{},"ice":{},"shots":[],"roll":0.0,"dash":Vector2.DOWN,"dodge":0.0,
	"channel":0.0,"lever":"","upgrade":"","took":false,"paid":false,"sample":false,
	"share":false,"caught":false,"owned":false,"expedition":0,"route":"","rank":0}

func together(distance=5.0):
	return s.joined and s.x.hp>0 and in_reach(s.x.pos,distance)

func in_reach(pos,distance):
	return s.p.pos.distance_to(pos)<=distance

func close_trip(dead=false):
	if s.joined and s.warned and not s.answered and s.warned_outside:
		s.trust+=-1 if dead else 1
		s.retreat_dispute=dead
		record("pledge%d"%s.trip,"没能及时撤回" if dead else "兑现了撤退约定",true)
	if s.in_field or s.warned:
		s.trip+=1
		s.plan+=1
	s.warned=false
	s.warned_outside=false
	s.in_field=false
	s.answered=false
	s.retreat_armed=false

func record(id,what,seen=false,where=null):
	s.events.append({"id":id,"time":int(s.clock),"pos":(s.p.pos if where==null else where).round(),"text":what,"xia":seen})

func _write_snapshot():
	# A successful manual save, transaction or lifecycle save includes every
	# outstanding change. Only acknowledge those requests after publication.
	if not vault.write(s): return false
	save_next=false
	world_dirty=false
	checkpoint=0.0
	retry_in=0.0
	return true

func autosave(dt):
	checkpoint+=dt
	# A busy village cannot postpone the deadline. Quiet travel keeps its
	# ten-second heartbeat. A new journey gets a first generation immediately.
	if not save_next:
		if retry_in>0:
			retry_in-=dt
			if retry_in>0: return
		elif vault.seq>0 or vault.folder=="":
			var interval=WORLD_INTERVAL if world_dirty else TRAVEL_INTERVAL
			if checkpoint+0.000001<interval: return
	if not save():
		# Keep the request pending without hammering a full drive every frame.
		# A new urgent event still bypasses this delay.
		save_next=false
		retry_in=1.0

func commit(before,id,msg,seen=false,where=null):
	if not id.is_empty():
		if s.done.has(id):
			s = before
			return false
		s.done[id] = true
		record(id,msg,seen,where)
	if not _write_snapshot():
		s = before
		notice.emit("保存失败，操作已撤回。请检查空间后重试。","")
		return false
	notice.emit(msg,"success")
	return true

func save():
	if not _write_snapshot():
		notice.emit("保存失败，请检查存储空间","")
		return false
	return true

func meet(share: bool,limit: int):
	if s.sample and not s.paid:
		notice.emit("先交接本次样本，之后可以重新约定。","")
		return false
	if s.get("market",{}).get("team","")!="" or s.joined or not in_reach(s.x.pos,2.5) or s.x.hp<=0 or s.p.hp<=0:
		return false
	if s.get("decline_until",0.0)>s.clock or (s.has("folk") and s.folk.xia.get("refuse",0.0)>s.clock):
		notice.emit("夏芒刚决定休整，稍后再邀她。","")
		return false
	if s.trust<0 and not share:
		notice.emit("夏芒想先把上次的分歧说清。请约定共同署名。","")
		return false
	var before = s.duplicate(true)
	s.expedition+=1
	s.joined=true
	if s.has("folk"): call("cancel_solo")
	s.plan+=1
	s.warned=false
	s.warned_outside=false
	s.answered=false
	s.task_id=""
	s.task_time=0.0
	s.ai_cool=0.0
	s.mode="follow"
	s.limit=limit
	s.retreat_armed=s.p.hp>limit and s.x.hp>limit
	s.pledge="共同署名" if share else "样本归驿"
	var note="与夏芒继续勘察山谷" if s.paid else "夏芒同行 · %s · 体力 %d 时提醒"%[s.pledge,limit]
	return commit(before,"team%d"%s.expedition,note,true)

func at_desk():
	return s.p.hp>0 and in_reach(DESK,2.4)

func finish(share):
	if not at_desk() or not s.sample or s.paid or not "frost" in s.pack:
		return false
	if s.joined and not together(3.5):
		notice.emit("等夏芒回到身边再交接。可在伙伴页召回。","")
		return false
	if share and not s.joined:
		return false
	var prev = s.duplicate(true)
	close_trip()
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
