# Headless test: godot --headless --path godot --script res://tests/ui/main_menu_test.gd
# Main menu fix list MN-main-menu-1..5 (docs/menus/main-menu.md): layout, Help hint, start row, B popup, Exit Game confirm.
extends SceneTree
var fails := 0

func _init() -> void:
	GameInput.setup()
	MenuInput.setup()
	var mm := MainMenu.new()
	root.add_child(mm)
	await process_frame
	# MN-main-menu-1: layout
	var l := mm.list
	_near("row 0 text x", l.position.x + l.text_x, 842.67)
	_near("row 0 bottom", l.position.y + l.row_y(0) + l.row_h * 0.5 + MainMenu.BASE_TO_CENTER, 155.33)
	_near("row 3 bottom", l.position.y + l.row_y(3) + l.row_h * 0.5 + MainMenu.BASE_TO_CENTER, 155.33 + 47.33 * 3)
	_near("pen nib x", l.position.x + l.pen_x, 829.33)
	_eq("glyph scale", l.text_scale, Vector2(0.9, 1.0))
	_near("tracking", l.tracking, -2.88)
	_eq("red copy offset", l.red_offset, Vector2(-0.67, -0.67))
	_near("hint bottom", mm.hint_label.position.y + mm.hint_label.size.y, 58.0)
	_near("hint centre x", mm.hint_label.position.x + mm.hint_label.size.x * 0.5, 640.0)
	_eq("hint px 38 scaled 0.8333 x 0.9333 (31.67 x 35.47)", [mm.hint_label.get_theme_font_size("font_size"), mm.hint_label.scale], [38, MenuFrame.HINT_SCALE])
	_near("legend x", mm.legend[0][2].x + 24.0, 885.33)
	_near("legend bottom 0", mm.legend[0][2].y + 10.0, 624.67)
	_near("legend bottom 1", mm.legend[1][2].y + 10.0, 656.67)
	# MN-main-menu-2: hint
	l.handle("menu_down")
	l.handle("menu_down")
	_eq("Help & Options hint", mm.hint_label.text, "Change settings or learn how to play the game.")
	# MN-main-menu-3: start row
	_eq("start row lobby", MainMenu.start_row("lobby"), 0)
	_eq("start row online", MainMenu.start_row("online"), 1)
	_eq("start row help", MainMenu.start_row("help"), 2)
	_eq("start row other", MainMenu.start_row("title"), 0)
	for c in [["lobby", 0], ["online", 1], ["help", 2], ["", 0]]:
		var m2 := MainMenu.new()
		m2.from = c[0]
		root.add_child(m2)
		await process_frame
		_eq("cursor from " + c[0], m2.list.index, c[1])
		_eq("hint from " + c[0], m2.hint_label.text, MainMenu.ROWS[c[1]].hint)
		m2.queue_free()
	mm.queue_free()
	await process_frame
	# MN-main-menu-4: B popup
	var m := MainMenu.new()
	root.add_child(m)
	await process_frame
	var got := []
	m.exit_game.connect(func(): got.append("exit"))
	m.to_title.connect(func(): got.append("title"))
	m.list.handle("menu_cancel")
	_eq("B opens popup", m.popup != null, true)
	_eq("popup text", m.popup.message, "Return to the title screen?")
	_eq("lobby popup type 2 (A Yes / B No, no cursor)", m.popup.lobby_type, LobbyPopup.TYPE_YES_NO)
	m.popup.press("menu_ok")   # inside 0.3 s: ignored
	_eq("A before 0.3 s does nothing", m.popup != null and not m.popup.is_queued_for_deletion(), true)
	_eq("list inactive", m.list.active, false)
	m.popup.press("menu_cancel", true)   # B = No
	await process_frame
	_eq("No closes", m.popup, null)
	_eq("still main menu, list active", m.list.active, true)
	_eq("nothing emitted", got, [])
	m.list.handle("menu_cancel")
	m.popup.press("menu_cancel", true)   # B in the popup = No
	await process_frame
	_eq("B closes", m.popup, null)
	_eq("nothing emitted 2", got, [])
	m.list.handle("menu_cancel")
	m.popup.press("menu_ok", true)   # Yes
	await process_frame
	_eq("Yes -> title", got, ["title"])
	# MN-main-menu-5: Exit Game confirm
	m.list.index = 3
	m.list.check_on_confirm = false
	m.list.handle("menu_ok")
	_eq("exit popup", m.popup != null and m.popup.message == "Any unsaved data will be lost.\nAre you sure?", true)
	_eq("not quit yet", got, ["title"])
	m.popup.list.handle("menu_down")
	m.popup.list.handle("menu_ok")
	await process_frame
	_eq("No keeps playing", got, ["title"])
	m.list.handle("menu_ok")
	m.popup.list.handle("menu_ok")
	await process_frame
	_eq("Yes quits", got, ["title", "exit"])
	m.queue_free()
	# scene flow: lobby B -> main menu with Single Player selected; Yes on the B popup -> title
	var f := SceneFlow.new()
	root.add_child(f)
	await process_frame
	f.go("lobby")
	f.current.to_main_menu.emit()
	_eq("lobby back -> row 0", f.current.list.index, 0)
	f.go("online")
	f.current.to_main_menu.emit()
	_eq("online back -> Multiplayer", f.current.list.index, 1)
	f.current.list.handle("menu_cancel")
	f.current.popup.press("menu_ok", true)
	await process_frame
	_eq("B popup Yes -> title", f.current_name, "title")
	print("main_menu_test: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(fails)

func _eq(name: String, got, want) -> void:
	if got != want:
		fails += 1
		print("FAIL ", name, ": got ", got, " want ", want)

func _near(name: String, got: float, want: float) -> void:
	if absf(got - want) > 0.05:
		fails += 1
		print("FAIL ", name, ": got ", got, " want ", want)
