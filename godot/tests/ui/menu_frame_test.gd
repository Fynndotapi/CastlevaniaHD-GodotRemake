# Headless test: godot --headless --path godot --script res://tests/ui/menu_frame_test.gd
# Menu frame (M3/01): list move / confirm / cancel, greyed row skipped, wrap, scroll, sounds, Yes/No popup, window colours, input map.
extends SceneTree
var th := TestHarness.new(self)

func _eq(name: String, got, want) -> void:
	th.check_eq(name, str(got), str(want))

func _init() -> void:
	await th.setup()
	MenuInput.setup()
	var l := MenuList.new()
	l.visible_rows = 3
	root.add_child(l)
	var rows := []
	for t in ["A", "B", "C", "D", "E"]:
		rows.append({"text": t})
	rows[1]["enabled"] = false
	l.set_rows(rows)
	var conf := []
	var canc := [0]
	l.confirmed.connect(func(i): conf.append(i))
	l.cancelled.connect(func(): canc[0] += 1)
	SePlayer.played.clear()
	_eq("starts on first", l.index, 0)
	l.handle("menu_down")
	_eq("greyed row skipped down", l.index, 2)
	l.handle("menu_up")
	_eq("greyed row skipped up", l.index, 0)
	l.handle("menu_up")
	_eq("wraps to last", l.index, 4)
	_eq("scrolls to show last", l.top, 2)
	l.handle("menu_down")
	_eq("wraps to first", l.index, 0)
	_eq("scrolls back", l.top, 0)
	_eq("move sound (0x823DC270 kind 1)", SePlayer.played.count("SE_SYS_CURSOL2"), 4)
	await process_frame
	_eq("pen cursor loaded", l.pen != null, true)
	l.handle("menu_down")
	SePlayer.played.clear()
	l.handle("menu_ok")
	_eq("confirm waits for the pen check", conf, [])
	_eq("confirm sound kind 4 = CURSOL2 + OK2", SePlayer.played, ["SE_SYS_CURSOL2", "SE_SYS_OK2"])
	_eq("pen plays check", l.pen.animation if l.pen else "", "a001")
	_eq("input ignored while checking", l.handle("menu_down"), false)
	for i in 30:
		await process_frame
	_eq("confirm index after the check", conf, [2])
	_eq("page sound after the check", SePlayer.played.back(), "SE_SYS_PAGE")
	_eq("pen back to idle", l.pen.animation if l.pen else "", "a000")
	SePlayer.played.clear()
	l.handle("menu_cancel")
	_eq("cancel", canc[0], 1)
	_eq("cancel sound kind 0 + 6", SePlayer.played, ["SE_SYS_CANSEL", "SE_SYS_PAGE"])
	rows = [{"text": "X", "enabled": false}, {"text": "Y"}]
	l.set_rows(rows)
	_eq("first row greyed -> cursor on Y", l.index, 1)
	l.check_on_confirm = false
	l.handle("menu_ok")
	_eq("confirm Y (no check)", conf, [2, 1])
	l.check_on_confirm = true
	# input events
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_ENTER
	ev.pressed = true
	_eq("keyboard Enter = OK", MenuInput.action_of(ev), "menu_ok")
	var jb := InputEventJoypadButton.new()
	jb.button_index = JOY_BUTTON_B
	jb.pressed = true
	_eq("pad B = cancel", MenuInput.action_of(jb), "menu_cancel")
	var jm := InputEventJoypadMotion.new()
	jm.axis = JOY_AXIS_LEFT_Y
	jm.axis_value = 1.0
	_eq("stick down", MenuInput.action_of(jm), "menu_down")
	# window colours: defaults 0xffb300ff / 0x0033ff99 (SAVE.md)
	var s := SaveData.new()
	var c := s.window_color(0)
	_eq("window frame colour", [c.r8, c.g8, c.b8, c.a8], [255, 179, 0, 255])
	c = s.window_color(1)
	_eq("window BG colour + transparency", [c.r8, c.g8, c.b8, c.a8], [0, 51, 255, 153])
	# popup
	SaveData.set_current(s)
	l.set_rows([{"text": "Q"}, {"text": "R"}])
	var ans := []
	var p := MenuPopup.ask(root, "Are you sure?", l)
	p.answered.connect(func(y): ans.append(y))
	await process_frame
	_eq("list inactive under popup", l.active, false)
	_eq("list ignores input under popup", l.handle("menu_down"), false)
	_eq("popup rows Yes, No", [p.list.rows[0].text, p.list.rows[1].text], ["Yes", "No"])
	_eq("popup cursor starts on Yes", p.list.index, 0)
	p.list.handle("menu_down")
	p.list.handle("menu_ok")
	_eq("popup No", ans, [false])
	_eq("list active again", l.active, true)
	p = MenuPopup.ask(root, "Are you sure?", l)
	p.answered.connect(func(y): ans.append(y))
	await process_frame
	p.list.handle("menu_ok")
	_eq("popup Yes", ans, [false, true])
	p = MenuPopup.ask(root, "Are you sure?", l)
	p.answered.connect(func(y): ans.append(y))
	await process_frame
	p.list.handle("menu_cancel")
	_eq("popup B = No", ans, [false, true, false])
	p = MenuPopup.ask(root, "You must sign in.", l, true)
	p.answered.connect(func(y): ans.append(y))
	await process_frame
	_eq("OK-only popup", p.list.rows.size(), 1)
	p.list.handle("menu_cancel")
	_eq("OK-only B closes", ans, [false, true, false, true])
	# frame builds
	var f := MenuFrame.new()
	root.add_child(f)
	f.set_rows([{"text": "One", "hint": "Play solo."}, {"text": "Two", "hint": "Two."}])
	await process_frame
	_eq("hint follows cursor", f.hint_label.text, "Play solo.")
	f.list.handle("menu_down")
	_eq("hint changes", f.hint_label.text, "Two.")
	# default page pictures (MN-shared-13, shared-widgets.md section 10): 100 page changes never repeat the previous index and use all three files
	var seen := [{}, {}]
	var repeats := 0
	var last := [0, 0]
	var pic_ok := true
	for i in 100:
		var pair := DefaultPages.next_pair(last, randi(), randi())
		repeats += int(pair[0] == last[0]) + int(pair[1] == last[1])
		for k in 2:
			seen[k][pair[k]] = true
			pic_ok = pic_ok and ResourceLoader.exists(MenuFrame.PAGE_PIC_FILE % DefaultPages.name_of(k, pair[k]))
		last = pair
	_eq("no page repeats the previous default picture", repeats, 0)
	_eq("all three left / right files used, all exist", [seen[0].size(), seen[1].size(), pic_ok], [3, 3, true])
	_eq("index rule: bit + 1 when >= last", [DefaultPages.index_after(0, 0), DefaultPages.index_after(1, 0), DefaultPages.index_after(0, 1), DefaultPages.index_after(1, 1), DefaultPages.index_after(1, 2)], [1, 2, 0, 2, 1])
	var fa := MenuFrame.new()
	root.add_child(fa)
	var fb := MenuFrame.new()
	root.add_child(fb)
	_eq("a page never takes the previous frame's picture", [fb.default_idx[0] != fa.default_idx[0], fb.default_idx[1] != fa.default_idx[1]], [true, true])
	th.finish()
