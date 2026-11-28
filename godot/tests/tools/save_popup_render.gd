# Debug render (not headless): godot --path godot/godot --script res://tests/tools/save_popup_render.gd -- <out dir>
# The lobby popup over the main menu book: "Saving…" gauge at 60, then "Create save data now?" (Yes / No) and type 3 (16/389, Back).
extends SceneTree
var out := ""
var ticks := 0
var p: LobbyPopup = null

func _init() -> void:
	GameInput.setup()
	MenuInput.setup()
	out = OS.get_cmdline_user_args()[0]
	SaveData.set_current(SaveData.new_game())

func _process(_d: float) -> bool:
	ticks += 1
	if ticks == 1:
		var f := MainMenu.new() if ClassDB.class_exists("MainMenu") or ResourceLoader.exists("res://ui/screens/main_menu.gd") else MenuFrame.new()
		root.add_child(f)
		p = LobbyPopup.new()
		f.add_child(p)
		p.show_popup(LobbyPopup.TYPE_GAUGE, 0xb0015)
		p.value = 60.0
	elif ticks == 60:
		root.get_texture().get_image().save_png("%s/save_popup_gauge.png" % out)
		p.show_popup(LobbyPopup.TYPE_YES_NO, 0x100194)
	elif ticks == 80:
		root.get_texture().get_image().save_png("%s/save_popup_yesno.png" % out)
		p.show_popup(LobbyPopup.TYPE_BACK, 0x100185)
	elif ticks == 100:
		root.get_texture().get_image().save_png("%s/save_popup_back.png" % out)
		return true
	return false
