# Headless test: godot --headless --path godot/godot --script res://tests/ui/team_search_test.gd
# Team search pages (docs/menus/team-search-select.md, MN-team-search-select-1..6): the search / join / create riffle page (SearchOverlay: popup, B cancel with SE 8, 0.56 s stop, notice),
# Select a Team (TeamSelect + ResultCards: no-wrap list, scroll rule, slide timings, Yes / No, SE log), the cards' digits and bubble steps.
extends SceneTree
var th := TestHarness.new(self)

func _init() -> void:
	await th.setup()
	MenuInput.setup()
	SaveData.set_current(SaveData.new())
	await _overlay()
	await _cards()
	await _team_select()
	await _menu_flow()
	th.finish()

func _overlay() -> void:
	var o := SearchOverlay.new()
	o.kind = SearchOverlay.Kind.SEARCH
	root.add_child(o)
	await process_frame
	th.check_eq("search page: popup 16/67 type 3", [o.popup != null, o.popup.message, o.popup.lobby_type], [true, "Searching for teams...", LobbyPopup.TYPE_BACK])
	var log := []
	o.cancelled.connect(func(): log.append("cancel"))
	o.closed.connect(func(): log.append("closed"))
	MenuList.record = true
	MenuList.recorded.clear()
	o.popup.press("menu_cancel", true)
	th.check_eq("B on the popup: SE kind 8, cancelled", [MenuList.recorded.has(8), log], [true, ["cancel"]])
	o.stop()
	th.check_eq("stop before 0.56 s: not ready", o.ready(), false)
	o.age = 0.6
	th.check_eq("stop after 0.56 s: ready", o.ready(), true)
	var fin := []
	o.finished.connect(func(): fin.append(1))
	await th.wait_until(func() -> bool: return fin.size() == 1, 600, "riffle stops")
	th.check_eq("the page asks for its next page and frees itself", fin, [1])
	MenuList.record = false
	var o2 := SearchOverlay.new()
	o2.kind = SearchOverlay.Kind.JOIN
	root.add_child(o2)
	await process_frame
	th.check_eq("join / create page: no popup", o2.popup, null)
	o2.show_notice("Unable to find any teams.")
	th.check_eq("a notice replaces the popup (type 3)", [o2.popup != null, o2.notice_open], [true, true])
	var cl := []
	o2.closed.connect(func(): cl.append(1))
	o2.popup.press("menu_cancel", true)
	th.check_eq("B on the notice: closed", cl, [1])
	o2.queue_free()
	await process_frame

func _cards() -> void:
	var c := ResultCards.new()
	root.add_child(c)
	var recs := []
	for i in 9:
		recs.append({"name": "Host%d" % i, "players": 1 + i % 5, "max": 6, "hard": i % 2 == 1, "chapter": 1 + i % 3})
	c.set_records(recs)
	th.check_eq("cards start at -512", c.offsets[0], -512.0)
	c.step(1.0 / 60.0)
	th.check_near("first card x 0.9 per frame", float(c.offsets[0]), -460.8, 0.01)
	th.check_eq("card 2 waits until card 1 is past -256", c.offsets[1], -512.0)
	for _k in 6:
		c.step(1.0 / 60.0)
	th.check_eq("row 0 crossed -256 during frame 7 (-244.9): row 1 has not moved yet (gate = pre-step offset, MN-team-search-select-10)", c.offsets[1], -512.0)
	c.step(1.0 / 60.0)
	th.check_near("row 1 starts moving exactly one frame after row 0 crossed (frame 8)", float(c.offsets[1]), -460.8, 0.01)
	th.check_eq("7 offsets walked, no snap", [c.offsets.size(), c.offsets[0] < 0.0], [7, true])
	for _k in 200:
		c.step(1.0 / 60.0)
	th.check_eq("all cards in", c.slide_done(), true)
	th.check_eq("cursor card shifted 40 px", [c.shifts[0], c.shifts[1]], [40.0, 0.0])
	# list moves: no wrap, scroll at row top + 3 going down, top + 2 going up
	th.check_eq("up at the top: no move", c.move(-1), false)
	var tops := []
	for _k in 6:
		c.move(1)
		tops.append(c.top)
	th.check_eq("down: cursor 1..6, the list scrolls from cursor 4 on (row top + 3)", [c.cursor, tops], [6, [0, 0, 0, 1, 2, 3]])
	for _k in 3:
		c.move(1)
	th.check_eq("down at the end: stops at 8 (9 teams)", [c.cursor, c.move(1), c.top], [8, false, 3])
	for _k in 7:
		c.move(-1)
	th.check_eq("up: scrolls at row top + 2", [c.cursor, c.top], [1, 0])
	th.check_eq("bubble: Co-op three steps, Survival two", [c.bubble_state(), (func() -> int:
		c.survival = true
		c._t = 1.5
		return c.bubble_state()).call()], [0, 1])
	c._t = 2.5
	c.survival = false
	th.check_eq("... chapter on step 2", c.bubble_state(), 2)
	c.start_slide_out()
	for _k in 300:
		c.step(1.0 / 60.0)
	th.check_eq("slide out ends at -512", [c.slide_done(), c.offsets[0] < -511.0], [true, true])
	c.slide_out = false
	for i in 7:
		c.offsets[i] = 0.0
	c.slide_out = true
	for _k in 7:
		c.step(1.0 / 60.0)
	th.check_eq("out: row 1 waits while row 0's pre-step offset is >= -256 (7 frames)", c.offsets[1], 0.0)
	c.step(1.0 / 60.0)
	th.check_near("out: row 1 starts at frame 8 ((0 + 512) x 0.9 - 512)", float(c.offsets[1]), -51.2, 0.01)
	c.queue_free()

