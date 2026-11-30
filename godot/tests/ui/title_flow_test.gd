# Headless test: godot --headless --path godot --script res://tests/ui/title_flow_test.gd
# Title flow (M3/02): logo timeline (4.0 s, 0.5 s fade, 3.0 s, no skip), PRESS START (Start / A), main menu rows, Multiplayer popup,
# scene switcher title -> main menu -> lobby -> loading -> stage, Exit Game quits.
extends SceneTree
var fails := 0
var started_n := 0

func _init() -> void:
	GameInput.setup()
	MenuInput.setup()
	# logo timeline (MN-title-flow-1): North America 9.0 s with ESRB, every other region 4.0 s with logo1080 only
	_eq("EU: black at 0", LogoScene.phase(0.0, -1).black, 1.0)
	_eq("EU: half fade-in", LogoScene.phase(0.25, -1).black, 0.5)
	_eq("EU: picture at 0.5", LogoScene.phase(0.5, -1).black, 0.0)
	_eq("EU: no ESRB", LogoScene.phase(1.0, -1).esrb, false)
	_eq("EU: still shown at 3.5", LogoScene.phase(3.5, -1).black, 0.0)
	_eq("EU: half fade-out", LogoScene.phase(3.75, -1).black, 0.5)
	_eq("EU: not done at 3.99", LogoScene.phase(3.99, -1).done, false)
	_eq("EU: done at 4.0", LogoScene.phase(4.0, -1).done, true)
	_eq("EU total", LogoScene.total(-1), 4.0)
	_eq("NA: black at 0", LogoScene.phase(0.0, 1).black, 1.0)
	_eq("NA: ESRB on top at 0.5", [LogoScene.phase(0.5, 1).black, LogoScene.phase(0.5, 1).esrb], [0.0, true])
	_eq("NA: ESRB at 4.49", [LogoScene.phase(4.49, 1).black, LogoScene.phase(4.49, 1).esrb], [0.0, true])
	_eq("NA: fade-out starts at 4.5", LogoScene.phase(4.5, 1).black, 0.0)
	_eq("NA: black at 5.0, ESRB gone", [LogoScene.phase(5.0, 1).black, LogoScene.phase(5.0, 1).esrb], [1.0, false])
	_eq("NA: logo1080 at 5.5", LogoScene.phase(5.5, 1).black, 0.0)
	_eq("NA: still at 8.5", LogoScene.phase(8.5, 1).black, 0.0)
	_eq("NA: not done at 8.99", LogoScene.phase(8.99, 1).done, false)
	_eq("NA: black and done at 9.0", [LogoScene.phase(9.0, 1).black, LogoScene.phase(9.0, 1).done], [1.0, true])
	_eq("NA total", LogoScene.total(1), 9.0)
	_eq("REGION const is Europe until V chooses", LogoScene.REGION, -1)
	# keys do not skip the logos
	var logos := LogoScene.new()
	root.add_child(logos)
	_eq("logo scene reads no input", logos.has_method("_unhandled_input") or logos.has_method("_input"), false)
	logos.advance(1.0)
	_eq("no skip", logos.done, false)
	logos.advance(2.9)
	_eq("not done at 3.9", logos.done, false)
	logos.advance(0.2)
	_eq("done after 4.1 (EU)", logos.done, true)
	logos.queue_free()
	# title scene (MN-title-flow-2..4)
	var ts := TitleScreen.new()
	root.add_child(ts)
	await process_frame
	ts.set_process(false)
	ts.elapsed = 0.0
	ts.advance(0.3)
	ts.press()
	_eq("press at 0.3 s ignored", ts.pressed, false)
	ts.advance(0.3)
	_eq("fade-in over at 0.6 s", ts.fade.color.a, 0.0)
	_eq("PRESS START visible before the press", ts.press_sprite.visible, true)
	_eq("remap hint shown on the title, points at Help & Options > Settings (M6/01)", [ts.remap_hint != null and ts.remap_hint.visible, ts.remap_hint.text.contains("Help & Options > Settings")], [true, true])
	_eq("PRESS START source / anim", [ts.PS_DIR, str(ts.press_sprite.animation)], ["res://assets/ui/opd_menu/p_p_start", "a000"])
	_eq("PRESS START pivot and scale", [ts.press_sprite.position, ts.press_sprite.scale.x > 0.66 and ts.press_sprite.scale.x < 0.67], [Vector2(974.67, 656.0), true])
	_eq("title music BGM_001 loops from the start (MN-title-flow-6)", [ts.bgm.cue_name, ts.bgm.stream != null and ts.bgm.stream.loop], ["BGM_001", true])
	ts.started.connect(func(): started_n += 1)
	SePlayer.played.clear()
	ts.press()
	_eq("press at 0.6 s accepted: SE_SYS_OK1 then the box SE (0xdd, 0xe0), sprite hidden", [ts.pressed, SePlayer.played, ts.press_sprite.visible], [true, ["SE_SYS_OK1", "SE_SYS_POPUP"], false])
	_eq("Loading... box opening", [ts.box.text, ts.box.state], ["Loading...", NoticeBox.State.OPENING])
	_eq("remap hint hidden after the press", ts.remap_hint.visible, false)
	ts.advance(0.1)
	_eq("box open after 1/12 s, size at least 506.67 x 189.33", [ts.box.is_open(), ts.box.box_size().x >= 506.66, ts.box.box_size().y >= 189.32], [true, true, true])
	_eq("box centred on (640, 360)", ts.box.rect_now().get_center(), Vector2(640, 360))
	ts.advance(0.8)   # 0.9 s since the press
	_eq("not before 1.0 s: no hand-over, music still plays", [ts.box.state, ts.bgm.volume_db > -70.0, started_n], [NoticeBox.State.OPEN, true, 0])
	SePlayer.played.clear()
	ts.advance(0.12)   # 1.02 s: box closes (SE 0xd8), music + black fade start
	_eq("1.0 s: box closes with SE_SYS_CANSEL", [ts.box.state, SePlayer.played], [NoticeBox.State.CLOSING, ["SE_SYS_CANSEL"]])
	ts.advance(0.38)   # 0.5 s of hand-over: screen black, music not stopped yet
	_eq("0.5 s: black, music still fading, not started", [ts.fade.color.a, [ts.bgm.volume_db < ts._bgm_db - 20.0, ts.bgm.cue_name], started_n], [1.0, [true, "BGM_001"], 0])
	ts.advance(0.45)
	_eq("0.95 s: not started yet", started_n, 0)
	ts.advance(0.1)
	_eq("1.0 s of hand-over: music stopped, started once", [ts.bgm.cue_name, started_n], ["", 1])
	_eq("logo layout", [TitleScreen.LOGO_POS, TitleScreen.LOGO_SIZE], [Vector2(676, 346), Vector2(593.33, 224)])
	_eq("copyright layout", [TitleScreen.COPY_POS, TitleScreen.COPY_SIZE], [Vector2(759.33, 666.67), Vector2(430.67, 26.67)])
	ts.queue_free()
	# PRESS START inputs
	var a := InputEventJoypadButton.new()
	a.button_index = JOY_BUTTON_A
	a.pressed = true
	var st := InputEventJoypadButton.new()
	st.button_index = JOY_BUTTON_START
	st.pressed = true
	var x := InputEventJoypadButton.new()
	x.button_index = JOY_BUTTON_X
	x.pressed = true
	_eq("A presses", TitleScreen.is_press(a), true)
	_eq("Start presses", TitleScreen.is_press(st), true)
	_eq("X does not", TitleScreen.is_press(x), false)
	# main menu fade-in from the title: the cover is freed after 0.5 s and never touched again (crash 2026-11-28)
	var mf := MainMenu.new()
	mf.fade_in = true
	root.add_child(mf)
	await process_frame
	mf.advance_fade(0.6)
	await process_frame
	mf.advance_fade(0.1)
	_eq("fade-in done: cover freed, fade_in off, later frames safe", [is_instance_valid(mf.fade), mf.fade_in], [false, false])
	mf.queue_free()
	await process_frame
	# main menu
	var mm := MainMenu.new()
	root.add_child(mm)
	await process_frame
	var texts := []
	for r in mm.list.rows:
		texts.append(r.text)
	_eq("entries (no Continue, cut ones absent)", texts, ["Single Player", "Multiplayer", "Help & Options", "Exit Game"])
	_eq("hint", mm.hint_label.text, "Play solo.")
	var got := []
	mm.single_player.connect(func(): got.append("single"))
	mm.exit_game.connect(func(): got.append("exit"))
	mm.list.handle("menu_down")
	_eq("multiplayer hint", mm.hint_label.text, "Play with other people.")
	_eq("no Xbox LIVE popup (V 2026-10-24)", mm.popup, null)
	mm.list.handle("menu_cancel")
	_eq("B opens the return-to-title popup, not exit", [got, mm.popup != null], [[], true])
	mm.popup.press("menu_cancel", true)
	mm.list.handle("menu_down")
	mm.list.handle("menu_down")
	mm.list.check_on_confirm = false
	mm.list.handle("menu_ok")
	_eq("Exit Game row asks first", [got, mm.popup != null], [[], true])
	mm.popup.list.handle("menu_ok")
	_eq("Yes quits", got, ["exit"])
	mm.queue_free()
	# switcher
	var f := SceneFlow.new()
	root.add_child(f)
	await process_frame
	_eq("boots to title (logos disabled)", f.current_name, "title")
	f.go("title")
	_eq("title", f.current is TitleScreen, true)
	f.go("main_menu")
	_eq("main menu", f.current is MainMenu, true)
	f.current.single_player.emit()
	_eq("main -> lobby", f.current_name, "lobby")
	f.current.to_main_menu.emit()
	_eq("lobby B -> main", f.current_name, "main_menu")
	f.go("lobby")
	f.current.start_game.emit()
	_eq("lobby -> loading page", f.current is LoadingPage, true)
	f.to_title()
	_eq("to_title", f.current is TitleScreen, true)
	print("title_flow_test: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(fails)

func _eq(name: String, got, want) -> void:
	if got != want:
		fails += 1
		print("FAIL ", name, ": got ", got, " want ", want)
