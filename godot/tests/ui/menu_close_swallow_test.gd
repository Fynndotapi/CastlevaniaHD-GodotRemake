# Headless test: godot --headless --path godot --script res://tests/ui/menu_close_swallow_test.gd
# A button held while a menu closes (B leaving pause / Grimoire) must not fire in play until it is released (V 2026-10-26).
extends SceneTree
var fails := 0

func _eq(name: String, got, want) -> void:
	if got != want:
		fails += 1
		print("FAIL ", name, ": got ", got, " want ", want)

func _init() -> void:
	GameInput.setup()
	GameInput.menu_mode = 1
	Input.action_press("soul")
	Input.action_press("left")
	GameInput.menu_mode = 0
	_eq("B held across the close: ignored", [GameInput.held(&"soul"), GameInput.just(&"soul")], [false, false])
	_eq("a direction held across the close still counts", GameInput.held(&"left"), true)
	Input.action_release("soul")
	_eq("after release the button is free again", GameInput.held(&"soul"), false)
	Input.action_press("soul")
	_eq("a new press works", GameInput.held(&"soul"), true)
	Input.action_release("soul")
	Input.action_release("left")
	print("menu_close_swallow_test: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(fails)