func _team_select() -> void:
	var t := TeamSelect.new()
	root.add_child(t)
	await process_frame
	t.setup([{"name": "A", "players": 2, "max": 4, "hard": false, "chapter": 1}, {"name": "B", "players": 1, "max": 6, "hard": true, "chapter": 2}], false, "Co-op Mode")
	_run(t.cards)
	th.check_eq("widget table: title x 816 from the static init, Yes / No at x 1328 / 1600", [t.table.at(1).x, t.table.at(6).x, t.table.at(7).x], [816.0, 1328.0, 1600.0])
	th.check_eq("hint = 16/113", t.hint_text(), "Select a team.")
	MenuList.record = true
	MenuList.recorded.clear()
	t.handle("menu_down")
	t.handle("menu_down")
	th.check_eq("list down: SE 2 once, no wrap", [MenuList.recorded, t.cards.cursor], [[2], 1])
	MenuList.recorded.clear()
	t.handle("menu_ok")
	th.check_eq("A: Join this team? (SE 8), pen on Yes", [t.mode, MenuList.recorded, t.pen.visible, t.cards.picked], [TeamSelect.Mode.ASK, [8], true, 1])
	th.check_near("pen at the Yes widget - (20, 19)", t.pen.position.x, (1328.0 - 20.0) * TeamSelect.K)
	MenuList.recorded.clear()
	t.handle("menu_right")
	th.check_eq("right: No (SE 1), pen moves", [t.yes_no, MenuList.recorded], [1, [1]])
	th.check_near("pen at the No widget - (20, 19)", t.pen.position.x, (1600.0 - 20.0) * TeamSelect.K)
	MenuList.recorded.clear()
	t.handle("menu_ok")
	th.check_eq("A on No: SE 4 (1 first), back to browse", [t.mode, MenuList.recorded], [TeamSelect.Mode.BROWSE, [4, 1]])
	t.handle("menu_ok")
	MenuList.recorded.clear()
	t.handle("menu_cancel")
	th.check_eq("B in Yes / No: SE 0, browse", [t.mode, MenuList.recorded], [TeamSelect.Mode.BROWSE, [0]])
	var picked := []
	t.join_picked.connect(func(i): picked.append(i))
	t.handle("menu_ok")
	t.handle("menu_ok")
	th.check_eq("Yes: joining, cards slide out", [t.mode, t.cards.slide_out], [TeamSelect.Mode.JOINING, true])
	_run(t.cards)
	t._process(0.5)
	th.check_eq("the join request follows the pen check and the slide (index 1)", picked, [1])
	var back := []
	var t2 := TeamSelect.new()
	root.add_child(t2)
	await process_frame
	t2.setup([{"name": "A"}], false, "Co-op Mode")
	t2.back_requested.connect(func(): back.append(1))
	_run(t2.cards)
	MenuList.recorded.clear()
	t2.handle("menu_cancel")
	th.check_eq("B in the list: SE 0, cards slide out", [t2.mode, MenuList.recorded], [TeamSelect.Mode.LEAVING, [0]])
	_run(t2.cards)
	t2._process(0.1)
	th.check_eq("then SE 6 and Custom Match", [back, MenuList.recorded], [[1], [0, 6]])
	MenuList.record = false
	t.queue_free()
	t2.queue_free()
	await process_frame

func _menu_flow() -> void:
	OnlineState.session_last = 3
	var m := OnlineMenu.new()
	m.page = OnlineMenu.Page.CUSTOM
	root.add_child(m)
	await process_frame
	m.set_busy("Searching for a team...")
	th.check_eq("busy opens the search page with its popup", [m.overlay != null, m.overlay.kind], [true, SearchOverlay.Kind.SEARCH])
	var cancelled := []
	m.join_cancelled.connect(func(): cancelled.append(1))
	m.overlay.popup.press("menu_cancel", true)
	th.check_eq("B cancels the search and goes back to Match Setup", [cancelled, m.page], [[1], OnlineMenu.Page.MATCH])
	m.overlay.age = 1.0
	var leaves_forward: bool = m.overlay.page.leave_forward
	await th.wait_until(func() -> bool: return m.overlay == null, 600, "search page ends")
	th.check_eq("the search page leaves with a forward turn (MN-team-search-select-9)", leaves_forward, true)
	var cur: Dictionary = m.book.pages[m.book.pages.size() - 2]
	th.check_eq("the page below showed by a forward turn: the leaving leaves turn direction 0", [cur.l.dir, cur.r.dir], [0, 0])
	m.set_busy("Connecting to the team...")
	th.check_eq("a join shows the page without a popup", [m.overlay.kind, m.overlay.popup], [SearchOverlay.Kind.JOIN, null])
	m.show_notice("Unable to find any teams.")
	th.check_eq("an error shows as the page's popup", [m.overlay.notice_open, m.popup], [true, null])
	m.overlay.popup.press("menu_cancel", true)
	th.check_eq("B on it: Match Setup", m.page, OnlineMenu.Page.MATCH)
	m.queue_free()

# the cards' per-frame stagger (MN-team-search-select-10) needs real frames: 7 rows one after another
func _run(c: ResultCards) -> void:
	for _k in 400:
		c.step(1.0 / 60.0)
