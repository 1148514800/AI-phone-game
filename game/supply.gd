extends RefCounted
# A posting earmarks goods and money. Signing takes both out of circulation.
# During pickup the crate is at the source, during carry it belongs to the order.
const SITES={"home":Vector2(35,118),"smith":Vector2(112,118),"tutor":Vector2(121,109)}
const NAMES={"home":"折枝驿","smith":"灯河铁铺","tutor":"铃禾书坊"}
const OWNERS={"home":"陶茵","smith":"岚铎","tutor":"铃禾"}
const GOODS={"ore":"矿石","type":"铜活字","book":"术书","meal":"行粮"}
const ROUTES={
	"ore":{"src":"home","dst":"smith","unit":2,"fee":4},
	"type":{"src":"smith","dst":"tutor","unit":3,"fee":2},
	"book":{"src":"tutor","dst":"home","unit":4,"fee":4},
	"meal":{"src":"home","dst":"smith","unit":1,"fee":3}}
const INITIAL={
	"home":{"ore":4,"type":0,"book":0,"meal":6},
	"smith":{"ore":0,"type":2,"book":0,"meal":0},
	"tutor":{"ore":0,"type":0,"book":2,"meal":0}}
const ZERO={"ore":0,"type":0,"book":0,"meal":0}
const PURSE=48
const RESERVE=2048
const CAPITAL=RESERVE+3*PURSE
const CASH_CAP=64
const STOCK_FOR_LOCALS=24
const CAP=8
const LOT=2
const PERIOD=36.0
const COURIERS=preload("res://registry.gd").OWNERS

func setup(g):
	if g.s.has("econ"):
		# A 4.0 courier never agreed to a deadline. Grant the full first
		# period once, including saves of the trade ledger on its own.
		if not g.s.econ.has("lease"):
			g.s.econ.lease=1
			for o in g.s.econ.orders:
				if "player" in o.crew: o.since=g.s.clock
		return
	var e={"lease":1,"shops":{},"orders":[],"log":[],"seq":0,"cancelled":0,"loads":0,"returned":0,"next":g.s.clock+PERIOD,
		"residents":RESERVE,"dues":0,"shifts":0,"made":ZERO.duplicate(),"used":ZERO.duplicate(),
		"sent":ZERO.duplicate(),"value":ZERO.duplicate(),"lessons":0,"meals":0,"short":[]}
	for site in SITES:
		e.shops[site]={"stock":INITIAL[site].duplicate(),"cash":PURSE,
			"sales":0,"purchases":0,"local":0,"wages":0,"unsold":0}
	g.s.econ=e
	_post(g)

func _log(g,line):
	var rows=g.s.econ.log
	rows.push_front({"at":g.s.clock,"text":line})
	if rows.size()>48: rows.pop_back()
	g.save_next=true

func order(g,oid):
	for o in g.s.econ.orders:
		if o.id==oid: return o
	return {}

# The destination bids more for its last crate, less for a full source bin.
# Once listed, a quote is fixed across changes in demand and across reloads.
static func _unit(good,supply,demand):
	return maxi(1,ROUTES[good].unit+int(demand==0)-int(supply>=6))

func quote(g,site,good):
	if good not in ROUTES or ROUTES[good].dst!=site: return 0
	var shops=g.s.econ.shops
	return _unit(good,shops[ROUTES[good].src].stock[good],shops[site].stock[good])

func available(g,site,good):
	var e=g.s.econ
	var n=e.shops[site].stock[good]
	for o in e.orders:
		if o.stage=="open" and o.src==site and o.good==good: n-=o.qty
	return n

static func _reserved(e,site,open):
	var n=0
	for o in e.orders:
		if o.dst==site and (o.stage=="open")==open: n+=o.price+o.fee
	return n

static func _room(e,site,good):
	# A cancellation must always have space to unload at the sender.
	var left=CAP-e.shops[site].stock[good]
	for o in e.orders:
		if o.good==good and (o.dst==site or (o.src==site and o.stage!="open")): left-=o.qty
	return left

