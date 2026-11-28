# Debug render (not headless): godot --path godot/godot --script res://tests/tools/sound_settings_render.gd -- <out dir>
# Sound Settings page 0x15 (docs/menus/sound-settings.md); compare with docs/ref/menus/menus_sound_01.jpg. SFX set to 60 to show a part-filled bar.
extends SceneTree
var t := 0
func _init() -> void:
	GameInput.setup()
	MenuInput.setup()
	SaveData.set_current(SaveData.new_game())
func _process(_d: float) -> bool:
	t += 1
	if t == 1:
		SaveData.current().block[SaveData.O_VOLUMES + 1] = 60
		root.add_child(SoundSettings.create(SaveData.current()))
	if t == 60:
		root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + "/sound_settings.png")
		return true
	return false
