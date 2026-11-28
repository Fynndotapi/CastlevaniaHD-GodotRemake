# Headless test: godot --headless --path godot --script res://tests/ui/solo_lobby_layout_test.gd
# Solo lobby fix list MN-solo-lobby-1..4 (docs/menus/solo-lobby.md): layout, Select a Chapter hint, start row, Start the Game SE.
extends SceneTree
var fails := 0

func _init() -> void:
	GameInput.setup()
	MenuInput.setup()
	SaveData.sel_chapter = 1
	SaveData.sel_hard = false
	var lob := SoloLobby.new()
	root.add_child(lob)
	await process_frame
	var l := lob.list
	# MN-solo-lobby-1: layout
	_near("row text x", l.position.x + l.text_x, 842.67)
	var want := [297.33, 344.67, 392.0, 439.33, 534.0]
	for k in 5:
		_near("row %d bottom" % k, l.position.y + l.row_y(k) + l.row_h * 0.5 + SoloLobby.BASE_TO_CENTER, want[k])
	_eq("glyph scale", l.text_scale, Vector2(0.9, 1.0))
	_near("tracking", l.tracking, -2.4)
	_eq("red copy", l.red_offset, Vector2(-0.67, -0.67))
	_near("pen nib x", l.position.x + l.pen_x, 829.33)
	_near("pen nib y = bottom - 11.33", l.position.y + l.row_h * 0.5 + l.pen_dy, want[0] - 11.33)
	_near("hint bottom", lob.hint_label.position.y + lob.hint_label.size.y, 58.0)
	var it: Array = lob.lobby_left_items()
	_near("Single Player centre bottom", it[0].y, 162.67)
	_near("Single Player px", it[0].scale.x * 38.0, 50.67)
	_near("difficulty bottom", it[1].y, 328.0)
	_near("difficulty px", it[1].scale.x * 38.0, 30.4)
	_near("chapter label bottom", it[2].y, 361.33)
	_near("title bottom", it[3].y, 430.0 if it.size() == 4 else 443.33)
	_near("title px y", it[3].scale.y * 38.0, 35.47)
	_near("left centre", SoloLobby.CX, 550.67)
	_near("legend OK text x", lob.legend[0][2].x + 24.0, 902.67)
	_near("legend Back text x", lob.legend[1][2].x + 24.0, 1062.67)
	_near("legend bottom", lob.legend[0][2].y + 10.0, 656.67)
	_eq("legend px", lob.legend_size, 25)
	_eq("from main menu: row 0", [lob.mode, l.index], [SoloLobby.Mode.LOBBY, 0])
	# MN-solo-lobby-2: hint
	l.handle("menu_down")
	_eq("Select a Chapter hint", lob.hint_label.text, "Select a chapter to play.")
	# MN-solo-lobby-3: start row
	lob._enter(SoloLobby.Mode.CHAPTERS)
	lob._on_back()
	_eq("back from Select a Chapter: row 1", l.index, 1)
	lob._enter(SoloLobby.Mode.CHAPTERS)
	lob._on_confirm(0)
	_eq("chapter picked: row 1", [lob.mode, l.index], [SoloLobby.Mode.LOBBY, 1])
	lob._enter(SoloLobby.Mode.CHARS)
	lob._on_back()
	_eq("back from Change Characters: row 0", l.index, 0)
	l.index = 2
	lob._open_grimoire()
	lob.grimoire.closed.emit(false)
	_eq("Grimoire overlay keeps row 2", l.index, 2)
	l.index = 3
	lob._open_shop()
	lob.shop.closed.emit(false)
	_eq("Shop overlay keeps row 3", l.index, 3)
	# MN-solo-lobby-4: Start the Game SE kind 5 = SE_SYS_OK1 only; the other rows keep kind 4
	l.index = 4
	SePlayer.played.clear()
	l.handle("menu_ok")
	_eq("Start the Game SE", SePlayer.played, ["SE_SYS_OK1"])
	print("solo_lobby_layout_test: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(fails)

func _eq(name: String, got, want) -> void:
	if got != want:
		fails += 1
		print("FAIL ", name, ": got ", got, " want ", want)

func _near(name: String, got: float, want: float) -> void:
	if absf(got - want) > 0.05:
		fails += 1
		print("FAIL ", name, ": got ", got, " want ", want)
