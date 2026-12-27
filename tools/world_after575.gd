extends "res://tests/play57.gd"
# Accelerated, offline touch-pilot regression with prior knowledge of the world.
# --headless --fixed-fps 30 --script ... -- fresh ABSOLUTE_EMPTY_OUTPUT 2400 fast
# Uses the unmodified main.gd, never attempts to capture a GPU image.
func capture_script():
	return preload("res://main.gd")

func still():
	if frames%900!=0: return
	var g=app.g
	var s=g.s
	var marks={}
	for k in s.wild.trails:
		marks[k]=s.wild.trails[k].step
	print("POST ",JSON.stringify({"frame":frames,"clock":s.clock,"screen":app.page,"x":s.p.pos.x,"y":s.p.pos.y,"flags":s.done.keys(),
		"garden":s.garden.mode,"bags":s.pack.size(),"food":s.food,"health":s.p.hp,"skills":s.skills,"equipment":s.study.slots,
		"trails":marks,"discoveries":s.wild.notes.get("player",{}),"trips":s.society.trips.player,"events":s.annals.serial,
		"saves":g.vault.seq,"failed":g.vault.failed,"goal":goal,"move_frames":walking,"fight_frames":fighting,"menus":tabs}))
