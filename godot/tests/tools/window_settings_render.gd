# Debug render (not headless): godot --path godot/godot --script res://tests/tools/window_settings_render.gd -- <out dir>
# Window Settings page 0x16 (docs/menus/window-settings.md). window_settings.png = both previews at the defaults; window_settings_edit.png = the
# selection BG G row in edit mode after a few steps (preview follows, markers animated, red copies on the row).
extends SceneTree
var t := 0
var w: WindowSettings
func _init() -> void:
	GameInput.setup()
	MenuInput.setup()
	SaveData.set_current(SaveData.new_game())
func _process(_d: float) -> bool:
	t += 1
	if t == 1:
		w = WindowSettings.create(SaveData.current())
		root.add_child(w)
	if t == 60:
		root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + "/window_settings.png")
		for i in 4:
			w.handle("menu_down")
		w.handle("menu_ok")
		for i in 30:
			w.handle("menu_right", false)
	if t == 75:
		root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + "/window_settings_edit.png")
		return true
	return false
