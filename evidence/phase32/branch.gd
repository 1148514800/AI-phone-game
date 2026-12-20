extends SceneTree
# Controlled discovery fixture. One fact changes while stocks and seed stay equal.
const Game=preload("res://expedition.gd")
func _initialize(): call_deferred("play")

func play():
	var g=Game.new("user://event-source-"+Crypto.new().generate_random_bytes(8).hex_encode())
	var s=g.s
	s.reach.seed=71
	s.market.medicine=2
	s.camp_stock=3
	g.tales.post(g)
	print("Stocked and no discovery. Event ",s.saga.event)
	if s.saga.event:
		quit(1)
		return
	s.reach.seen.glade=true
	for i in 25*150:
		g.tick(.04,Vector2.ZERO,false)
		if s.saga.completed: break
	var q=s.saga
	if not q.completed:
		quit(2)
		return
	var event=q.chronicle[0]
	print("With glade discovery ",JSON.stringify(event))
	var ok=event.title=="石滩清障" and g.save() and g.vault.restore().saga==q and s.reach.credit==3
	for id in event.kills:
		ok=ok and id!="player" and s.folk[id].bag.count("ore_band1")==1
	print("PASS controlled discovery and ore" if ok else "FAIL controlled discovery")
	quit(int(not ok))
