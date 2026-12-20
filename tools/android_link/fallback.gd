extends SceneTree

func _init():
	var bridge=load("res://secure_link.gd")
	var ok=OS.get_name()!="Android" and not bridge.available()
	ok=ok and bridge.restore().is_empty() and bridge.forget()
	ok=ok and not bridge.store("https://example.invalid","fixture-only-android-no-account")
	print("PASS session-only fallback outside Android" if ok else "FAIL insecure fallback")
	quit(0 if ok else 1)
