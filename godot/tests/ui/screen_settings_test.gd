# Screen Settings page 0x39 (docs/menus/screen-settings.md MN-screen-settings-1..4): wrap, toggle by left / right, Defaults = On, B keeps the
# value, commit only when changed, hint per row, HUD comrade markers off when Off, entry from the Settings list.
extends SceneTree
var fails := 0

func _eq(name: String, got, want) -> void:
	if got == want:
		print("PASS ", name)
	else:
		fails += 1
		print("FAIL ", name, "  got ", got, " want ", want)

func _init() -> void:
	GameInput.setup()
	MenuInput.setup()
	var sv := SaveData.new_game()
	SaveData.set_current(sv)
	_eq("save default: Member Windows on", [sv.member_windows(), Hud.markers_enabled()], [true, true])
	var s := ScreenSettings.create(sv)
	root.add_child(s)
	await process_frame
	_eq("page value from the save, hint 16/358", [s.value, s.state, s.row, s.hint_label.text], [1, ScreenSettings.ROWS, 0, "Choose whether to show or hide member windows while playing."])
	_eq("value text On", ScreenSettings.value_text(s.value), "On")
	s.handle("menu_up")
	_eq("up from row 0 wraps to Done", [s.row, s.hint_label.text], [2, "Accept these settings and exit."])
	s.handle("menu_up")
	_eq("row 1 hint", [s.row, s.hint_label.text], [1, "Restore the default settings."])
	s.handle("menu_down")
	s.handle("menu_down")
	_eq("down from Done wraps to row 0", s.row, 0)
	s.handle("menu_ok")
	_eq("A on Member Windows: state 3, hint stays", [s.state, s.hint_label.text], [ScreenSettings.VALUE, "Choose whether to show or hide member windows while playing."])
	s.handle("menu_left")
	_eq("left flips to Off, the left arrow animates", [s.value, s.arrow_t[0] > 0.0, s.arrow_t[1] < 0.0, ScreenSettings.value_text(s.value)], [0, true, true, "Off"])
	s.handle("menu_right")
	s.handle("menu_right")
	_eq("right flips again (On, Off)", [s.value, s.arrow_t[1] > 0.0], [0, true])
	s.handle("menu_cancel")
	_eq("B keeps the value, back to the rows", [s.state, s.value], [ScreenSettings.ROWS, 0])
	s.handle("menu_down")
	s.handle("menu_ok")
	_eq("Defaults = On, stays on the rows", [s.value, s.state, s.row, s.changed()], [1, ScreenSettings.ROWS, 1, false])
	var got := []
	s.closed.connect(func(ch): got.append(ch))
	await s.commit()
	_eq("Done unchanged: closed(false), save untouched", [got, sv.member_windows()], [[false], true])
	await process_frame
	var s2 := ScreenSettings.create(sv)
	root.add_child(s2)
	await process_frame
	s2.handle("menu_ok")
	s2.handle("menu_right")
	s2.handle("menu_ok")
	var got2 := []
	s2.closed.connect(func(ch): got2.append(ch))
	await s2.commit()
	_eq("changed: B+0x25 written", [got2, sv.byte_at(SaveData.O_MEMBER_WINDOWS), sv.member_windows()], [[true], 0, false])
	_eq("HUD comrade markers off", Hud.markers_enabled(), false)
	await process_frame
	# entry: the Settings list row (page 0x38 -> 0x39)
	var h := HelpOptions.create(sv, true, HelpOptions.Mode.SETTINGS)
	root.add_child(h)
	await process_frame
	var si := -1
	for i in h.list.rows.size():
		if h.list.rows[i].id == "screen":
			si = i
	_eq("Settings list: Screen Settings row enabled", [si, h.list.is_enabled(si)], [3, true])
	h.list.index = si
	h._on_confirm(si)
	_eq("A opens Screen Settings", h.sub is ScreenSettings, true)
	h.sub.handle("menu_cancel")
	await process_frame
	await process_frame
	_eq("B returns to the list on row 3", [h.sub == null, h.list.active, h.list.index], [true, true, 3])
	h.queue_free()
	await process_frame
	print("screen_settings_test: ", "OK" if fails == 0 else "%d FAIL(S)" % fails)
	quit(fails)