func _post(g):
	var e=g.s.econ
	var short=[]
	for good in ROUTES:
		if e.orders.any(func(o):return o.good==good): continue
		var r=ROUTES[good]
		var n=e.shops[r.src].stock[good]
		var d=e.shops[r.dst]
		if n<LOT or d.stock[good]>LOT: continue
		var price=LOT*_unit(good,n,d.stock[good])
		if d.cash-_reserved(e,r.dst,true)<price+r.fee:
			short.append(good)
			if good not in e.short: _log(g,"%s周转不足，暂缓收%s"%[NAMES[r.dst],GOODS[good]])
			continue
		e.seq+=1
		e.orders.append({"id":e.seq,"src":r.src,"dst":r.dst,"good":good,"qty":LOT,
			"price":price,"fee":r.fee,"supply":n,"demand":d.stock[good],
			"crew":[],"stage":"open","since":g.s.clock})
		_log(g,"#%d %s求购%s×%d，货款%d、运费%d铢"%[e.seq,NAMES[r.dst],GOODS[good],LOT,price,r.fee])
	e.short=short

static func _crew_ok(crew):
	if not crew is Array or crew.size() not in [1,2]: return false
	if "player" in crew and crew.size()!=1: return false
	for id in crew:
		if id not in COURIERS or crew.count(id)!=1: return false
	return true

static func _terms(o):
	if not o is Dictionary or o.get("good") not in ROUTES: return false
	var r=ROUTES[o.good]
	for key in ["id","qty","price","fee","supply","demand"]:
		if not o.get(key) is int: return false
	if o.get("src")!=r.src or o.get("dst")!=r.dst or o.qty!=LOT or o.fee!=r.fee: return false
	if o.supply<LOT or o.supply>CAP or o.demand<0 or o.demand>LOT: return false
	if o.price!=LOT*_unit(o.good,o.supply,o.demand): return false
	if o.get("stage")=="open": return o.get("crew")==[]
	return o.get("stage") in ["pickup","carry"] and _crew_ok(o.get("crew"))

func claim(g,oid,crew):
	var o=order(g,oid)
	if not _terms(o) or o.stage!="open" or not _crew_ok(crew): return false
	var e=g.s.econ
	for id in crew:
		for other in e.orders:
			if id in other.crew: return false
	var src=e.shops[o.src]
	var dst=e.shops[o.dst]
	if src.stock[o.good]<o.qty or dst.cash<_reserved(e,o.dst,true) or _room(e,o.dst,o.good)<0: return false
	src.stock[o.good]-=o.qty
	dst.cash-=o.price+o.fee
	o.crew=crew.duplicate()
	o.stage="pickup"
	o.since=g.s.clock
	_log(g,"#%d %s承运，封存%s×%d、托管%d铢"%[oid,g.guild.tag(crew[0]),GOODS[o.good],o.qty,o.price+o.fee])
	return true

func _present(g,o,at):
	for id in o.crew:
		var a=g.s.p if id=="player" else g.guild.actor(g.s,id)
		if a.hp<=0 or a.pos.distance_to(at)>(2.4 if id==o.crew[0] else 4.5) or not g.clear(a.pos,at): return false
	return true

func pickup(g,oid):
	var o=order(g,oid)
	if not _terms(o) or o.stage!="pickup" or ("player" in o.crew and not left(g,o)) or not _present(g,o,SITES[o.src]): return false
	o.stage="carry"
	o.since=g.s.clock
	g.s.econ.loads+=1
	_log(g,"#%d %s从%s提走%s×%d"%[oid,g.guild.tag(o.crew[0]),NAMES[o.src],GOODS[o.good],o.qty])
	return true

# Excess receipts pay local wages. Include escrow in the ceiling, so returns
# to the buyer can never exceed the cap or depend on a later order.
static func _credit(e,site,amount):
	var shop=e.shops[site]
	shop.cash+=amount
	var excess=maxi(0,shop.cash+_reserved(e,site,false)-CASH_CAP)
	shop.cash-=excess
	shop.wages+=excess
	e.residents+=excess

