# Debug render (not headless): godot --path godot --script res://tests/tools/lobby_color_render.gd -- <out.png> [char id]
# Solo lobby, Change Characters with the cursor on Alucard (<out>_list.png), colour popup of the given character (default 2 Alucard): the 8 idle swatches with palettes 0-7, then picks
# colour 0 and saves a second image <out>_card.png with card 1 (portrait + name) after the choice.
extends SceneTree
var frames := 0
var lob: SoloLobby
var cid := 2
var out := "user://lobby_color.png"

func _init() -> void:
	GameInput.setup()
	MenuInput.setup()
	SaveData.set_current(SaveData.new_game())
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	if args.size() > 1:
		cid = int(args[1])
	lob = SoloLobby.new()
	root.add_child(lob)

func _process(_d: float) -> bool:
	frames += 1
	if frames == 3:
		lob._enter(SoloLobby.Mode.CHARS)
	if frames == 4:
		lob.list.index = 1
		lob.list._scroll()
		lob.list._place_pen()
		lob._on_moved(1)
		lob.list.queue_redraw()
	if frames == 7:
		root.get_texture().get_image().save_png(out.get_basename() + "_list.png")
		lob._open_color(cid)
	if frames == 10:
		root.get_texture().get_image().save_png(out)
		lob.popup_sel = 0
		lob._confirm_color()
	if frames == 14:
		root.get_texture().get_image().save_png(out.get_basename() + "_card.png")
		print("saved ", out, " sel_char=", SaveData.sel_char)
		return true
	return false
