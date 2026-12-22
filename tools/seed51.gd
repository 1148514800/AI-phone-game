extends SceneTree
# Synthetic, private-data-free save made by running this script against 5.0.
# Fixture setup is intentionally separate from the touch replay.
func _initialize():
	var folder=OS.get_cmdline_user_args()[0]
	var g=preload("res://expedition.gd").new(folder)
	var s=g.s
	assert(not s.has("roster") and s.folk.size()==5)
	s.reach.seed=71
	s.begun=true
	s.p.pos=Vector2(168,115)
	g.sea.tick(g)
	for id in ["reef_crab","reef_manta","reef_mother"]:
		g.combat.harm(g,g.by_id(id),5000)
	s.sea.crew[1].pos=Vector2(170.6,115.6)
	s.sea.crew[1].memory=["港口的孩子让我带一封家书"]
	s.sea.crew[1].bond=2
	s.sea.crew[1].skill=true
	s.sea.crew[1].wait=45.0
	s.sea.crew[1].job="盐栈掌柜"
	s.sea.salt=2
	s.sea.harvest=50.0
	s.sea.stage=7
	s.sea.cape=true
	s.sea.wear=true
	s.sea.ending="school"
	for k in ["sea_promise","sea_spell","sea_verdict","sea_cloak"]: s.done[k]=true
	g.study.equip(g,"player","blade")
	g.guild.remember(g,"shi","arrival","我想看看月盐田")
	g.study.equip(g,"shi","lens")
	g.study.learn(g,"shi","bolt")
	var ok=g.save()
	print("5.0 save=",ok," world=",s.world," file=",g.vault.versions())
	quit(int(not ok))