func deliver(g,oid):
	var o=order(g,oid)
	if not _terms(o) or o.stage!="carry" or ("player" in o.crew and not left(g,o)) or not _present(g,o,SITES[o.dst]): return false
	var e=g.s.econ
	if _room(e,o.dst,o.good)<0: return false
	e.shops[o.dst].stock[o.good]+=o.qty
	e.sent[o.good]+=o.qty
	if o.good=="ore" and _in_station(e):
		e.tide512.sent+=1
		_log(g,"运单#%d 的矿里有一块夜潮矿，已入铁铺"%oid)
	e.value[o.good]+=o.price
	_credit(e,o.src,o.price)
	g.society.pay(g,o)
	e.orders.erase(o)
	_log(g,"#%d %s收%s×%d，付%s%d、运费%d铢"%[oid,NAMES[o.dst],GOODS[o.good],o.qty,OWNERS[o.src],o.price,o.fee])
	return true

func cancel(g,oid):
	var o=order(g,oid)
	if not _terms(o) or o.stage=="open": return false
	var e=g.s.econ
	e.shops[o.src].stock[o.good]+=o.qty
	e.shops[o.dst].cash+=o.price+o.fee
	if o.stage=="carry": e.returned+=1
	e.orders.erase(o)
	e.cancelled+=1
	_log(g,"#%d 撤单，退还%s×%d和%d铢"%[oid,GOODS[o.good],o.qty,o.price+o.fee])
	return true

# The caller debits the traveller and grants the actual purchase in the
# same game transaction. A regular lesson never substitutes for field notes.
func sale(g,who,site,item,amount):
	if who not in COURIERS or site not in SITES or not amount is int: return false
	if amount!={"home":1,"smith":4,"tutor":3}[site]: return false
	var e=g.s.econ
	var shop=e.shops[site]
	var extra=""
	match site:
		"home":
			if item not in ["meal","rest"]: return false
			if item=="meal":
				if available(g,site,"meal")<2: return false
				shop.stock.meal-=2
				e.meals+=2
				extra="，售粮两份"
		"smith":
			if item not in ["blade","guard","trail"]: return false
			if shop.stock.meal>0:
				shop.stock.meal-=1
				e.used.meal+=1
				if who=="player": g.s.food+=1
				else: g.s.folk[who].rations+=1
				extra="，赠行粮一份"
		"tutor":
			if item not in g.study.NAMES: return false
			if available(g,site,"book")>0 and item in g.study.skills(g,who) and g.study.profile(g,who).xp.get(item,0)<g.study.NEED:
				shop.stock.book-=1
				e.lessons+=1
				g.study.practice(g,who,item)
				extra="，用术书练"+g.study.NAMES[item]
	shop.sales+=amount
	_credit(e,site,amount)
	_log(g,"%s收%s%d铢%s"%[NAMES[site],g.guild.tag(who),amount,extra])
	return true

static func _retail(e,site,price):
	# Only residents with enough cash can buy the local share of output.
	if e.residents<price: return false
	e.residents-=price
	e.shops[site].local+=price
	_credit(e,site,price)
	return true

func rations(g):
	var s=g.s
	if s.p.hp<=0 or s.food>5 or s.reach.credit<1 or not g.in_reach(SITES.home,2.4): return false
	var before=s.duplicate(true)
	if not sale(g,"player","home","meal",1): return false
	s.reach.credit-=1
	s.food+=2
	return g.commit(before,"","折枝驿 · 干粮 +2，灯铢 −1")

func purchase(g,site,amount,night_seller=""):
	if site not in ["home","smith"] or not amount is int or amount!=2: return false
	var e=g.s.econ
	var shop=e.shops[site]
	if shop.cash-_reserved(e,site,true)<amount: return false
	if site=="smith":
		if _room(e,"smith","ore")<1: return false
		shop.stock.ore+=1
	elif e.residents<amount: return false
	shop.cash-=amount
	shop.purchases+=amount
	if site=="home": _retail(e,site,amount)
	var what="收矿石一块" if site=="smith" else "收星草，居民买药用去"
	if night_seller!="": what="向"+g.guild.tag(night_seller)+"收夜潮矿一块"
	_log(g,"%s花%d铢%s"%[NAMES[site],amount,what])
	return true

