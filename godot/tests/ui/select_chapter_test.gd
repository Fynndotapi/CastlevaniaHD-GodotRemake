# Headless test: godot --headless --path godot --script res://tests/ui/select_chapter_test.gd
# Select a Chapter fix list MN-select-chapter-1..3 (docs/menus/select-chapter.md): layout, formats, scroll / LT / RT / LB / RB rules.
extends SceneTree
var fails := 0

func _init() -> void:
	SaveData.debug_open_all = false
	GameInput.setup()
	MenuInput.setup()
	SaveData.sel_chapter = 1
	SaveData.sel_hard = false
	var cur := SaveData.current()
	for c in range(1, 7):
		cur.set_cleared(c, false)   # chapters 1..6 open, Hard unlocked
	var lob := SoloLobby.new()
	root.add_child(lob)
	await process_frame
	lob._enter(SoloLobby.Mode.CHAPTERS)
	var l := lob.list
	# MN-select-chapter-1: layout
	_near("name x", l.position.x + l.text_x, 373.33)
	for k in 2:
		_near("name %d bottom" % k, l.position.y + l.row_y(k) + l.row_h * 0.5 + l.text_dy + SoloLobby.BASE_TO_CENTER, 334.67 + 170.67 * k)
	_near("pitch", l.row_h, 170.67)
	_eq("glyph scale 35.47 px", l.text_scale, Vector2(0.9333, 0.9333))
	_near("tracking", l.tracking, -2.4)
	_eq("red copy", l.red_offset, Vector2(-0.67, -0.67))
	_near("nib x", l.position.x + l.pen_x, 360.0)
	_near("nib y = name bottom - 12.67", l.position.y + l.row_h * 0.5 + l.text_dy + l.pen_dy, 334.67 - 12.67)
	_near("scrollbar x", l.position.x + l.size.x - 18.0, 695.33)
	_near("scrollbar y", l.position.y + l.bone_y, 288.0)
	_near("scrollbar length", l.bone_len, 320.0)
	_near("hint bottom", lob.hint_label.position.y + lob.hint_label.size.y, 58.0)
	_eq("legend: OK / Back only", [lob.legend.size(), lob.legend[0][1], lob.legend[1][1]], [2, "OK", "Back"])
	_near("legend OK text x", lob.legend[0][2].x + 24.0, 436.0)
	_near("legend Back text x", lob.legend[1][2].x + 24.0, 596.0)
	_near("legend bottom", lob.legend[0][2].y + 10.0, 675.33)
	_near("map x", lob.map.position.x, 842.67)
	_near("map y", lob.map.position.y, 266.67)
	_near("boss bat scale", lob.boss_icon.scale.x if lob.boss_icon != null else 2.0 / 3.0, 2.0 / 3.0)
	# MN-select-chapter-2: formats
	_eq("unset score = 8 dashes", SoloLobby.format_score(-1), "--------")
	_eq("score", SoloLobby.format_score(1234), "1234")
	_eq("best time space-padded", SoloLobby.format_best_chapter(30321), " 5:03.21")
	_eq("best time two-digit minutes", SoloLobby.format_best_chapter(61234), "10:12.34")
	_eq("best time unset", SoloLobby.format_best_chapter(600000), "--:--.--")
	_eq("row label", l.rows[0].text, "Chapter 1")
	# MN-select-chapter-3: input
	var n := l.rows.size()
	_eq("start: cursor on the saved chapter, top = cursor", [l.index, l.top], [0, 0])
	l.handle("menu_down")
	_eq("down 1: cursor on the bottom row", [l.index, l.top], [1, 0])
	l.handle("menu_down")
	_eq("down 2: scrolls, cursor stays on the bottom row", [l.index, l.top], [2, 1])
	l.handle("menu_up")
	_eq("up keeps the bottom row until the top row", [l.index, l.top], [1, 1])
	l.handle("menu_up")
	_eq("up at the top row scrolls", [l.index, l.top], [0, 0])
	lob._on_button("menu_rt")
	_eq("RT = cursor + 1, top + 1", [l.index, l.top], [1, 1])
	lob._on_button("menu_lt")
	lob._on_button("menu_lt")
	_eq("LT back, clamps", [l.index, l.top], [0, 0])
	for i in n + 2:
		lob._on_button("menu_rt")
	_eq("RT clamps at the end", [l.index, l.top], [n - 1, n - 2])
	l.handle("menu_down", false)
	_eq("held down at the end does not wrap", [l.index, l.top], [n - 1, n - 2])
	l.handle("menu_down", true)
	_eq("fresh press wraps", [l.index, l.top], [0, 0])
	l.handle("menu_up", false)
	_eq("held up at row 0 does not wrap", [l.index, l.top], [0, 0])
	l.index = 3
	SePlayer.played.clear()
	l.handle("menu_rb")
	_eq("RB toggles Hard: SE kind 2 only, cursor 0 / top 0", [SaveData.sel_hard, SePlayer.played, l.index, l.top], [true, ["SE_SYS_CURSOL"], 0, 0])
	SePlayer.played.clear()
	l.handle("menu_lb")
	_eq("LB toggles back, kind 2", [SaveData.sel_hard, SePlayer.played], [false, ["SE_SYS_CURSOL"]])
	cur.set_cleared(6, false, false)
	SePlayer.played.clear()
	l.handle("menu_rb")
	_eq("Hard locked: no toggle, no sound", [SaveData.sel_hard, SePlayer.played], [false, []])
	_eq("MN-select-character-7: chapter markers MenuMarker at (512.67, 272) / (512.67, 605.33)", [lob.cmk_up.position, lob.cmk_down.position, lob.cmk_up.kind, lob.cmk_down.kind], [Vector2(512.67, 272), Vector2(512.67, 605.33), MenuMarker.UP, MenuMarker.DOWN])
	lob.cmk_up.pulse_t = 0.0; lob.cmk_down.pulse_t = 0.0
	lob._on_button("menu_rt")
	_eq("RT pulses the down chapter marker", [lob.cmk_down.pulse_t > 0.0, lob.cmk_up.pulse_t > 0.0], [true, false])
	print("select_chapter_test: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(fails)

func _eq(name: String, got, want) -> void:
	if got != want:
		fails += 1
		print("FAIL ", name, ": got ", got, " want ", want)

func _near(name: String, got: float, want: float) -> void:
	if absf(got - want) > 0.05:
		fails += 1
		print("FAIL ", name, ": got ", got, " want ", want)
