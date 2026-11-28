# Debug render (not headless): godot --path godot/godot --script res://tests/tools/how_to_play_render.gd -- <out dir>
# How to Play topic list (page 0x35, compare with docs/ref/menus/menus_howtoplay_01.jpg) and topic page 0x36 (Double Jump).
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
	if t == 20:
		h._open_how_to_play(false)
	if t == 80:
		root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + "/how_to_play_list.png")
		h._open_topic(1, false)
	if t == 140:
		root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + "/how_to_play_topic.png")
		return true
	return false
