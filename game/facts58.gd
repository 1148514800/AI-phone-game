extends RefCounted
# Small, derived views of saved facts. No transcript or extra data in the vault.
const M=preload("res://memory575.gd")
const PLACES={"rill":["垂藤溪谷","溪谷","溪边","谷里","垂藤谷"],"chime":["鸣铃林","铃林","鸣铃森林","铃树林"],"foam":["白帆渡","白帆码头","白帆港"]}
const MARKS={
	"rill":[["鱼骨刻痕","鱼骨纹","鱼骨印","鱼骨刻纹"],["逆泉眼","逆流泉眼","倒流泉眼"],["逆游的银鱼","逆游银鱼","银鱼"]],
	"chime":[["哑铃树","哑钟树"],["悬钟桩","挂钟桩"],["林中无声钟","无声钟","无声的钟"]],
	"foam":[["蓝沙脚印","蓝沙足迹","蓝砂脚印"],["沉船肋骨","沉船的肋骨","船骸肋骨"],["浮灯归巢","归巢浮灯","归巢的浮灯"]]}
const CASES={"rill":["dew","白霜药圃"],"chime":["echo","倒响风脉"],"foam":["wake","雾中归灯"]}
const SEEN=["亲眼","亲见","看过","看见","看到","见过","发现","调查","线索","研究","共研","印记","痕迹","记得","刻痕","见到","亲历","查过","查到","找过","找到","有啥","有什么","所见","可曾","目睹","探过","见闻","见识","印象","共同","一起","对照","核实","去过"]
const REFER=["那里","那儿","那边","这地方","那地方","那片","那处","当地","刚才那","刚说的","前者","后者","第一处","第二处","另一处","当时呢"]
const JOINT=["一起","我们","咱们","和我","跟我","共同","同行","你我","我和你","我跟你","你教过我","我教过你","共研","同读","并肩","搭档"]
const GOODS=["补给","物资","库存","随身","身上","行囊","背包","口粮","干粮","行粮","灯油","缺什么","药草","草药","存粮","盘缠","缺啥","疗伤药","随身带","缺不缺"]
const FUTURE=["打算","计划","想去","要去","准备","等会","下次","下一趟","若能","如果","或许","可能","猜测","推测"]
const HEARD=["听说","据说","听闻","传闻","传言","转述","听人","听来的","公报","来信说","告诉我","驿站消息"]
const NEGATIVE=["不是","并非","没有","没去","没见","没查","没看","不在","未见","未去","无关","没印象","未曾","不曾","从未","没一起","没跟","没和","没参与","没碰","没能","没共研","没亲","不记得","记不清","不清楚","无记录","不确定","不敢说","没记录","没有记录","没留下","还没","不肯定","未经证实"]
const SKIP=["请你","帮我去","跟我走","和我去","一起去","邀我","加入","出发","带我去","然后去","到哪里","怎么走","带路","给我送","买一份","卖给","打算去哪","接下来","下一步","下一站"]
const ORIGINS=["传闻","当面转述","驿站消息","水闸公报"]
const LEDGER=["experiment59","venture58","field58","lesson","teach","master","learn","inquiry","field56","rescue_mail","battle","boss","rescue","aid","share","sail","team","trace","patrol","road_meal","donate","lamp","expedition","pair","notice","mentor","discovery"]

# Add retrieval tags only. Keep the player's message intact for dialogue.
const EN_PLACES={"rill":["rill","vine valley","this valley","this stream","creek","vine ravine"],"chime":["chime forest","this forest","bell forest","chiming woods","these woods","mingling forest"],"foam":["white sail","white-sail","this ferry","this harbor","this harbour","baifan"]}
const EN_PEERS={"shi":"shi yao","xia":"xia mang","mi":"mi shuo","wu":"wu che","tao":"tao yin","xiu":"xiu","lian":"lian qing","yan":"yan deng","wan":"wan he"}

