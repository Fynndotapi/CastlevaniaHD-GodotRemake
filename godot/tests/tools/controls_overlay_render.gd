# Debug render (not headless): godot --path godot/godot --script res://tests/tools/controls_overlay_render.gd -- <out dir>
# Help & Options -> Controls overlay (docs/menus/controls.md); compare with docs/ref/menus/menus_help_controls_01.jpg.
extends SceneTree
var t := 0
var h: HelpOptions
func _init() -> void:
	GameInput.setup()
	MenuInput.setup()
	SaveData.set_current(SaveData.new_game())
func _process(_d: float) -> bool:
	t += 1
	if t == 1:
		h = HelpOptions.create(SaveData.current())
		root.add_child(h)
	if t == 30:
		h.list.index = 1
		h.list.confirm()
	if t == 70:
		root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + "/controls_overlay.png")
		return true
	return false
