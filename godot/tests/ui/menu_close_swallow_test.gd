# Headless test: godot --headless --path godot --script res://tests/ui/menu_close_swallow_test.gd
# A button held while a menu closes (B leaving pause / Grimoire) must not fire in play until it is released (V 2026-10-26).
extends SceneTree
var th := TestHarness.new(self)

func _init() -> void:
	await th.setup()
	GameInput.menu_mode = 1
	Input.action_press("soul")
	Input.action_press("left")
	GameInput.menu_mode = 0
	th.check_eq("B held across the close: ignored", [GameInput.held(&"soul"), GameInput.just(&"soul")], [false, false])
	th.check_eq("a direction held across the close still counts", GameInput.held(&"left"), true)
	Input.action_release("soul")
	th.check_eq("after release the button is free again", GameInput.held(&"soul"), false)
	Input.action_press("soul")
	th.check_eq("a new press works", GameInput.held(&"soul"), true)
	Input.action_release("soul")
	Input.action_release("left")
	th.finish()