# Personal ore travels with its owner. Keep one piece for the road, and
# leave a traveller's companions and anyone working a field site alone.
func _seller(g,point,buyer=""):
	var s=g.s
	var chosen=""
	var best=1
	for id in g.guild.IDS:
		var f=s.folk[id]
		var units=f.bag.count("tide")
		if units<=best or id==buyer or id in g.guild.pending or f.lost: continue
		if g.party.allied(g,id) or g.currents.held(g,id): continue
		if buyer!="" and (f.trust.get(buyer,0)<0 or s.folk[buyer].trust.get(id,0)<0): continue
		var a=g.guild.actor(s,id)
		if a.hp<=g.party.max_hp(id)-12 or a.hurt>0 or a.pos.distance_to(point)>2.4 or not g.clear(a.pos,point): continue
		chosen=id
		best=units
	return chosen

func _pay_supplier(g,id,buyer,station=false):
	var f=g.s.folk[id]
	f.bag.erase("tide")
	f.study.credit+=2
	f.revision+=1
	f.agenda+=1
	var name=NAMES.home if station else NAMES.smith if buyer=="" else g.guild.tag(buyer)
	g.guild.remember(g,id,"station512" if station else "ore512","卖给"+name+"一块夜潮矿，收2灯铢",buyer)
	g.save_next=true

func _buy_ore(g,id,reason):
	var s=g.s
	if id not in g.guild.IDS or g.party.allied(g,id) or id in g.guild.pending: return false
	var a=g.guild.actor(s,id)
	var f=s.folk[id]
	if a.hp<=0 or a.hurt>0 or "tide" in f.bag or f.study.credit<3: return false
	var seller=_seller(g,a.pos,id)
	if seller=="": return false
	f.study.credit-=2
	f.bag.append("tide")
	f.revision+=1
	f.agenda+=1
	_pay_supplier(g,seller,id)
	g.guild.remember(g,id,"trade",reason+"，付2灯铢向"+g.guild.tag(seller)+"买了一块夜潮矿",seller)
	return true

func buy_for_wound(g,id):
	if id not in g.guild.IDS or g.currents.held(g,id): return false
	if g.guild.actor(g.s,id).hp>g.party.max_hp(id)-12: return false
	return _buy_ore(g,id,"伤口要止血")

# A lone investigator may buy one piece on the way to a site. A revised
# plan or easing pressure leaves it in their bag until a real need arises.
func provision(g):
	var s=g.s
	var c=s.currents
	var e=c.open
	if not e or e.phase!="walk" or e.signed or e.crew.size()!=1 or e.tactic not in ["spell","trace"]: return false
	var id=e.lead
	if id!=e.crew[0] or "tide" in s.folk[id].bag: return false
	var lab=g.currents.lab
	var prior=c.lab.get(id,{}).get(e.k,{})
	var forecast=1+int(e.tactic=="spell")+int(c.stones.get(e.k)=="local")
	forecast+=lab.solo_bonus(g,id,e.k,e.tactic)
	if prior and lab.level(prior): forecast+=1
	if forecast>=g.currents.relief.assessment(g,e.k,e).need: return false
	return _buy_ore(g,id,g.currents.TITLE[e.k]+"要加固")

# One local replacement only when the furnace is starved and the output
# bin has room. Existing freight, including its escrow, stays untouched.
func furnace(g):
	var e=g.s.econ
	var ledger=e.get("tide512",{})
	if ledger.get("bought",0)>ledger.get("cast",0): return false
	if e.shops.smith.stock.ore or e.shifts<=ledger.get("last",0) or _room(e,"smith","type")<1: return false
	var seller=_seller(g,SITES.smith)
	if seller=="" or not purchase(g,"smith",2,seller): return false
	_receipt(g,seller,false)
	return true

