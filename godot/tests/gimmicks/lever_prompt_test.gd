# Headless test: tools_ext/godot/Godot_v4.7.2-stable_win64_console.exe --headless --path godot --script res://tests/gimmicks/lever_prompt_test.gd
# The lever shows the RT prompt "Move lever" (text cat 12 idx 33, prompt id 0xc0021) while a player stands in its use box in state 2.
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	var hit := StageHit.load_bin("res://assets/stage00/stage00_00_hit.bin")
	var so := StageObjects.new()
	root.add_child(so)
	so.setup(hit, "00_00", [])
	var lever: LeverSwitch = so.nodes_by_index[55]
	var p := Node2D.new()
	root.add_child(p)
	lever.players = [p]
	p.position = Vector2(100000, 100000)
	await physics_frame
	_check("no prompt with nobody in the box", lever.prompt != null and not lever.prompt.visible)
	_check("prompt text is 'Move lever'", lever.prompt.text == "Move lever", lever.prompt.text)
	p.position = lever.position + Vector2(0, -10)
	await physics_frame
	_check("prompt shows with a player in the use box", lever.prompt.visible and lever._local_in_box(), str(lever.half_w))
	lever.usable = false
	await physics_frame
	_check("prompt hidden once a one-shot lever is spent", not lever.prompt.visible)
	lever.usable = true
	lever.message()
	for i in 6: await physics_frame
	_check("prompt hidden while the lever is thrown (state 3)", not lever.prompt.visible, str(lever.state))
	print("lever_prompt_test: %d fail(s)" % fails)
	quit(1 if fails > 0 else 0)