static func tags(line):
	var english=" "+line.to_lower().replace("?"," ").replace(","," ").replace("."," ")+" "
	if not M.has_any(english,[" discover"," remember"," saw "," see "," find "," found "," learn"," investigate"," studied"," research"," together"," what about"," explored"," did we "]): return line
	line+=" 发现"
	if M.has_any(english,[" together"," we "," with "," us "]): line+=" 一起"
	if M.has_any(english,[" there "," that place "]): line+=" 那里"
	for who in EN_PEERS:
		if (" "+EN_PEERS[who]+" ") in english or (" "+EN_PEERS[who].replace(" ","")+" ") in english: line+=" "+ROSTER.CAST[who]
	return line

static func regions(line):
	var found=[]
	for k in PLACES:
		var at=line.length()
		for name_ in PLACES[k]+EN_PLACES[k]:
			var pos=line.findn(name_)
			if pos>=0: at=mini(pos,at)
		if at<line.length(): found.append([at,k])
	found.sort_custom(func(a,b): return a[0]<b[0])
	return found.map(func(pair):return pair[1])

# The nearest turn alone can bind a pronoun. Never use a question as proof.
static func routing(line):
	return M.has_any(line.replace("一起去过","到过").replace("和我去过","到过"),SKIP)

static func focus(line,thread=[]):
	line=tags(line)
	var sites=regions(line)
	var named=sites.size()>0
	if not named and thread and M.has_any(line,REFER):
		var last=thread.back()
		var prior=regions(last.get("旅人",""))
		if not prior: prior=regions(last.get("答复",""))
		if prior.size()==1: sites=prior
		if prior.size()==2 and M.has_any(line,["前者","后者","第一处","第二处"]): sites=[prior[int(M.has_any(line,["后者","第二处"]))]]
	if named and not M.has_any(line,SEEN+["呢","分别","各自","异象","不同","对比","比较","回忆","听说"]): return []
	if routing(line): return []
	return sites

static func provenance(e):
	if e.source in ORIGINS: return "转述"
	if e.source.begins_with("个人判断"): return "判断"
	if e.key in ["invite","offer","help","counter"]: return "提议"
	if e.source=="未来计划" or e.key in ["route","purpose"]: return "计划"
	if e.source=="亲历" and e.key in LEDGER:
		if M.has_any(e.result,["邀旅人查","决定调查","准备同行","对方另有打算"]): return "提议"
		return "亲历"
	return e.source

static func goods(g,id):
	var f=g.s.folk[id]
	var held={"干粮":f.rations,"铜钱":f.coin,"灯铢":f.study.credit}
	for code in f.bag:
		var title=g.guild.GOODS.get(code,"矿石")
		held[title]=held.get(title,0)+1
	if f.has("shore"):
		held["盐贝"]=f.shells
		held["盐"]=f.shore.salt
	return held

static func regional(g,id,k):
	var shared=g.s.wild.trails[k].shared==id
	var n=g.s.wild.notes.get(id,{}).get(k,0)
	var row={"地名":g.wild.inquiry.AREA[k],"亲眼所见":g.wild.SITE[k].slice(0,n),
		"与旅人共研":g.wild.TITLE[k] if shared else "无记录"}
	var details=g.s.folk[id].mem.filter(func(e):return with_player(e) and e.key in ["field56","inquiry","venture58"] and M.has_any(e.result,g.wild.SITE[k]+[g.wild.TITLE[k],CASES[k][1]]))
	if details: row["同路亲历"]=details.slice(-2).map(func(e):return e.result)
	if g.s.study.get("margins",{}).get(k)==id:
		row["与旅人同读"]=g.study.Margins.TITLE[k]
	return row

static func with_player(e):
	return e.peer=="player" and provenance(e)=="亲历" and e.key in LEDGER