# Replace one unit of local mining after a real delivery has freed space.
# No retroactive substitution on a signed manifest. On cancellation the
# tagged unit returns in that same crate. No second purchase until firing.
func station(g):
	var e=g.s.econ
	var h=e.shops.home
	var l=e.get("tide512",{})
	if not e.sent.ore or e.shifts<=l.get("last",0) or l.get("bought",0)>l.get("cast",0): return false
	if h.cash-_reserved(e,"home",true)<2 or _room(e,"home","ore")<1: return false
	if e.orders.any(func(o):return o.good=="ore" and o.stage!="open"): return false
	var seller=_seller(g,SITES.home)
	if seller=="": return false
	h.cash-=2
	h.purchases+=2
	h.stock.ore+=1
	_log(g,"折枝驿付2铢向"+g.guild.tag(seller)+"收夜潮矿一块，随下一批矿车出发")
	_receipt(g,seller,true)
	return true

func _receipt(g,seller,at_home):
	var e=g.s.econ
	if not e.has("tide512"): e.tide512={"bought":0,"cast":0,"last":0,"sellers":{}}
	var ledger=e.tide512
	if at_home:
		ledger.station=ledger.get("station",0)+1
		ledger.sent=ledger.get("sent",0)
		ledger.station_shift=e.shifts
		ledger.previous_ore=e.sent.ore
	ledger.bought+=1
	ledger.last=e.shifts
	ledger.sellers[seller]=ledger.sellers.get(seller,0)+1
	_pay_supplier(g,seller,"",at_home)

static func _in_station(e):
	var l=e.get("tide512",{})
	return l.get("station",0)>l.get("sent",0)

static func _ore_valid(e):
	if not e.has("tide512"): return true
	var l=e.tide512
	if not _counts(l,["bought","cast","last"]) or not l.get("sellers") is Dictionary: return false
	if l.bought<1 or l.last<l.bought or l.last>e.shifts or l.cast>e.used.ore: return false
	if l.has("station") or l.has("sent") or l.has("station_shift") or l.has("previous_ore"):
		if not _counts(l,["station","sent","station_shift","previous_ore"]) or l.station<1 or l.station>l.bought: return false
		if l.station*2>l.previous_ore or l.previous_ore%2 or l.previous_ore>e.sent.ore: return false
		if l.station_shift<l.station or l.station_shift>l.last: return false
		if l.station-l.sent!=int(l.previous_ore==e.sent.ore): return false
		if l.station>l.sent and l.station_shift!=l.last: return false
		if e.made.ore+l.station-int(l.station_shift==e.shifts)>2*e.shifts: return false
	var pending=l.bought-l.cast
	if pending not in [0,1] or l.last==e.shifts and not pending: return false
	if (l.bought-l.get("station",0))*2>e.shops.smith.purchases: return false
	if _in_station(e):
		if not pending or (not e.shops.home.stock.ore and not e.orders.any(func(o):return o.good=="ore" and o.stage!="open")): return false
	elif pending>e.shops.smith.stock.ore: return false
	var n=0
	for id in l.sellers:
		if id not in preload("res://registry.gd").IDS or not l.sellers[id] is int or l.sellers[id]<1 or l.sellers[id]>l.bought: return false
		n+=l.sellers[id]
	return n==l.bought

# The apothecary can take a second, funded offer when Tao's personal copper
# is gone. It uses the station's actual unreserved till and shelf, never
# credits a bag at a distance and never substitutes for a player's quest.
func intake(g,reporter=""):
	var s=g.s
	var e=s.econ
	var h=e.shops.home
	var clinic=e.get("clinic",{})
	if s.market.season<1 or s.market.herbs>=2 or clinic.get("last",0)>=e.shifts: return false
	if h.cash-_reserved(e,"home",true)<2: return false
	var chosen=""
	var units=0
	for id in preload("res://registry.gd").IDS:
		if id=="tao" or id in g.guild.pending or g.party.id(g)==id: continue
		var f=s.folk[id]
		if reporter!="":
			if id!=reporter or not f.jobs or f.jobs[0]!="report" or f.work<2.5 or s.folk.tao.coin>0: continue
		elif "report" in f.jobs or "forage" in f.jobs: continue
		var qty=f.bag.count("herb")
		if qty<=units: continue
		var a=g.guild.actor(s,id)
		if a.hp<=0 or a.hurt>0 or a.pos.distance_to(SITES.home)>2.4 or not g.clear(a.pos,SITES.home): continue
		chosen=id
		units=qty
	if chosen=="": return false
	if not clinic:
		clinic={"bought":0,"last":0,"mixed":0,"aid":0,"workers":0,"sellers":{}}
		e.clinic=clinic
	var f=s.folk[chosen]
	f.bag.erase("herb")
	s.market.herbs+=1
	s.folk.tao.bag.append("herb")
	h.cash-=2
	h.purchases+=2
	f.study.credit+=2
	f.revision+=1
	f.agenda+=1
	clinic.bought+=1
	clinic.last=e.shifts
	clinic.sellers[chosen]=clinic.sellers.get(chosen,0)+1
	g.guild.remember(g,chosen,"clinic","在折枝驿药柜交一株药草，收两灯铢")
	g.guild.announce(g,chosen,"药柜收下药草了。")
	_log(g,"驿站药柜向"+g.guild.tag(chosen)+"收一株药草，付2铢")
	return true

