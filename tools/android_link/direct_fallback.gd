extends SceneTree

const Link=preload("res://secure_link.gd")

func _init():
	var ok=OS.get_name()!="Android" and not Link.available()
	ok=ok and Link.restore_direct().is_empty() and Link.restore_usage().is_empty()
	ok=ok and not Link.store_direct({"key":"fixture-only"}) and not Link.store_usage({"calls":1})
	ok=ok and Link.forget_direct() and not Link.protect_input(true)
	ok=ok and Link._decode("").is_empty() and Link._decode('{"calls":1}').get("calls")==1
	for damaged in [null,"!","{","{}","[]",'{"error":false}']:
		ok=ok and Link._decode(damaged)=={"error":true}
	print("PASS direct bridge fails closed without Android and rejects damaged records" if ok else "FAIL direct bridge")
	quit(0 if ok else 1)