# In a question to Shi about Wu, “一起” refers to Wu, not the speaker of
# the question. Do not attach the player's relic rewards to another pair.
const ROSTER=preload("res://registry.gd")
static func named_peers(id,line):
	line=tags(line)
	var peers=[]
	if not M.has_any(line,JOINT+["合勘","协力","共事","并肩","教过","教会","教给","传授","一同","一道","合作","学过","学会","一起查","同去"]): return peers
	for who in ROSTER.IDS:
		if who!=id and ROSTER.CAST[who] in line: peers.append(who)
	return peers

# The short journal and the event book are independent evidence.
# A public report, a solo resolution or an invitation cannot prove a pair.
static func paired(row,id,peer):
	var actors=row.get("actors",[])
	if id==peer or id not in actors or row.get("method")!="pair": return false
	if peer=="player": return row.get("player",false) and actors.size()==1
	return not row.get("player",false) and actors.size()==2 and peer in actors

static func joint_results(g,id,peer,pair):
	var lines=[]
	for e in g.s.folk[id].mem:
		if e.peer==peer and e.key=="venture58" and provenance(e)=="亲历" and pair[1] in e.result:
			lines.append(e.result)
	for row in g.s.get("currents",{}).get("book",[]):
		if row.k==pair[0] and paired(row,id,peer) and row.text not in lines: lines.append(row.text)
	return lines

static func together(g,id,line,peer="player",scope=[]):
	var places=scope if scope else regions(line)
	var rows=[]
	for e in g.s.folk[id].mem:
		if e.peer!=peer or provenance(e)!="亲历" or e.key not in LEDGER: continue
		if places and not places.any(func(k):return M.has_any(e.result,PLACES[k]+g.wild.SITE[k]+[g.wild.TITLE[k],CASES[k][1],g.study.Margins.TITLE[k]])): continue
		var score=M.score(e,line)
		rows.append([score+e.weight,e,score])
	var found=M.select(rows,line,3)
	found.sort_custom(func(a,b):return a.serial<b.serial)
	var facts=found.map(func(e):return "%ds %s"%[e.time,e.result])
	# A receipt survives eviction of the short-form journal.
	var studies=[]
	var readings=[]
	for k in g.wild.KEYS:
		if peer!="player": break
		if places and k not in places: continue
		if g.s.wild.trails[k].shared==id: studies.append(g.wild.TITLE[k])
		if g.s.study.get("margins",{}).get(k)==id: readings.append(g.study.Margins.TITLE[k])
	var named_cases=CASES.values().filter(func(pair):return line.contains(pair[1]))
	var receipts=[]
	for row in g.s.get("currents",{}).get("book",[]):
		if places and not places.any(func(place):return CASES[place][0]==row.k): continue
		if named_cases and not named_cases.any(func(pair):return pair[0]==row.k): continue
		if not paired(row,id,peer): continue
		var label="%ds %s"%[int(row.t),row.text]
		if label not in facts: receipts.append(label)
	# Preserve the relevance-ranked memories; don't let a busy week replace them.
	facts.append_array(receipts.slice(-maxi(1,4-facts.size())))
	var out={"共同亲历":facts}
	var who="旅人" if peer=="player" else ROSTER.CAST[peer]
	if peer=="player":
		out["共研"]=studies
		out["同读"]=readings
	else:
		out["同行双方"]=ROSTER.CAST[id]+"和"+who
	if places: return out
	var tie=g.Social.tie(g,id,peer)
	if tie:
		for mark in ["first_kept","setback"]:
			if tie.has(mark): out["首次守约" if mark=="first_kept" else "未兑现"]=tie[mark].text
	var r=g.s.saga.links
	for key in [id+"_"+peer,peer+"_"+id]:
		var skills=r.get(key,{}).get("mentor",[])
		if skills: out["向"+who+"学会" if key.begins_with(id+"_") else "教给"+who]=skills.map(func(v):return g.study.NAMES[v])
	return out