static func _left(c):
	return c.bought-c.aid-c.mixed-c.workers

# New herbs use the same physical shelf as legacy herbs. Attribute the
# oldest clinic units first. Only actual consumption advances this ledger.
func consume_herbs(g,n,reason):
	var s=g.s
	s.market.herbs-=n
	for i in n: s.folk.tao.bag.erase("herb")
	var c=s.econ.get("clinic",{})
	if c: c[reason]+=mini(n,_left(c))

func _dressings(g,reads):
	var s=g.s
	var c=s.econ.get("clinic",{})
	# Workers only order a dressing on an active workshop shift. Emergency
	# medicine has priority and households with no cash cannot buy on credit.
	if reads<1 or not c or _left(c)<1 or s.market.medicine<2: return
	if s.market.herbs<1 or "herb" not in s.folk.tao.bag or not _retail(s.econ,"home",2): return
	consume_herbs(g,1,"workers")
	_log(g,"驿站开工，居民购药草一株制敷料 · 2铢")

static func _clinic_valid(s,e):
	if not e.has("clinic"): return true
	var c=e.clinic
	if not _counts(c,["bought","aid","mixed","workers","last"]): return false
	if not c.get("sellers") is Dictionary or c.bought<1 or c.last<c.bought or c.last>e.shifts: return false
	if c.workers>e.used.book or c.workers>e.shifts or _left(c)<0 or _left(c)>2: return false
	var n=0
	for id in c.sellers:
		if id=="tao" or id=="player" or id not in COURIERS or not c.sellers[id] is int or c.sellers[id]<1 or c.sellers[id]>c.bought: return false
		n+=c.sellers[id]
	if n!=c.bought or not s.get("market") is Dictionary or not s.market.get("herbs") is int or s.market.herbs<_left(c): return false
	if not s.get("folk") is Dictionary or not s.folk.get("tao") is Dictionary or not s.folk.tao.get("bag") is Array: return false
	return s.folk.tao.bag.count("herb")>=_left(c)

func hazard(g,site):
	if site=="home": return g.s.get("saga",{}).get("event",{}).get("kind")=="ore"
	return site=="tutor" and g.s.reach.alarm==2 and g.s.reach.flow==""

func headroom(g):
	return maxi(0,CAPITAL-g.s.econ.residents)

func dues(g,amount):
	if not amount is int or amount<=0 or amount>headroom(g): return false
	var e=g.s.econ
	e.dues+=amount
	e.residents+=amount
	_log(g,"养路费%d铢，交给沿途居民"%amount)
	return true

# One local shift. The furnace makes spare tools while casting type.
# The print shop sells broadsheets, and the station offers cooked meals.
# No good crosses a shop boundary in this routine.
var audit=0.0

func left(g,o):
	return maxi(0,ceili(o.since+(150 if o.stage=="pickup" else 240)-g.s.clock))

