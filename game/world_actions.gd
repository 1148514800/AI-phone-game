extends RefCounted
# Requests contain intentions only. Position, price and recipient always come
# from the live world. The presentation never supplies rewards or timestamps.
const Coast=preload("res://coast.gd")

static func result(ok,text="",paid=0):
	return {"ok":ok,"message":text,"paid":paid if ok else 0}

static func status(g,who):
	var s=g.s
	var enemy=g.by_id("reef_eel")
	return {"world":s.world,"person":g.People.snapshot(g,who),"ally":g.party.id(g),
		"archive":s.sea.archive,"closed":s.done.has("sea_mail"),"food":s.food,"salt":s.sea.salt,
		"credit":s.reach.credit,"sale_count":s.sea.sales,"balance":g.society.wealth(g),
		"enemy":enemy.hp if enemy else -1,"hp":s.p.hp,"energy":s.energy}

static func execute(g,op,who=""):
	var s=g.s
	var c=s.sea
	if s.p.hp<=0: return result(false,"先恢复体力")
	if op=="accept_sail":
		if who not in s.sea.crew or not g.People.on_duty(g,who) or not g.guild.can_join(g,who): return result(false,"现在不便同行")
		var f=s.folk[who]
		if f.shore.ready<=s.clock or f.shore.partner!="": return result(false,"邀约已过期")
		var old=s.duplicate(true)
		if not g.guild.join(g,who,0.0,true): return result(false)
		f.shore.ready=0.0
		g.guild.remember(g,who,"accept_sail","旅人答应了我的书房提议","player",1)
		var ok=g.commit(old,"","结伴去海底书房")
		g.guild.refresh(g)
		return result(ok,"一起去书房" if ok else "保存失败")
	if op in ["first","second","sail"] and c.stage==7:
		if not g.in_reach(Coast.at(op),2.4): return result(false,"靠近石刻")
		if op=="sail" and (not s.done.has("rune_first") or not s.done.has("rune_second") or g.by_id("reef_mother").hp>0):
			return result(false,"先拓下南北灯纹，再击退螯母")
		var event_id="rune_"+op
		if s.done.has(event_id): return result(false,"已录入旅行手记")
		var old=s.duplicate(true)
		var word={"first":"南灯纹 · 海雾藏着山泉的刻度","second":"北灯纹 · 灯火连向东方天仪","sail":"双灯纹合拢，潮水重归旧渠 · 干粮 +3"}[op]
		if op=="sail": s.food+=3
		var id=g.party.id(g)
		if id!="" and g.party.together(g,5):
			s.folk[id].xp+=1
			g.guild.remember(g,id,"trace",word,"player",1)
		var ok=g.commit(old,event_id,word)
		if not ok: g.guild.refresh(g)
		return result(ok,word if ok else "保存失败")
	if op=="join":
		if who not in g.guild.IDS or g.society.busy(g,who) or g.society.busy(g,"player"): return result(false)
		return result(g.guild.join(g,who),"与"+g.guild.tag(who)+"结伴")
	if op=="fire": return result(g.combat.cast(g,"fire"))
	if op=="sword":
		if s.roll>0 or s.p.cd>0: return result(false)
		g.slash(s.p,true)
		return result(s.p.cd>0)
	if op=="rest":
		if not g.in_reach(Coast.at("well"),2.4) or c.rest>s.clock: return result(false,"米汤还在煮，稍后再来")
		var old=s.duplicate(true)
		s.p.hp=100
		s.energy=100.0
		c.rest=s.clock+45
		var ok=g.commit(old,"","热米汤暖了身子")
		if not ok: g.guild.refresh(g)
		return result(ok,"热米汤暖了身子" if ok else "保存失败")
	if op not in ["read","sell","mail","salt"]: return result(false)
	var site={"read":"cache","sell":"trade","mail":"pool","salt":"pool"}[op]
	if not g.in_reach(Coast.at(site),2.4): return result(false,"再靠近一些")
	var before=s.duplicate(true)
	var event=""
	var message=""
	var price=0
	if op=="read":
		var eel=g.by_id("reef_eel")
		if c.archive or eel==null or eel.hp>0: return result(false,"先赶走书房门前的刺鳗")
		c.archive=true
		s.food+=2
		event="sea_archive"
		message="书房获救 · 干粮 +2，带信回月盐田"
		g.reach.news(g,"失踪的船员平安，灯河盐栈恢复夜航")
		var ally=g.party.id(g)
		if ally!="" and g.party.together(g,6):
			var f=s.folk[ally]
			f.xp+=1
			g.guild.remember(g,ally,"rescue_mail","和旅人在沉书礁取回湿透的船员来信","player",1)
	elif op=="salt":
		if c.harvest>s.clock: return result(false,"月盐还在结晶")
		c.salt+=2+int(c.ending=="fleet")
		c.harvest=s.clock+55
		if c.stage==1: c.stage=2
		message="月盐入袋 · 共 %d 包"%c.salt
	else:
		if op=="mail":
			if not c.archive or s.done.has("sea_mail"): return result(false,"这封信不能重复寄送")
			event="sea_mail"
		if c.salt<=int(c.stage==2): return result(false,"先收一包多余的月盐")
		price=g.sea.price(g)
		if not g.society.draw(g,price): return result(false,"盐栈还在等货款")
		s.reach.credit+=price
		c.sales+=1
		c.stock=mini(24,c.stock+1)
		c.salt-=1
		message=("船信寄出，随船卖盐" if event!="" else "盐栈收货")+" · +%d 灯铢"%price
		g.society.entry(g,message)
	if event!="": g.sea.folk.news(s,message,true)
	if not g.commit(before,event,message):
		g.guild.refresh(g)
		return result(false,"保存失败，已撤回")
	return result(true,message,price)