static func investigate(line):
	return M.has_any(line,["异象","异变","异常","调查队","辨出","辨纹"]+CASES.values().map(func(pair):return pair[1]))

static func survey(g,id,line,sites):
	var f=g.s.folk[id]
	var results={}
	var named=CASES.values().filter(func(pair):return pair[1] in line)
	for k in CASES:
		var pair=CASES[k]
		if named and pair not in named or sites and k not in sites: continue
		var done=f.rounds.get("field58_"+pair[0],0)>0
		var starts=g.currents.SITES[pair[0]].slice(0,2).map(func(place):return place[0])
		var notes=f.mem.filter(func(e):return e.key=="field58" and provenance(e)=="亲历" and starts.any(func(place):return e.result.begins_with("在"+place+"辨出")))
		var receipts=f.mem.filter(func(e):return e.key=="venture58" and provenance(e)=="亲历" and pair[1] in e.result)
		if not done and not named and not notes: continue
		var item={"完成":done}
		if notes: item["辨纹"]=notes.back().result
		if done: item["亲历"]=receipts.slice(-2).map(func(e):return e.result)
		results[pair[1]]=item
	return results if results else {"记录":"尚无"}

static func sources(f,line,sites):
	var rows=[]
	for e in f.mem:
		var label=provenance(e)
		if label not in ["转述","亲历","判断","计划"]: continue
		if "分流器" in line and "分流器" not in e.result: continue
		if sites and not sites.any(func(k):return M.has_any(e.result,PLACES[k]+MARKS[k][0]+MARKS[k][1]+MARKS[k][2]+[CASES[k][1]])): continue
		var rank=M.score(e,line)
		if label=="转述" and M.has_any(line,HEARD+["消息来源","谁告诉"]): rank+=8
		if label=="判断" and M.has_any(line,["判断","猜的"]): rank+=18
		if rank>0: rows.append([rank,e,rank])
	var notes=M.select(rows,line,3)
	return notes.map(func(e):return "%ds %s%s · %s"%[e.time,provenance(e),"（"+e.source+"）" if provenance(e)=="转述" else "",e.result.left(64)])

static func topics(g,id,line,thread):
	line=tags(line)
	if line.is_empty() or routing(line): return {}
	var f=g.s.folk[id]
	var evidence={}
	var sites=focus(line,thread)
	if not sites and M.has_any(line,SEEN):
		for key in MARKS:
			if M.has_any(line,MARKS[key][0]+MARKS[key][1]+MARKS[key][2]): sites.append(key)
	if not sites and M.has_any(line,["哪些痕迹","哪些线索","哪些印记","亲眼见过什么"]) and not M.has_any(line,REFER):
		sites=g.wild.KEYS.filter(func(k):return g.s.wild.notes.get(id,{}).get(k,0)>0)
	if sites.size()==1: evidence["本次只问此地"]=regional(g,id,sites[0])
	elif sites: evidence["逐地核对"]=sites.map(func(k):return regional(g,id,k))
	elif M.has_any(line,REFER) and M.has_any(line,SEEN+["呢"]):
		evidence["指代"]="地点不明，先问清地名"
	if investigate(line): evidence["异象调查"]=survey(g,id,line,sites)
	var named=named_peers(id,line)
	if named.size()>2:
		evidence["指代"]="多名同伴，先问清想了解谁"
	else:
		for peer in named: evidence["与"+ROSTER.CAST[peer]]=together(g,id,line,peer,sites)
		if sites and not named and M.has_any(line,JOINT): evidence["与旅人"]=together(g,id,line,"player",sites)
		if named:
			for place in evidence.get("逐地核对",[])+([evidence["本次只问此地"]] if evidence.has("本次只问此地") else []):
				for key in ["与旅人共研","与旅人同读","同路亲历"]: place.erase(key)
	if not sites and not evidence and M.has_any(line,JOINT) and M.has_any(line,SEEN+["做了","做过","干过","经历","冒险过","帮过","打过","击退","教过","学过","补全","同读","合作过"]):
		evidence["与旅人"]=together(g,id,line)
	if M.has_any(line,GOODS) and not g.council.ask_trade(line) and not M.has_any(line,["上次","从前","以前","当时","曾经","那次","换","交易","卖","买"]):
		evidence["随身"]=goods(g,id)
		if not f.has("shore"):
			evidence["驿站库存（提及时说清在驿站）"]={"药草":g.s.market.herbs,"疗伤药":g.s.market.medicine}
			evidence["火塘存粮"]=g.s.camp_stock
		evidence["工具"]=f.tool
	if M.has_any(line,HEARD+["分流器","谁说","谁告诉","亲自","传来","猜的","判断","消息来源"]):
		evidence["消息来源"]=sources(f,line,sites)
	return evidence

