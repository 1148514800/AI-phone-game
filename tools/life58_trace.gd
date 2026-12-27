extends SceneTree
# Offline comparison from an empty directory or a private copy of an actual old slot.
const Registry=preload("res://registry.gd")
class World extends "res://expedition.gd":
	func fresh():
		var state=super()
		state.world="575057505750575057505750"
		return state

func _initialize(): call_deferred("run")

func sample(g):
	var s=g.s
	var people={}
	var old_units=0
	for id in Registry.IDS:
		var f=s.folk[id]
		var p=s.annals.people[id]
		var n=f.bag.count("herb")
		if id!="tao": old_units+=n
		people[id]={"coin":f.coin,"credit":f.study.credit,"herbs":n,"trips":f.trips,"orders":s.society.trips[id],
			"focus":s.careers[id].focus,"reviews":s.careers[id].serial,"role":p.role,"epochs":p.epoch,
			"purpose":p.purpose,"basis":p.why,"scores":p.scores,"xp":f.xp,"skill":f.study.skills}
	print("TRACE ",JSON.stringify({"clock":roundi(s.clock),"people":people,"herbs":old_units,"shelf":s.market.herbs,"remedies":s.market.medicine,
		"clinic":s.econ.get("clinic",{}),"wealth":g.society.wealth(g),"households":s.econ.residents,"annals":s.annals.serial,"charters":s.society.serial,
		"shipped":s.econ.sent,"shells":g.People.shell_total(s),"seq":g.vault.seq,"bytes":var_to_bytes(s).size()+32}))

func run():
	var args=OS.get_cmdline_user_args()
	if args.size()!=2 or not args[0].is_absolute_path():
		quit(2)
		return
	var path=args[0].replace("\\","/")
	var g=World.new(path)
	if g.vault.seq==0: g.s.begun=true
	sample(g)
	var count=0
	for seg in ceili(int(args[1])/1800.):
		var size=mini(int(args[1])-seg*1800,1800)
		for i in size*10:
			var before=g.s.careers.tao.serial
			g.tick(.1,Vector2.ZERO,false)
			var s=g.s
			if g.vault.failed or g.vault.recovered:
				print("FAIL save ",s.clock)
				quit(1)
				return
			var c=s.careers.tao
			if c.serial!=before:
				var p=s.annals.people.tao
				print("REVIEW ",JSON.stringify({"at":roundi(s.clock),"focus":c.focus,"role":p.role,"epoch":p.epoch,"purpose":p.purpose,"basis":p.why,
					"reason":s.society.life.people.tao.reason,"open":g.council.vocation.orders(g).size(),"credit":s.folk.tao.study.credit,"task":s.saga.event.get("kind","")}))
			if (i+1)%50==0:
				count+=1
				if g.society.wealth(g)!=s.society.base or not g.society.valid(s) or not g.supply.valid(s) or not g.Social.valid(s) or g.People.shell_total(s)!=s.sea.shell_total:
					print("FAIL balances ",s.clock)
					quit(1)
					return
			if (i+1)%18000==0 or i+1==size*10: sample(g)
		if not g.save() or g.vault.restore()!=g.s:
			print("FAIL readback")
			quit(1)
			return
		var prior=g.s
		g=World.new(path)
		if prior.folk!=g.s.folk or prior.annals!=g.s.annals or prior.econ!=g.s.econ or prior.society!=g.s.society:
			print("FAIL reload")
			quit(1)
			return
	print("OK samples=",count)
	quit(0)
