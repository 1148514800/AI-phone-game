extends SceneTree
# Runs only the codec. Inputs and results are temporary files owned by the
# Python harness. No expected answer is passed to this process.
const Prompt = preload("res://direct_prompt.gd")

func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size() != 2:
		quit(2)
		return
	var fixtures = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	var messages := []
	var proposals := []
	for ctx in fixtures.prompts:
		messages.append(Prompt.build(ctx, "offline").messages)
	for row in fixtures.replies:
		proposals.append(Prompt.parse(fixtures.contexts[row[0]], row[1]))
	var file := FileAccess.open(args[1], FileAccess.WRITE)
	if not file:
		quit(3)
		return
	file.store_string(JSON.stringify({"godot": Engine.get_version_info().string,
		"messages": messages, "proposals": proposals}))
	file.close()
	quit()