# Only assess expressed claims. A route suggestion, denial, hypothetical or
# attributed story is not an assertion that the speaker personally arrived.
static func clauses(line):
	return RegEx.create_from_string("[，,。！？；;!?\\n]|不过|可是|而在|但我").sub(line,"|",true).split("|",false)

static func reported(part):
	return M.has_any(part,HEARD) and not M.has_any(part,["亲眼","亲自","亲见"])

static func unstated(part):
	return M.has_any(part,FUTURE+NEGATIVE+["听你说","听你讲","听你提"]) or reported(part)

static func wrong_place(g,question,answer,thread=[]):
	var scope=focus(question,thread)
	var here=scope[0] if scope.size()==1 else ""
	var ordered=scope if scope.size()>1 else []
	for part in clauses(answer):
		var names=regions(part)
		if names.size()==1:
			here=names[0]
			ordered=[]
		elif names.size()>1:
			here=""
			ordered=names
		if unstated(part): continue
		var positions={}
		for k in MARKS:
			for aliases in MARKS[k]+[[g.wild.SITE[k][2]]]:
				for term in aliases:
					var at=part.find(term)
					if at<0: continue
					if scope.size()==1 and scope[0]!=k: return true
					if here!="" and here!=k: return true
					if not k in positions or positions[k]>at: positions[k]=at
		if ordered and M.has_any(part,["分别","依次","对应"]) and positions.size()==ordered.size():
			var keys=positions.keys()
			keys.sort_custom(func(a,b):return positions[a]<positions[b])
			if keys!=ordered: return true
	return false

static func peer_conflict(g,id,peers,part):
	if not peers or reported(part) or M.has_any(part,FUTURE+["不记得","不确定","记不清","听说"]): return false
	var neg=M.has_any(part,["没","从未","未曾","不曾","并未"])
	for peer in peers:
		var who=ROSTER.CAST[peer]
		var taught=M.has_any(part,["教给"+who,"教会"+who,"教过"+who,"传给"+who,"教了"+who,"教"+who,"我教他","我教她"])
		var learned=M.has_any(part,["向"+who,"从"+who,"跟"+who,who+"教我",who+"教会我","他教我","她教我"]) and M.has_any(part,["学会","学过","学到","教我","教会我"])
		if taught!=learned:
			var link=(peer+"_"+id) if taught else (id+"_"+peer)
			for key in g.study.NAMES:
				var skill=g.study.NAMES[key]
				if skill not in part: continue
				var real=key in g.s.saga.links.get(link,{}).get("mentor",[])
				if not real:
					real=g.s.folk[id].mem.any(func(m):return m.peer==peer and m.key=="lesson" and provenance(m)=="亲历" and skill in m.result and ("教会" in m.result)==taught)
				if real==neg: return true
		if not M.has_any(part,["一起","合勘","共同","一道","一同","并肩"]): continue
		for pair in CASES.values():
			var seen=joint_results(g,id,peer,pair)
			for end in g.currents.SITES[pair[0]].slice(2):
				if end[0] in part and neg and seen.any(func(line):return end[0] in line): return true
			if pair[1] in part and M.has_any(part,["完成","合勘","解决","化解","处理过"]) and neg==(not seen.is_empty()): return true
	return false

