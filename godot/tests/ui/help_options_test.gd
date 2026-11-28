# Help & Options page 0x34 from the exe (docs/menus/help-options.md): widget layout, hints, legend, wrap, B, in-stage flag.
extends SceneTree
var fails := 0

func _eq(name: String, got, want) -> void:
	if got == want:
		print("PASS ", name)
	else:
		fails += 1
		print("FAIL ", name, "  got ", got, " want ", want)

func _near(name: String, got, want, tol := 0.01) -> void:
	var ok := false
	if got is Vector2:
		ok = got.distance_to(want) <= tol
	else:
		ok = absf(float(got) - float(want)) <= tol
	if ok:
		print("PASS ", name)
	else:
		fails += 1
		print("FAIL ", name, "  got ", got, " want ", want)

func _init() -> void:
	GameInput.setup()
	MenuInput.setup()
	SaveData.set_current(SaveData.new_game())
	var h := HelpOptions.create(SaveData.current())
	root.add_child(h)
	await process_frame
	_eq("rows (16/434, 237, 236, 52, 7)", h.list.rows.map(func(r): return r.text), ["How to Play", "Controls", "Settings", "Monster Compendium", "Item Compendium"])
	_eq("hints (16/537, 193, 538, 573, 574)", h.list.rows.map(func(r): return r.hint), ["View instructions on how to play.", "View the game's controls.", "Change various game options.", "View a list of monsters you have encountered in the game.", "View a list of items you have obtained."])
	_eq("cursor starts on the first enabled row (Settings; ours while rows 0 / 1 are greyed)", [h.list.index, h.hint_label.text], [2, "Change various game options."])
	_near("row 0 text x (1300 x 2/3)", h.list.position.x + h.list.text_x, 866.67)
	_near("row 0 text bottom (470 x 2/3)", h.list.position.y + h.list.row_y(0) + h.list.row_h * 0.5 + 13.3, 313.33)
	_near("row 4 text bottom (726 x 2/3)", h.list.position.y + h.list.row_y(4) + h.list.row_h * 0.5 + 13.3, 484.0)
	_near("glyph scale 1.2 x 1.4 (x 2/3)", h.list.text_scale, Vector2(0.8, 0.9333), 0.001)
	_near("pen nib x (1280 x 2/3)", h.list.position.x + h.list.pen_x, 853.33)
	_near("red copy (-1, -1) x 2/3", h.list.red_offset, Vector2(-0.6667, -0.6667), 0.001)
	_near("legend OK glyph cell (1300, 803) x 2/3", h.legend[0][2] + Vector2(-12, -14.67), Vector2(866.67, 535.33), 0.02)
	_near("legend Back glyph cell (1540, 803) x 2/3", h.legend[1][2] + Vector2(-12, -14.67), Vector2(1026.67, 535.33), 0.02)
	_eq("page pictures play_L0 / play_R0", [h.pic_l != null, h.pic_r != null], [true, true])
	_near("title tracking -100 -> -2.4 px", HelpOptions.TITLE_TRACK, -2.4, 0.001)
	_eq("not in a stage by default", h.in_stage, false)
	# wrap: up from row 0 lands on row 4 (the greyed rows are skipped by the cursor rule of MenuList only if disabled-skipping is on)
	h.list.index = 2
	h.list.handle("menu_down")
	h.list.handle("menu_down")
	h.list.handle("menu_down")
	_eq("down from row 4 wraps to an enabled row", h.list.index in [0, 2], true)
	var closed := []
	h.closed.connect(func(): closed.append(1))
	h._on_back()
	_eq("B on the top list: closed", closed, [1])
	var hs := HelpOptions.create(SaveData.current(), true)
	_eq("in-stage flag", hs.in_stage, true)
	hs.free()
	h.queue_free()
	await process_frame
	print("help_options_test: ", "OK" if fails == 0 else "%d FAIL(S)" % fails)
	quit(fails)
