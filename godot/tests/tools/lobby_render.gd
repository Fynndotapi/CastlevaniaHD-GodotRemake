# Debug render (not headless): godot --path godot --script res://tests/tools/lobby_render.gd -- <out.png> [chars|chapters]
extends SceneTree
var ticks := 0
var lob: Node
func _init() -> void:
	GameInput.setup()
	MenuInput.setup()
	SaveData.set_current(SaveData.new_game())
	lob = SoloLobby.new()
	root.add_child(lob)
func _process(_d: float) -> bool:
	ticks += 1
	if ticks == 4:
		var mode := OS.get_cmdline_user_args()[1] if OS.get_cmdline_user_args().size() > 1 else "chapters"
		lob._enter(SoloLobby.Mode.CHAPTERS if mode == "chapters" else SoloLobby.Mode.CHARS)
		lob.list.index = (int(OS.get_cmdline_user_args()[2]) if OS.get_cmdline_user_args().size() > 2 else 3) if mode == "chapters" else 0
		lob.list._scroll()
	if ticks == 14:
		root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	return ticks > 16
