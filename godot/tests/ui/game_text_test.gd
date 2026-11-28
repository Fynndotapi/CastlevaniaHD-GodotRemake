# Headless test: godot --headless --path godot --script res://tests/ui/game_text_test.gd   (HARD_MODE.md H9)
# Difficulty labels come from text category 16 (0x67 "Hard" / 0x68 "Normal"): GameText, solo lobby banner + records page,
# online menu row, and the Loading page (0x82422420: 0x100068 / 0x100067).
extends SceneTree
var fails := 0
func _check(name: String, ok: bool, extra := "") -> void:
	print("PASS " if ok else "FAIL ", name, "" if ok else "  " + extra)
	if not ok:
		fails += 1
func _init() -> void:
	_check("category 16 index 0x67 / 0x68", GameText.get_text(16, 0x67) == "Hard" and GameText.get_text(16, 0x68) == "Normal")
	_check("difficulty() maps the flag", GameText.difficulty(true) == "Hard" and GameText.difficulty(false) == "Normal")
	_check("missing text falls back", GameText.get_text(16, 99999, "x") == "x")
	# the Loading page shows no difficulty line: it belongs to page 0x24 (docs/menus/loading.md, MN-loading-1)
	var lp := LoadingPage.new()
	root.add_child(lp)
	await process_frame
	_check("loading page has no difficulty label", lp.get("diff_label") == null)
	lp.queue_free()
	# the solo lobby and online menu use the same lookup (no literal text): their drawing code calls GameText.difficulty
	for p in ["res://ui/screens/solo_lobby.gd", "res://ui/screens/lobby_screen.gd", "res://ui/screens/online_menu.gd", "res://ui/widgets/lobby_cards.gd"]:
		var src := FileAccess.get_file_as_string(p)
		_check("%s draws GameText.difficulty" % p.get_file(), src.contains("GameText.difficulty("))
	quit(0 if fails == 0 else 1)
