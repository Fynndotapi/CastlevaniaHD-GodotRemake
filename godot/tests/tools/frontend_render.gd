# Debug render (not headless): godot --path godot --script res://tests/tools/frontend_render.gd -- <out_prefix>
# Draws the front-end pages built from the exe widget tables (main menu, solo lobby, Select Character, Select a Chapter) and saves each as <prefix>_<page>.png.
extends SceneTree
var ticks := 0
var page: Node = null

func _init() -> void:
	GameInput.setup()
	MenuInput.setup()
	SaveData.debug_open_all = false
	SaveData.sel_chapter = 1
	SaveData.sel_hard = false
	var cur := SaveData.current()
	for c in range(1, 7):
		cur.set_cleared(c, false)

func _show(p: Node) -> void:
	if page != null:
		page.queue_free()
	page = p
	root.add_child(page)

func _process(_d: float) -> bool:
	ticks += 1
	var pre: String = OS.get_cmdline_user_args()[0]
	match ticks:
		1: _show(MainMenu.new())
		40: _shot(pre + "_main_menu.png")
		41: _show(SoloLobby.new())
		80: _shot(pre + "_solo_lobby.png")
		81: (page as SoloLobby)._enter(SoloLobby.Mode.CHARS)
		120: _shot(pre + "_select_character.png")
		121: (page as SoloLobby)._enter(SoloLobby.Mode.LOBBY)
		122: (page as SoloLobby)._enter(SoloLobby.Mode.CHAPTERS)
		160: _shot(pre + "_select_chapter.png")
	return ticks > 162

func _shot(path: String) -> void:
	root.get_texture().get_image().save_png(path)
