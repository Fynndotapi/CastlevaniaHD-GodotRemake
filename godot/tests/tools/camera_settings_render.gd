# Debug render (not headless): godot --path godot/godot --script res://tests/tools/camera_settings_render.gd -- <out dir>
# Camera Settings page 0x3a (docs/menus/camera-settings.md). camera_settings.png = the rows; camera_settings_zoom.png = the zoom list (state 5) on slot 2.
extends SceneTree
var t := 0
var c: CameraSettings
func _init() -> void:
	GameInput.setup()
	MenuInput.setup()
	SaveData.set_current(SaveData.new_game())
func _process(_d: float) -> bool:
	t += 1
	if t == 1:
		c = CameraSettings.create(SaveData.current())
		root.add_child(c)
	if t == 60:
		root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + "/camera_settings.png")
		c.handle("menu_down")
		c.handle("menu_ok")
		c.handle("menu_down")
		c.handle("menu_ok")
		c.handle("menu_down")
	if t == 120:
		root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + "/camera_settings_zoom.png")
		return true
	return false
