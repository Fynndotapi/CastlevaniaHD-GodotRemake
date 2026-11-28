# Headless test: godot --headless --path godot --script res://tests/ui/lobby_unlock_test.gd
# Solo lobby (M3/03): chapter unlock table, Hard unlock, record rules (High Score / Best Time / clear flag), chapter list and
# character list in the lobby screen, colour popup, LB / RB and LT / RT.
extends SceneTree
var fails := 0

func _init() -> void:
	SaveData.debug_open_all = false   # the faithful unlock rule is under test
	GameInput.setup()
	MenuInput.setup()
	var s := SaveData.new()
	_eq("fresh: only chapter 1", s.open_chapters(false), [1])
	_eq("fresh: Hard locked", s.hard_unlocked(), false)
	_eq("fresh: high score unset", s.high_score(0), -1)
	_eq("fresh: best time unset", s.best_time(0), 600000)
	s.record_result(1, false, 1, 12345, 9000)
	_eq("ch1 cleared opens ch2", s.open_chapters(false), [1, 2])
	_eq("Hard ch2 stays hidden", s.open_chapters(true), [1])
	_eq("high score", s.high_score(0), 12345)
	_eq("best time", s.best_time(0), 9000)
	s.record_result(1, false, 1, 100, 9500)
	_eq("lower score kept out", s.high_score(0), 12345)
	_eq("slower time kept out", s.best_time(0), 9000)
	s.record_result(1, false, 1, 20000, 8000)
	_eq("better score and time", [s.high_score(0), s.best_time(0)], [20000, 8000])
	s.record_result(2, false, -3, 999, 1)
	_eq("Exit Game (-3) writes nothing", [s.high_score(2), s.cleared(2, false)], [-1, false])
	s.record_result(2, false, -1, 500, 1)
	_eq("time up: score only, no clear, no time", [s.high_score(2), s.best_time(2), s.cleared(2, false), s.chapter_open(3, false)], [500, 600000, false, false])
	_eq("record index hard", s.high_score(1), -1)
	for c in range(2, 6):
		s.set_cleared(c, false)
	_eq("ch1-5 cleared: 1..6 open", s.open_chapters(false), [1, 2, 3, 4, 5, 6])
	_eq("Hard still locked", s.hard_unlocked(), false)
	s.set_cleared(1, false, false)
	_eq("clearing is per chapter: ch2 stays open through its own previous", s.chapter_open(2, false), false)
	s.set_cleared(1, false)
	s.set_cleared(6, false)
	_eq("ch6 Normal cleared unlocks Hard", s.hard_unlocked(), true)
	_eq("Hard list starts at 1", s.open_chapters(true), [1])
	s.record_result(1, true, 1, 777, 7000)
	_eq("Hard record is separate", [s.high_score(1), s.best_time(1), s.high_score(0)], [777, 7000, 20000])
	_eq("Hard clear opens Hard ch2", s.open_chapters(true), [1, 2])
	var rt := SaveData.new()
	rt.block = s.block.duplicate()
	_eq("block round trip", rt.open_chapters(true), [1, 2])
	# lobby screen
	var cur := SaveData.current()
	for c in range(1, 7):
		cur.set_cleared(c, false)
	SaveData.sel_chapter = 1
	SaveData.sel_hard = false
	var lob := SoloLobby.new()
	root.add_child(lob)
	await process_frame
	_eq("lobby rows", lob.list.rows.size(), 5)
	lob.list.index = 1
	lob._on_confirm(1)
	_eq("chapter mode lists 7 + test level 999 (ch6 cleared opens the first DLC chapter)", lob.list.rows.size(), 8)
	lob._on_button("menu_rt")
	lob._on_button("menu_rt")
	_eq("RT = cursor + 1 (exe, MN-select-chapter-3)", lob.list.index, 2)
	lob._on_button("menu_lt")
	_eq("LT = cursor - 1", lob.list.index, 1)
	lob.list.handle("menu_rb")
	_eq("RB switches to Hard when unlocked", SaveData.sel_hard, true)
	_eq("Hard list is chapter 1 + test level 999", lob.list.rows.size(), 2)
	lob.list.handle("menu_lb")
	_eq("LB switches back", SaveData.sel_hard, false)
	lob.list.index = 2
	lob._on_confirm(2)
	_eq("chapter chosen, back in lobby", [SaveData.sel_chapter, lob.mode], [3, SoloLobby.Mode.LOBBY])
	cur.set_cleared(6, false, false)
	lob._enter(SoloLobby.Mode.CHAPTERS)
	lob.list.handle("menu_rb")
	_eq("RB does nothing while Hard is locked", SaveData.sel_hard, false)
	lob._enter(SoloLobby.Mode.CHARS)
	var all_on := true
	for i in lob.list.rows.size():
		all_on = all_on and lob.list.is_enabled(i)
	_eq("11 characters, every one selectable (all are playable)", [lob.list.rows.size(), all_on], [11, true])
	lob._on_confirm(0)
	_eq("colour popup open", lob.popup_open, true)
	lob.color_input("menu_right")
	lob.color_input("menu_right")
	lob.color_input("menu_ok")
	lob._process(0.5)
	_eq("colour waits 1.0 s", lob.popup_open, true)
	lob._process(0.6)
	_eq("colour stored per character", [lob.popup_open, cur.char_color(1), cur.char_color(2)], [false, 2, 0])
	lob._on_confirm(0)
	lob.color_input("menu_cancel")
	_eq("B closes popup, colour kept", [lob.popup_open, cur.char_color(1)], [false, 2])
	_eq("play time text", SoloLobby.format_play_time(3725), "1:02:05")
	_eq("best time text", [SoloLobby.format_best(600000), SoloLobby.format_best(8123)], ["--:--.--", "01:21.23"])
	_eq("chapter best time: minutes space-padded", [SoloLobby.format_best_chapter(30321), SoloLobby.format_best_chapter(600000)], [" 5:03.21", "--:--.--"])
	_eq("score text", [SoloLobby.format_score(-1), SoloLobby.format_score(5)], ["--------", "5"])
	lob._enter(SoloLobby.Mode.LOBBY)
	var started := [0]
	lob.start_game.connect(func(): started[0] += 1)
	SaveData.sel_chapter = 12
	lob._start()
	_eq("chapter without stage does not start", started[0], 0)
	SaveData.sel_chapter = 1
	lob._start()
	_eq("chapter 1 starts", started[0], 1)
	print("lobby_unlock_test: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(fails)

func _eq(name: String, got, want) -> void:
	if got != want:
		fails += 1
		print("FAIL ", name, ": got ", got, " want ", want)
