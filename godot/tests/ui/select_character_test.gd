# Headless test: godot --headless --path godot --script res://tests/ui/select_character_test.gd
# Select Character fix list MN-select-character-1..5 (docs/menus/select-character.md): layout, scroll / LT / RT / fresh-press wrap, SEs,
# select voice + popup sprites, biography page.
extends SceneTree
var fails := 0

func _init() -> void:
	SaveData.debug_open_all = false
	GameInput.setup()
	MenuInput.setup()
	SaveData.sel_chapter = 1
	SaveData.sel_hard = false
	SaveData.sel_char = SaveData.SOMA
	var lob := SoloLobby.new()
	root.add_child(lob)
	await process_frame
	lob._enter(SoloLobby.Mode.CHARS)
	var l := lob.list
	# MN-select-character-1: layout
	_near("name x", l.position.x + l.text_x, 362.67)
	for k in 3:
		_near("name %d bottom" % k, l.position.y + l.row_y(k) + l.row_h * 0.5 + SoloLobby.BASE_TO_CENTER, 260.67 + 120.0 * k)
	_near("pitch", l.row_h, 120.0)
	_eq("glyph scale 30.4 px", l.text_scale, Vector2(0.8, 0.8))
	_near("tracking", l.tracking, -2.4)
	_eq("red copy", l.red_offset, Vector2(-0.67, -0.67))
	_near("nib x", l.position.x + l.pen_x, 356.67)
	_near("nib y = name bottom - 10", l.position.y + l.row_h * 0.5 + l.pen_dy, 260.67 - 10.0)
	_near("scrollbar x", l.position.x + l.size.x - 18.0, 718.0)
	_near("scrollbar y", l.position.y + l.bone_y, 213.33)
	_near("scrollbar length", l.bone_len, 384.0)
	_near("hint bottom", lob.hint_label.position.y + lob.hint_label.size.y, 58.0)
	_near("legend OK text x", lob.legend[0][2].x + 24.0, 436.0)
	_near("legend Back text x", lob.legend[1][2].x + 24.0, 596.0)
	_near("legend bottom", lob.legend[0][2].y + 10.0, 658.67)
	_eq("legend px", lob.legend_size, 25)
	# MN-select-character-2: input
	_eq("start top = clamp(cursor - 1)", [l.index, l.top], [0, 0])
	SaveData.sel_char = 5   # Richter, list index 6
	lob._enter(SoloLobby.Mode.CHARS)
	_eq("start top for index 6", [l.index, l.top], [6, 5])
	SaveData.sel_char = SaveData.SOMA
	lob._enter(SoloLobby.Mode.CHARS)
	for i in 4:
		l.handle("menu_down")
	_eq("down x4: cursor 4 on the middle row", [l.index, l.top], [4, 3])
	l.handle("menu_up")
	_eq("up keeps the middle row", [l.index, l.top], [3, 2])
	lob._enter(SoloLobby.Mode.CHARS)
	lob._on_button("menu_rt")
	_eq("RT from 0", [l.index, l.top], [2, 2])
	lob._on_button("menu_lt")
	_eq("LT back", [l.index, l.top], [0, 0])
	lob._on_button("menu_lt")
	_eq("LT clamps", [l.index, l.top], [0, 0])
	var n := l.rows.size()
	for i in 6:
		lob._on_button("menu_rt")
	_eq("RT clamps at the end", [l.index, l.top], [n - 1, n - 3])
	l.handle("menu_down", false)
	_eq("held down at the end does not wrap", [l.index, l.top], [n - 1, n - 3])
	l.handle("menu_down", true)
	_eq("fresh press wraps", [l.index, l.top], [0, 0])
	l.handle("menu_up", false)
	_eq("held up at row 0 does not wrap", [l.index, l.top], [0, 0])
	l.handle("menu_up", true)
	_eq("fresh up wraps to the end", [l.index, l.top], [n - 1, n - 3])
	# MN-select-character-3: sounds
	lob._enter(SoloLobby.Mode.CHARS)
	SePlayer.played.clear()
	l.handle("menu_ok")
	_eq("A on a row = kind 4 only", SePlayer.played, ["SE_SYS_CURSOL2", "SE_SYS_OK2"])
	l._process(1.0)
	_eq("popup open, no page / popup SE", [lob.popup_open, SePlayer.played.size()], [true, 2])
	SePlayer.played.clear()
	lob.color_input("menu_right")
	_eq("colour move = kind 2", SePlayer.played, ["SE_SYS_CURSOL"])
	lob.color_input("menu_left")
	lob.color_input("menu_left", false)
	_eq("wrap not on a held repeat", lob.popup_sel, 0)
	lob.color_input("menu_left", true)
	_eq("wrap on a fresh press", lob.popup_sel, 7)
	# MN-select-character-4: voice + sprites
	_eq("Soma voice", lob.select_voice(1, false), "VX_SOM_SELECT")
	_eq("Soma voice, RT held", lob.select_voice(1, true), "VXJ_SOM_SELECT")
	_eq("Maria voice", lob.select_voice(9, false), "VX_MAR_SELECT")
	_eq("Simon has no voice", lob.select_voice(10, false), "")
	_near("Soma feet y", SoloLobby.swatch_feet_y(1), 414.67)
	_near("Alucard feet y", SoloLobby.swatch_feet_y(2), 381.33)
	_eq("8 swatches at scale 1.333", [lob.swatches.size(), lob.swatches[0].scale.x > 1.33 and lob.swatches[0].scale.x < 1.34], [8, true])
	_near("popup A glyph drawn at own size x 2/3 (MN-select-character-4, f1 not a scale)", lob.glyphs[0].scale.x, 2.0 / 3.0)
	_near("swatch 3 x", lob.swatches[3].position.x, 502.0 + 240.0)
	_near("swatch y", lob.swatches[0].position.y, 414.67)
	_eq("frame + arrows exist", [lob.waku != null, lob.arrows[0] != null, lob.arrows[1] != null], [true, true, true])
	_eq("frame on swatch 7", lob.waku.position, Vector2(502.0 + 560.0, 426.0))
	_eq("arrows at the end: left only", [lob.arrows[0].visible, lob.arrows[1].visible], [true, false])
	lob.color_input("menu_left")
	lob.color_input("menu_left")
	lob.color_input("menu_left")
	lob.color_input("menu_left")
	lob.color_input("menu_left")
	lob.color_input("menu_left")
	lob.color_input("menu_left")
	_eq("arrows at 0: right only", [lob.arrows[0].visible, lob.arrows[1].visible], [false, true])
	lob.rt_test = 1
	SePlayer.played.clear()
	lob.color_input("menu_ok")
	_eq("colour A: kind 8 + Japanese voice with RT", SePlayer.played, ["SE_SYS_OK2", "VXJ_SOM_SELECT"])
	_eq("chosen sprite set", lob.sel_sprite == lob.swatches[0], true)
	lob.rt_test = -1
	SePlayer.played.clear()
	lob._process(1.1)
	_eq("kind 6 after the 1.0 s wait", SePlayer.played.has("SE_SYS_PAGE"), true)
	_eq("back in the lobby", lob.mode, SoloLobby.Mode.LOBBY)
	lob._enter(SoloLobby.Mode.CHARS)
	l.handle("menu_ok")
	l._process(1.0)
	SePlayer.played.clear()
	lob.rt_test = 0
	lob.color_input("menu_ok")
	_eq("colour A: English voice without RT", SePlayer.played, ["SE_SYS_OK2", "VX_SOM_SELECT"])
	lob.popup_wait = -1.0
	SePlayer.played.clear()
	lob.color_input("menu_cancel")
	_eq("B in the popup = kind 0", SePlayer.played, ["SE_SYS_CANSEL"])
	# MN-select-character-5: biography
	lob._enter(SoloLobby.Mode.CHARS)
	l.index = 1
	l.top = 0
	SePlayer.played.clear()
	lob._on_button("menu_y")
	_eq("Y: bio page, kind 4 then 6", [lob.mode, SePlayer.played], [SoloLobby.Mode.BIO, ["SE_SYS_CURSOL2", "SE_SYS_OK2", "SE_SYS_PAGE"]])
	_eq("bio of Alucard", lob.bio_char, 2)
	_eq("name", SoloLobby.char_name(lob.bio_char), "Alucard")
	_eq("bio text", lob.bio_text(2).begins_with("The dhampir son of Dracula"), true)
	_eq("Soma bio text", lob.bio_text(1).begins_with("The reincarnation of Dracula."), true)
	_eq("Fuma has no extracted text", lob.bio_text(11), "")
	_eq("legend B Back", lob.legend[0][1], "Back")
	_near("legend B x", lob.legend[0][2].x + 24.0, 522.67)
	_near("legend B bottom", lob.legend[0][2].y + 10.0, 658.67)
	SePlayer.played.clear()
	lob.bio_input("menu_cancel")
	_eq("B: back to the list on the same row, kind 0 + 6", [lob.mode, l.index, SePlayer.played], [SoloLobby.Mode.CHARS, 1, ["SE_SYS_CANSEL", "SE_SYS_PAGE"]])
	lob._enter(SoloLobby.Mode.CHARS)
	_eq("MN-select-character-7: markers MenuMarker at (523.33, 195.33) / (523.33, 595.33)", [lob.smk_up.position, lob.smk_down.position, lob.smk_up.kind, lob.smk_down.kind], [Vector2(523.33, 195.33), Vector2(523.33, 595.33), MenuMarker.UP, MenuMarker.DOWN])
	lob.smk_up.pulse_t = 0.0; lob.smk_down.pulse_t = 0.0
	lob._on_button("menu_lt")
	_eq("LT pulses the up marker", [lob.smk_up.pulse_t > 0.0, lob.smk_down.pulse_t > 0.0], [true, false])
	print("select_character_test: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(fails)

func _eq(name: String, got, want) -> void:
	if got != want:
		fails += 1
		print("FAIL ", name, ": got ", got, " want ", want)

func _near(name: String, got: float, want: float) -> void:
	if absf(got - want) > 0.05:
		fails += 1
		print("FAIL ", name, ": got ", got, " want ", want)
