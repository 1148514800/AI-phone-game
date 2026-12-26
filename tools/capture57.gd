extends "res://tests/play57.gd"
# A lock screen or occluded game window can prevent automatic drawing on macOS.
# Render the actual root viewport even in the absence of a window swap.
var last_draw=-1
var draws=0
var budget_stamp=-1

func monitor():
	super.monitor()
	if not DisplayServer.window_can_draw() or Engine.get_frames_drawn()==last_draw:
		RenderingServer.force_draw(false,0.0)
		draws+=1
	last_draw=Engine.get_frames_drawn()
	if frames%900==0: print("render57 ",frames," drawn=",last_draw," forced=",draws," can_draw=",DisplayServer.window_can_draw())
	if real:
		var plans=app.ai.pool.plan_times
		if plans and plans.back()!=budget_stamp:
			budget_stamp=plans.back()
			app.ai.pool.quiet_until=maxi(app.ai.pool.quiet_until,budget_stamp+240000)