func tick(g,_dt):
	var e=g.s.econ
	if g.s.clock>=audit:
		audit=g.s.clock+0.5
		for o in e.orders:
			if "player" not in o.crew: continue
			var remaining=left(g,o)
			if remaining==30 and not g.enemy(g.s.p.pos,6):
				g.notice.emit("运单 #%d · 还剩 30 秒，逾期退运"%o.id,"")
				audit=g.s.clock+1.1
			if remaining==0 and cancel(g,o.id):
				g.society.unpin(g,o.id)
				g.society.refresh(g)
				g.society.entry(g,"运单 #%d 超期 · 货款与货物已原路退回"%o.id)
				g.notice.emit("运单 #%d 超期退回 · 未付运费"%o.id,"")
				g.save_next=true
			break
	if g.s.clock<e.next: return
	e.shifts+=1
	e.next=g.s.clock+PERIOD
	var h=e.shops.home.stock
	var f=e.shops.smith.stock
	var t=e.shops.tutor.stock
	# Buying a piece locally replaces one unit of the next mining shift.
	var replacement=e.get("tide512",{}).get("station_shift",-1)==e.shifts-1
	var ore=mini((1 if hazard(g,"home") else 2)-int(replacement),_room(e,"home","ore"))
	var cast=mini(f.ore,mini(2 if f.meal>0 else 1,_room(e,"smith","type")))
	var books=mini(t.type,mini(1 if hazard(g,"tutor") else 2,_room(e,"tutor","book")))
	var food=mini(1+mini(h.book,2),_room(e,"home","meal"))
	var reads=mini(food,h.book)
	var eaten=1 if f.meal>0 else 0
	h.ore+=ore
	h.book-=reads
	h.meal+=food
	f.meal-=eaten
	f.ore-=cast
	f.type+=cast
	t.type-=books
	t.book+=books
	e.made.ore+=ore
	e.made.type+=cast
	e.made.book+=books
	e.made.meal+=food
	e.used.ore+=cast
	e.used.type+=books
	e.used.book+=reads
	e.used.meal+=eaten
	# A delivered night ore has priority at the next firing.
	if cast and e.has("tide512") and not _in_station(e) and e.tide512.cast<e.tide512.bought:
		e.tide512.cast+=1
		_log(g,"灯河铁铺用一块夜潮矿铸成一份铜活字")
	_dressings(g,reads)
	# Keep the unsold local output at retail value. It can be bought when
	# households have funds again, without debt or a free merchant refill.
	var output={"smith":5*cast+4*eaten,"tutor":5*books,"home":7*reads}
	var paid=0
	for site in output:
		var shop=e.shops[site]
		shop.unsold=mini(STOCK_FOR_LOCALS,shop.unsold+output[site])
		var price=mini(e.residents,shop.unsold)
		if price>0 and _retail(e,site,price):
			shop.unsold-=price
			paid+=price
	if ore+cast+books+food+eaten+paid>0:
		_log(g,"采矿%d · 铸字%d · 印书%d · 备粮%d，居民付%d铢"%[ore,cast,books,food,paid])
	_post(g)
	g.save_next=true

static func _fee(e,good):
	return floori(float(e.sent[good])/LOT)*ROUTES[good].fee

static func account(e):
	var out={"shops":0,"escrow":0,"residents":e.residents,"earned":0,"spent":e.dues,"purchases":0}
	for site in e.shops:
		var shop=e.shops[site]
		out.shops+=shop.cash
		out.escrow+=_reserved(e,site,false)
		out.spent+=shop.sales
		out.purchases+=shop.purchases
	for k in GOODS: out.earned+=_fee(e,k)
	return out

func totals(g):
	return account(g.s.econ)

static func _counts(d,fields):
	if not d is Dictionary: return false
	for k in fields:
		if not d.get(k) is int or d[k]<0 or d[k]>2000000000: return false
	return true

static func _stamp(t):
	return typeof(t) in [TYPE_INT,TYPE_FLOAT] and is_finite(t) and t>=0

