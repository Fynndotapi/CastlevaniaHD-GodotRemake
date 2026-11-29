# Debug render (not headless): godot --path godot/godot --script res://tests/tools/sound_settings_render.gd -- <out dir>
# Sound Settings page 0x15 (docs/menus/sound-settings.md); compare with docs/ref/menus/menus_sound_01.jpg. SFX set to 60 to show a part-filled bar.
# sound_settings.png = mode 0; sound_settings_songs.png = the jukebox in mode 2 (chapters 1 and 6 cleared, song cursor 3).
extends SceneTree
var t := 0
var s: SoundSettings
func _init() -> void:
	GameInput.setup()
	MenuInput.setup()
	var sv := SaveData.new_game()
	sv.set_cleared(1, false)
	sv.set_cleared(6, false)
	SaveData.set_current(sv)
func _process(_d: float) -> bool:
	t += 1
	if t == 1:
		SaveData.current().block[SaveData.O_VOLUMES + 1] = 60
		s = SoundSettings.create(SaveData.current())
		root.add_child(s)
	if t == 60:
		root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + "/sound_settings.png")
		s.list.index = 4
		s.enter_slots()
		s.slot_move(1)
		s.song_cur = 3
		s.enter_songs()
	if t == 120:
		root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + "/sound_settings_songs.png")
		return true
	return false