static func false_history(g,id,question,answer,thread=[]):
	if wrong_place(g,question,answer,thread): return true
	if "守夹兽" in question+answer:
		var credited=g.s.get("voyages",{}).get("jaw60",{})
		for part in clauses(answer):
			if M.has_any(part,NEGATIVE+HEARD+FUTURE+["没杀","没打","未参与","没出手","不是我"]): continue
			if M.has_any(part,["我亲手","我击退","我打死","我杀","我击杀","我补刀","我打倒","是我打","我独自击"]) and credited.get(id)!="last": return true
			if M.has_any(part,["我帮忙","我参战","我协助","一起打","合力","我们击退","我们打"]) and not credited.has(id): return true
			if M.has_any(part,["咱俩","和你一起","我们俩","你我合力"]) and not credited.has("player"): return true
	var f=g.s.folk[id]
	var peers=named_peers(id,question)
	var confirmed=[]
	for peer in peers.slice(0,2):
		var pair_history=together(g,id,question,peer)
		if pair_history["共同亲历"] or pair_history.has("首次守约") or pair_history.has("向"+ROSTER.CAST[peer]+"学会") or pair_history.has("教给"+ROSTER.CAST[peer]):
			confirmed.append(ROSTER.CAST[peer])
	if confirmed:
		var broad_denial=RegEx.create_from_string("(?:从没|没(?:有)?|不曾|从未|未曾|未|无)(?:跟|和|与)?(?:有过|过)?(?:任何|什么)?(?:一起|共同|一道)?(?:做过|干过)?(?:任何|什么)?(?:事|经历|记录|合作过?|共事过?|同行过?|并肩过|交集|往来|冒险过)(?:啊|呢|吧|的事)?$")
		for piece in clauses(answer):
			if reported(piece): continue
			for who in confirmed:
				if who not in piece and (peers.size()!=1 or not named_peers(id,piece).is_empty()): continue
				if broad_denial.search(piece.replace(who,"").strip_edges()): return true
	var personal=M.has_any(question,["亲眼","亲见","亲自","见过","所见","你看到","你看见","目睹","亲历","看过","调查时","你查到"])
	var shared=M.has_any(question,JOINT) and M.has_any(question,["共研","研究","研读","同读","补全"])
	var denied=RegEx.create_from_string("(?:从没|没(?:有)?|不曾|从未|未曾)(?:亲自|亲眼)?(?:见|看|查|到|调查|勘察)(?:过|到)?$")
	for part in clauses(answer):
		var named=ROSTER.IDS.filter(func(other):return other!=id and ROSTER.CAST[other] in part)
		var traveler=M.has_any(part,["与你","和你","跟你","与旅人","和旅人","咱们"])
		var peers_here=named if named else ([] if traveler else peers)
		if peers and peer_conflict(g,id,peers_here,part): return true
		if unstated(part):
			if not reported(part) and not M.has_any(part,["一起","共同","我们","你们"]):
				var places=regions(part)
				if not places and M.has_any(part,["这里","这儿","那儿","那里"]): places=focus(question,thread)
				for k in MARKS:
					if places and k not in places: continue
					for i in g.s.wild.notes.get(id,{}).get(k,0):
						for term in MARKS[k][i]:
							var at=part.find(term)
							if at>0 and denied.search(part.left(at)): return true
			continue
		var seen=personal or M.has_any(part,["亲眼","亲见","我查到","我发现","我看见","我见过","我核实","我亲自","亲手","亲身","我目睹","我看到","我查过","我见到"])
		var joint=M.has_any(part,["我们","咱们","与你","跟你","和你","与旅人","和旅人","一同","一起","你我"])
		var actors=peers_here if peers_here else ["player"]
		var coauthored=shared and not M.has_any(part,["我自己","我独自","独自","我个人"]) or M.has_any(part,["共研","同读"]) or joint and M.has_any(part,["研究","研读","补全"])
		for k in MARKS:
			if coauthored and M.has_any(part,MARKS[k][2]) and g.s.wild.trails[k].shared!=id: return true
			if coauthored and g.study.Margins.TITLE[k] in part and g.s.study.get("margins",{}).get(k)!=id: return true
			if seen or joint and M.has_any(part,["看过","查过","见过","发现","看见","看到"]):
				for i in 2:
					if not M.has_any(part,MARKS[k][i]): continue
					if g.s.wild.notes.get(id,{}).get(k,0)<=i and not f.mem.any(func(e):return e.key=="venture58" and provenance(e)=="亲历" and M.has_any(e.result,MARKS[k][i])): return true
					if joint and not f.mem.any(func(e):return e.peer in actors and provenance(e)=="亲历" and M.has_any(e.result,MARKS[k][i])): return true
			var pair=CASES[k]
			if pair[1] in part and M.has_any(part,["解决了","完成了","处理过","平息了","查清了","修好了","成功处置","化解了","完成过","合勘过","我解过","我做过"]):
				if f.rounds.get("field58_"+pair[0],0)<=0: return true
				if joint and not actors.all(func(peer):return not joint_results(g,id,peer,pair).is_empty()): return true
		if seen and "分流器" in part and "修" in part and not f.mem.any(func(e):return "分流器" in e.result and provenance(e)=="亲历"): return true
		if seen and M.has_any(part,["解开","解决","破解"]):
			for site in ["逆水镜","风弦树","归灯台","沉钟合唱席"]:
				if site in part and not f.mem.any(func(e):return site in e.result and e.key=="discovery" and provenance(e)=="亲历"): return true
	return false

