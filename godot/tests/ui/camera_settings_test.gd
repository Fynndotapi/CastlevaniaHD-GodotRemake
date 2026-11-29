# Camera Settings page 0x3a (docs/menus/camera-settings.md MN-camera-settings-1..5): rows, unique zoom swap, transition clamp, Defaults,
# commit only when changed, hint per state, PlayerCamera reads the save, entry from the Settings list.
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
	_eq("save defaults: slots Full / Actual / 3x / Off, transition 3", [sv.camera_slot(0), sv.camera_slot(1), sv.camera_slot(2), sv.camera_slot(3), sv.camera_transition()], [3, 0, 2, -1, 3])
	var c := CameraSettings.create(sv)
	root.add_child(c)
	await process_frame
	_eq("page values from the save", [c.vals, c.trans, c.state, c.row], [[0, 2, -1], 2, CameraSettings.ROWS, 0])
	_eq("hint 0 at open", c.hint_label.text, "Set the amount of time it takes to switch cameras.")
	c.handle("menu_up")
	_eq("up from row 0 wraps to Done", [c.row, c.hint_label.text], [3, "Accept these settings and exit."])
	c.handle("menu_down")
	c.handle("menu_ok")
	_eq("A on Transition Time: state 4, hint stays 0", [c.state, c.hint_id], [CameraSettings.TRANSITION, 0])
	for i in 12:
		c.handle("menu_right")
	_eq("transition clamps at 9 (1.0 s), the right arrow animates", [c.trans, c.arrow_t[1] > 0.0, c.arrow_t[0] < 0.0], [9, true, true])
	for i in 12:
		c.handle("menu_left")
	_eq("and at 0 (0.1 s)", c.trans, 0)
	c.handle("menu_cancel")
	_eq("B: back to the rows, no undo", [c.state, c.trans], [CameraSettings.ROWS, 0])
	c.handle("menu_down")
	c.handle("menu_ok")
	_eq("A on Customize Zoom: state 3, hint 1", [c.state, c.hint_id], [CameraSettings.SLOTS, 1])
	c.handle("menu_ok")
	c.handle("menu_down")
	c.handle("menu_down")
	_eq("zoom list: cursor 2 (3x), hint 6", [c.state, c.zoom_cur, c.hint_label.text], [CameraSettings.ZOOM, 2, "Display the game at 3 times native resolution."])
	c.handle("menu_ok")
	_eq("3x into slot 1: slot 2's 3x becomes Off (unique)", [c.vals, c.state], [[2, -1, -1], CameraSettings.SLOTS])
	c.handle("menu_down")
	c.handle("menu_ok")
	c.handle("menu_down")
	c.handle("menu_ok")
	_eq("Off into slot 2: Off is not unique", c.vals, [2, -1, -1])
	c.handle("menu_ok")
	c.handle("menu_cancel")
	_eq("B in the zoom list: no change, state 3", [c.vals, c.state], [[2, -1, -1], CameraSettings.SLOTS])
	c.handle("menu_cancel")
	c.handle("menu_down")
	c.handle("menu_ok")
	_eq("Defaults: Actual / 3x / Off, transition 0.3 s, stays in the rows", [c.vals, c.trans, c.state, c.row], [[0, 2, -1], 2, CameraSettings.ROWS, 2])
	_eq("Defaults on default values: no change", c.changed(), false)
	var got := []
	c.closed.connect(func(ch): got.append(ch))
	await c.commit()
	_eq("Done unchanged: closed(false)", got, [false])
	await process_frame
	var c2 := CameraSettings.create(sv)
	root.add_child(c2)
	await process_frame
	c2.apply_zoom(0, 1)
	c2.trans = 6
	var got2 := []
	c2.closed.connect(func(ch): got2.append(ch))
	await c2.commit()
	_eq("changed: written to the save", [got2, sv.camera_slot(1), sv.camera_transition()], [[true], 1, 7])
	_eq("PlayerCamera reads the commit", [PlayerCamera.slots, PlayerCamera.transition], [[3, 1, 2, -1], 7])
	sv.set_camera_slot(3, 0)
	sv.block[SaveData.O_CAMERA + 4] = 0
	PlayerCamera.load_save(sv)
	_eq("load_save at stage start (bad transition keeps the default)", [PlayerCamera.slots, PlayerCamera.transition], [[3, 1, 2, 0], 3])
	await process_frame
	# entry: the Settings list row (page 0x38 -> 0x3a)
	var h := HelpOptions.create(sv, false, HelpOptions.Mode.SETTINGS)
	root.add_child(h)
	await process_frame
	var rows: Array = h.list.rows
	var ci := -1
	for i in rows.size():
		if rows[i].id == "camera":
			ci = i
	_eq("Settings list: Camera Settings row enabled", [ci, h.list.is_enabled(ci)], [4, true])
	h._on_confirm(ci)
	_eq("A opens Camera Settings", h.sub is CameraSettings, true)
	h.sub.commit()
	await process_frame
	await process_frame
	_eq("Done returns to the list", [h.sub == null, h.list.active], [true, true])
	h.queue_free()
	await process_frame
	PlayerCamera.slots = PlayerCamera.SLOTS_DEFAULT.duplicate()
	PlayerCamera.transition = PlayerCamera.TRANSITION_DEFAULT
	print("camera_settings_test: ", "OK" if fails == 0 else "%d FAIL(S)" % fails)
	quit(fails)