# Reconstruct every bin and till from cumulative receipts. The visual log is
# bounded and is never the source of truth for a payment or a shipment.
static func _balanced(e,site):
	var d=e.shops.get(site)
	if not _counts(d,["cash","sales","purchases","local","wages","unsold"]) or d.unsold>STOCK_FOR_LOCALS: return false
	if not _counts(d.get("stock"),GOODS) or d.stock.size()!=GOODS.size(): return false
	if d.purchases%2 or d.sales%{"home":1,"smith":4,"tutor":3}[site]: return false
	var produced=d.local+d.unsold
	if site=="tutor" and (d.purchases!=0 or 3*e.lessons>d.sales or produced>5*e.made.book): return false
	if site=="home":
		var c=e.get("clinic",{})
		var legacy=d.purchases-2*(c.get("bought",0)+e.get("tide512",{}).get("station",0))
		var other=d.local-2*c.get("workers",0)
		if legacy<0 or other<legacy or e.meals>2*d.sales or other+d.unsold>legacy+7*e.used.book: return false
	if site=="smith" and produced>5*e.made.type+4*e.used.meal: return false
	var held=_reserved(e,site,false)
	var cash=PURSE+d.sales+d.local-d.purchases-d.wages-held
	if d.cash+held>CASH_CAP or d.cash<_reserved(e,site,true): return false
	for k in GOODS:
		var units=INITIAL[site][k]
		if ROUTES[k].src==site:
			units+=e.made[k]-e.sent[k]
			if k=="ore": units+=e.get("tide512",{}).get("station",0)
			if k=="book": units-=e.lessons
			if k=="meal": units-=e.meals
			cash+=e.value[k]
			for o in e.orders:
				if o.good!=k: continue
				if o.stage=="open":
					if units<o.qty: return false
				else: units-=o.qty
		elif ROUTES[k].dst==site:
			units+=e.sent[k]-e.used[k]
			if k=="ore": units+=floori(float(d.purchases)/2)
			cash-=e.value[k]+_fee(e,k)
		if units!=d.stock[k] or _room(e,site,k)<0: return false
	return cash==d.cash

static func valid(s):
	if not s.has("econ"): return true
	var e=s.econ
	if e.get("lease",1)!=1 or (s.has("echo") and not e.has("lease")): return false
	if not _counts(e,["seq","cancelled","loads","returned","residents","dues","lessons","meals","shifts"]) or not _stamp(e.get("next")): return false
	if not e.get("shops") is Dictionary or e.shops.size()!=SITES.size(): return false
	if not e.get("log") is Array or e.log.size()>48: return false
	for row in e.log:
		if not row is Dictionary or not _stamp(row.get("at")) or not row.get("text") is String or row.text.length()>100: return false
	for k in ["made","used","value","sent"]:
		if not _counts(e.get(k),GOODS) or e[k].size()!=GOODS.size(): return false
	if not _clinic_valid(s,e): return false
	var night=e.get("tide512",{})
	if not night is Dictionary or (night.has("station") and not _counts(night,["station"])): return false
	if e.made.type!=e.used.ore or e.made.book!=e.used.type or e.meals%2: return false
	if e.made.meal<e.used.book or e.made.meal-e.used.book>e.shifts: return false
	if e.made.ore>2*e.shifts or e.made.type>2*e.shifts or e.made.book>2*e.shifts or e.used.book>2*e.shifts: return false
	if not e.get("short") is Array or not e.get("orders") is Array or e.orders.size()+e.short.size()>GOODS.size(): return false
	var claimed=[]
	var active=[]
	var last=0
	var carrying=0
	for o in e.orders:
		if not _terms(o) or not _stamp(o.get("since")) or o.since>s.clock+0.001 or o.id<=last or o.id>e.seq or o.good in active: return false
		last=o.id
		active.append(o.good)
		if o.stage=="carry": carrying+=1
		for id in o.crew:
			if id in claimed: return false
			claimed.append(id)
	for k in e.short:
		if k not in GOODS or k in active: return false
		active.append(k)
	var settled=0
	for k in GOODS:
		if e.sent[k]%LOT or e.value[k]%LOT: return false
		if e.value[k]<_unit(k,CAP,LOT)*e.sent[k] or e.value[k]>_unit(k,LOT,0)*e.sent[k]: return false
		settled+=floori(float(e.sent[k])/LOT)
	if settled+e.cancelled+e.orders.size()!=e.seq: return false
	if e.returned>e.cancelled or e.loads!=settled+e.returned+carrying: return false
	for site in SITES:
		if not _balanced(e,site): return false
	if not _ore_valid(e): return false
	var a=account(e)
	return a.shops+a.escrow+a.residents+a.earned+a.purchases-a.spent==CAPITAL
