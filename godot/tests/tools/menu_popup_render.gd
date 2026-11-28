# Debug render (not headless): godot --path godot --script res://tests/tools/menu_popup_render.gd -- <out dir> [name]
# The online menu with the "Unable to reach the matchmaking server." popup open: border and text must be straight across the book spine.
extends SceneTree
var out := ""
var name_ := "menu_popup"
var ticks := 0
var m: OnlineMenu = null

func _init() -> void:
	GameInput.setup()
	MenuInput.setup()
	var a := OS.get_cmdline_user_args()
	out = a[0]
	if a.size() > 1:
		name_ = a[1]
	SaveData.set_current(SaveData.new_game())

func _process(_d: float) -> bool:
	ticks += 1
	if ticks == 1:
		m = OnlineMenu.new()
		m.page = OnlineMenu.Page.ONLINE
		root.add_child(m)
	elif ticks == 90:
		m.show_notice("Unable to reach the matchmaking server.")
	elif ticks == 130:
		root.get_texture().get_image().save_png("%s/%s.png" % [out, name_])
		return true
	return false
