extends "res://tests/agent53.gd"
# Causal comparison with no model. Fork one save, inject one permissible
# route, then run equal intervals with ordinary rules and the same input.
var base="user://route575-"+Crypto.new().generate_random_bytes(9).hex_encode()
var path=""
var digest=""

func observe(g,seconds):
	var s=g.s
	var f=s.folk.wu
	var notes=s.wild.notes.get("wu",{})
	var row={"elapsed":seconds,"notes":notes.duplicate(),"research":f.study.notes.duplicate(),
		"gale_practice":f.study.xp.get("gale",0),"gale_mastered":g.study.advanced(g,"wu","gale"),
		"trips":f.trips,"rations":f.rations,"role":s.annals.people.wu.role,"purpose":s.annals.people.wu.purpose,
		"review_if_due":g.society.life.weigh(g,"wu"),"unresolved_if_free":g.wild.inquiry.choices(g,"wu"),
		"mission":f.mission,"jobs":f.jobs.duplicate(),"first_seen":{}}
	for k in g.wild.KEYS: row.first_seen[k]=s.wild.trails[k].first
	return row

func trial(k):
	var folder=base+"-"+k
	DirAccess.make_dir_recursive_absolute(folder)
	var target=folder+"/000000000001.sav"
	check(DirAccess.copy_absolute(ProjectSettings.globalize_path(path),ProjectSettings.globalize_path(target))==OK and FileAccess.get_sha256(target)==digest,"identical root snapshot "+k)
	var g=W.new(folder)
	var f=g.s.folk.wu
	var before=observe(g,0)
	var ctx=g.plan_context("wu","field")
	check(ctx.options.has_all(["seek_rill","seek_chime"]),"same two legal options "+k)
	check(g.accept_plan("wu","seek_"+k,"想亲自核对印记。","模拟","field"),"synthetic choice "+k)
	var rows=[before]
	var returned=false
	for i in 6000:
		g.tick(.1,Vector2.ZERO,false)
		if not returned and f.trips>0 and f.jobs.is_empty():
			returned=true
			rows.append(observe(g,(i+1)/10.0))
			check(g.wild.inquiry.rank(g,"wu",k)==2 and not f.lost,"physical verification "+k)
		if i+1 in [1200,3000,6000]:
			check(g.save(),"checkpoint "+k)
			var recorded=observe(g,(i+1)/10.0)
			g=W.new(folder)
			f=g.s.folk.wu
			check(not g.vault.recovered and recorded==observe(g,(i+1)/10.0),"cold restore "+k)
			rows.append(recorded)
	check(returned,"return home "+k)
	print("BRANCH ",JSON.stringify({"injected":k,"root_sha256":digest,"data":rows}))
	return rows

func run():
	var args=OS.get_cmdline_user_args()
	if args:
		path=args[0]
		check(FileAccess.get_sha256(path)=="3f919cf63b8feac6996ad56075526103043735f3e255e3d8f149fa47c1f40c46","baseline snapshot")
		if errors: quit(1); return
	else:
		var g=W.new(base)
		g.s.clock=125.0
		g.s.folk.wu.at=0.0
		g.s.folk.wu.rations=2
		if g.s.has("first"): g.s.first.active=false
		check(g.save(),"baseline snapshot")
		path=base+"/%012d.sav"%g.vault.seq
	digest=FileAccess.get_sha256(path)
	var a=trial("chime")
	var b=trial("rill")
	check(a.front()==b.front(),"same actor, profile and opportunities")
	check("gale" in a[1].research and "gale" not in b[1].research,"field study reflects an already known ability")
	check("chime" not in a[1].unresolved_if_free and "rill" not in b[1].unresolved_if_free,"a verified lead leaves the next shortlist")
	print("CONTRAST575 failures=",errors)
	quit(int(errors>0))
