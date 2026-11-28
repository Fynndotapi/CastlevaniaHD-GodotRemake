# Debug render (not headless): godot --path godot/godot --script res://tests/tools/help_options_render.gd -- <out dir>
# Help & Options page 0x34 (docs/menus/help-options.md), compare with docs/ref/menus/menus_help_01.jpg.
extends SceneTree
var t := 0
func _init() -> void:
	GameInput.setup()
	MenuInput.setup()
	SaveData.set_current(SaveData.new_game())
func _process(_d: float) -> bool:
	t += 1
	if t == 1:
		root.add_child(HelpOptions.create(SaveData.current()))
	if t == 60:
		root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + "/help_options.png")
		return true
	return false
