# Debug render (not headless): godot --path godot/godot --script res://tests/tools/screen_settings_render.gd -- <out dir>
# Screen Settings page 0x39 (docs/menus/screen-settings.md; compare docs/ref/menus/menus_screen_01.jpg). screen_settings.png = the rows;
# screen_settings_off.png = state 3 after a right press (Off, the right arrow animating).
extends SceneTree
var t := 0
var s: ScreenSettings
func _init() -> void:
	GameInput.setup()
	MenuInput.setup()
	SaveData.set_current(SaveData.new_game())
func _process(_d: float) -> bool:
	t += 1
	if t == 1:
		s = ScreenSettings.create(SaveData.current())
		root.add_child(s)
	if t == 60:
		root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + "/screen_settings.png")
		s.handle("menu_ok")
		s.handle("menu_right")
	if t == 64:
		root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + "/screen_settings_off.png")
		return true
	return false