static func quantity(text):
	text=text.replace("两","二")
	if text.is_valid_int(): return int(text)
	var digits="零一二三四五六七八九"
	if text.length()==1 and text!="十": return digits.find(text)
	if "十" not in text: return -1
	var parts=text.split("十")
	if parts.size()!=2: return -1
	return 10*(1 if parts[0]=="" else digits.find(parts[0]))+(0 if parts[1]=="" else digits.find(parts[1]))

# Keep stall stock, personal goods, tool and spell equipment separate. Never
# infer a shortage solely because an object is not in the tracked inventory.
static func false_stock(g,id,question,answer):
	var held=goods(g,id)
	var current=M.has_any(question,GOODS)
	var old=M.has_any(question,["上次","曾经","那次","以前","当时","之前"])
	var nums="([0-9]+|[零一二两三四五六七八九十]{1,3})"
	var names=held.keys()+g.guild.GOODS.values()+["矿石","疗伤药","灯油"]
	# Longer words (盐贝 before 盐) and the speaker's own equipment are valid.
	var units="(?:份|袋|包|斤|株|块|枚|瓶|捆|罐|桶|卷|支|壶|把|件|箱|张|颗|个)"
	var term="("+"|".join(names)+")"
	var counted=RegEx.create_from_string(nums+units+"?"+term)
	var reversed=RegEx.create_from_string(term+"(?:还剩|还有|有|只剩|剩|带着|是)?"+nums+units)
	var physical=RegEx.create_from_string(nums+"(?:袋|包|斤|株|块|枚|瓶|捆|罐|桶|卷|支|壶|把|箱|张|颗)([\\p{Han}]{1,7})")
	var known=names+[g.s.folk[id].tool]+g.study.GEAR.values()
	known.erase("")
	var untracked=RegEx.create_from_string("(?:缺少|还缺|我缺|缺些|只缺|还差)(?:少许|一点|了|些|点)?([\\p{Han}]{2,6})$")
	for raw in clauses(answer):
		if M.has_any(raw,FUTURE+HEARD+["记不清","不确定","没记录","没有记录","不清楚","不知","无法确认","未记","没记","没查到","不敢说","无记录","查不到","上次","那次","先前","已经交","刚买","刚卖","换了","给你","给我","已送","还得买","还要买","花了"]): continue
		if old and not M.has_any(raw,["现在","目前","眼下","此刻","当前"]): continue
		var part=raw.replace(" ","").replace("口粮","干粮").replace("行粮","干粮").replace("草药","药草")
		var workshop=M.has_any(part,["柜台","驿站","火塘","公会","药箱","库房","仓库"])
		var myself=not workshop and M.has_any(part,["我有","我手里","手头","身上","背包","包里","袋里","随身","带着","我带","我还","我缺","我只","我现","我剩"])
		# The speaker can volunteer counts without a stock question.
		var food=RegEx.create_from_string("(?:干粮|存粮)(?:还剩|还有|有|剩|共|是)?"+nums+"("+units+"|口)?|"+nums+"("+units+"|口)?(?:干粮|存粮)")
		if not M.has_any(part,["你有","你带","旅人有","给你","想问","买","要用","需要","你还","吗","？"]):
			# 口粮 is a synonym, but 两口粮 is not a ledger quantity.
			if RegEx.create_from_string(nums+"口粮").search(raw): return true
			for item in food.search_all(part):
				var count_text=item.get_string(1)+item.get_string(3)
				var unit=item.get_string(2)+item.get_string(4)
				if unit not in ["","份"] or quantity(count_text)!=(g.s.camp_stock if workshop else held["干粮"]): return true
		if not current and not myself: continue
		if M.has_any(part,["你有","你带","旅人有","你还","想问","不知道","没带过"]): continue
		if "灯油" in part and M.has_any(part,["带着","还剩","手头有","我有","缺","耗尽","用尽","备了","带了","尚有","我还有","用完","没了"]): return true
		if not M.has_any(part,["不缺","不差","要是","缺不缺","缺什么","缺多少","才行","怎么办","你","吗","么"]):
			var gap=untracked.search(part)
			if current and gap and not M.has_any(gap.get_string(1),known+["粮","药","吃的","补给","帮手","时间","经验","证据","线索","人手","钱","耐心","勇气","力气","体力","精力","水","装备","材料","信任"]): return true
			if myself and M.has_any(part,["带着","有","带了","只剩","还剩"]):
				for found in physical.search_all(part):
					var what=found.get_string(2)
					if not M.has_any(what,known+["药","线索","疑问","约定"]): return true
		if M.has_any(part,["不缺","不够","需","要买","能换","还差","缺少","缺了","缺一","缺两","带上","买点"]): continue
		if workshop:
			var stock={"药草":g.s.market.herbs,"疗伤药":g.s.market.medicine,"干粮":g.s.camp_stock}
			for match_ in counted.search_all(part):
				var title=match_.get_string(2)
				if title in stock and stock[title]!=quantity(match_.get_string(1)): return true
			for match_ in reversed.search_all(part):
				var title=match_.get_string(1)
				if title in stock and stock[title]!=quantity(match_.get_string(2)): return true
			continue
		if not myself and not M.has_any(part,["手里","干粮","自己","我","随身"]): continue
		for match_ in counted.search_all(part):
			var expected=quantity(match_.get_string(1))
			if expected>=0 and expected!=held.get(match_.get_string(2),0): return true
		for match_ in reversed.search_all(part):
			if not myself and match_.get_string(1) in ["药草","疗伤药"]: continue
			if quantity(match_.get_string(2))!=held.get(match_.get_string(1),0): return true
		if myself and M.has_any(part,["我带了","带着","有","还剩","只有"]):
			for title in g.guild.GOODS.values()+["矿石","疗伤药"]:
				if title in part and not held.has(title) and not M.has_any(part,["没","不","尚无"]): return true
	return false
