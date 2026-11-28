# Headless test: godot --headless --path godot --script res://tests/ui/lobby_screen_test.gd
# Online lobby screen (roadmap M5/22 + M5/23): host and client screens on real localhost sessions (each in its own subtree). Checks the
# grey-out table (page x role x ready state -> enabled rows), the Finalize / Ready / Start flow and its refusals, hints, Search for more
# members, Remove a Member, character / chapter changes reaching the other console, the Disband / Leave popups and where they lead, the
# member-left notice and team-lost popup, and the cards.
extends SceneTree
const NetSessionT := preload("res://net/net_session.gd")
var fails := 0
var port := 24760

func _eq(name: String, got, want) -> void:
	if got != want:
		fails += 1
		print("FAIL ", name, ": got ", got, " want ", want)

func _wait(cond: Callable, max_s := 3.0) -> bool:
	var t := 0.0
	while not cond.call():
		if t > max_s:
			return false
		await physics_frame
		t += 1.0 / 60.0
	return true

func _node(nm: String) -> NetSession:
	var side := Node.new()
	side.name = nm
	root.add_child(side)
	set_multiplayer(SceneMultiplayer.new(), side.get_path())
	var n := NetSession.new()
	n.my_name = nm
	side.add_child(n)
	return n

func _enabled(s: LobbyScreen) -> Array:
	return s.left_rows().map(func(r): return [r.id, bool(r.get("enabled", true))])

func _idx(s: LobbyScreen, id: String) -> int:
	for i in s.left_list.rows.size():
		if s.left_list.rows[i].id == id:
			return i
	return -1

func _screen(n: NetSession, invite := "") -> LobbyScreen:
	var s := LobbyScreen.create(n, invite)
	root.add_child(s)
	return s

func _ok(p: MenuPopup) -> void:
	p.press("menu_cancel" if p.lobby_type == LobbyPopup.TYPE_BACK else "menu_ok", true)

func _init() -> void:
	SaveData.debug_open_all = true
	OnlineConfig.path = "user://online_test.cfg"
	GameInput.setup()
	MenuInput.setup()
	await process_frame
	SaveData.set_current(SaveData.new())
	SaveData.sel_chapter = 1
	SaveData.sel_hard = false
	port += 1
	var h := _node("Host")
	h.char_id = 1
	h.host_lobby({"max": 3, "hard": false, "chapter": 1}, port)
	var c := _node("Guest")
	c.char_id = 3
	c.join_lobby("127.0.0.1", port)
	await _wait(func(): return h.roster.size() == 2 and c.in_team)
	var hs := _screen(h)
	var cs := _screen(c, "127.0.0.1:%d" % port)
	await process_frame
	hs.cards.finish_slide()
	# ---- waiting page
	_eq("host waiting rows", _enabled(hs), [["invite", true], ["finalize", true], ["disband", true]])
	_eq("client waiting rows", _enabled(cs), [["invite", true], ["leave", true]])
	_eq("host waiting hint", hs.hint_label.text, "Invite to Team")
	_eq("both cards drawn", [hs.cards.roster.size(), cs.cards.roster.size()], [2, 2])
	_eq("local slots", [hs.cards.local_slot, cs.cards.local_slot], [0, 1])
	_eq("the six crests of the frame are hidden", hs.static_cards.all(func(x): return not x.visible), true)
	hs.left_list.index = 1
	hs._on_roster()
	_eq("hint follows the row", [hs.left_list.rows[1].hint], ["Proceed with these team members."])
	hs._left_confirm(0)   # Invite to Team: the cursor moves to the right page
	_eq("Invite moves the cursor to the right page", hs.focus_right, true)
	_eq("the right page shows an address", hs.address_text().contains(":"), true)
	_eq("client shows the address it joined", cs.address_text(), "127.0.0.1:%d" % port)
	hs._lobby_back()
	_eq("Back returns to the left list", hs.focus_right, false)
	# ---- Finalize: both follow to the Preparations page
	hs._left_confirm(_idx(hs, "finalize"))
	await _wait(func(): return c.state == NetSession.State.FINALIZED and cs._kind == "prep")
	_eq("host: Preparations page", hs._kind, "prep")
	_eq("client follows to Preparations", cs._kind, "prep")
	_eq("host prep rows", _enabled(hs), [["prep", true], ["ready", true], ["start", false], ["disband", true]])
	_eq("client prep rows", _enabled(cs), [["prep", true], ["ready", true], ["redo", false], ["leave", true]])
	_eq("the cursor skips greyed Start", hs.left_list.index, 0)
	# ---- Preparations: right page rows
	_eq("host right rows", hs.list.rows.map(func(r): return r.text), ["Change Characters", "Select a Chapter", "Main Menu", "Shop"])
	_eq("client right rows (Request a Chapter)", cs.list.rows.map(func(r): return r.text), ["Change Characters", "Request a Chapter", "Main Menu", "Shop"])
	hs._left_confirm(0)
	_eq("Preparations moves right", hs.focus_right, true)
	hs._lobby_confirm(0)   # Change Characters
	_eq("Select Character runs inside the lobby", hs.mode, SoloLobby.Mode.CHARS)
	_eq("cards stay", hs.cards.visible, true)
	SaveData.sel_char = 2
	hs._char_picked()   # (the colour popup confirms into this)
	_eq("back in the lobby page", hs.mode, SoloLobby.Mode.LOBBY)
	await _wait(func(): return int(c.roster[0][NetSession.R_CHAR]) == 2)
	_eq("the character change reaches the client's card", int(c.roster[0][NetSession.R_CHAR]), 2)
	hs._lobby_back()
	# chapter: host changes the team chapter, client requests one
	hs._chapter_picked(3)
	await _wait(func(): return int(c.settings.chapter) == 3)
	_eq("host chapter reaches the client banner", int(c.settings.chapter), 3)
	cs._chapter_picked(2)
	await _wait(func(): return int(h.roster[1][NetSession.R_REQ_CH]) == 2)
	_eq("the client's request shows on its card on the host", int(hs.cards.roster[1][NetSession.R_REQ_CH]), 2)
	hs._lobby_back()
	# ---- Ready flow
	h.settings.chapter = 98   # no such level
	hs._left_confirm(_idx(hs, "ready"))
	_eq("Ready refused without a valid chapter: OK popup", [hs.popup != null, h.any_ready()], [true, false])
	_ok(hs.popup)
	await process_frame
	h.settings.chapter = 3
	cs._left_confirm(_idx(cs, "ready"))
	await _wait(func(): return bool(h.roster[1][NetSession.R_READY]))
	_eq("client ready: rows grey, Redo Preparations on", _enabled(cs), [["prep", false], ["ready", false], ["redo", true], ["leave", false]])
	_eq("the cursor jumps to Redo Preparations", cs.left_list.rows[cs.left_list.index].id, "redo")
	_eq("the card of the client shows ready on the host", bool(hs.cards.roster[1][NetSession.R_READY]), true)
	hs._lobby_confirm(1)
	_eq("host: Select a Chapter is refused while anybody is ready (settings frozen)", hs.mode, SoloLobby.Mode.LOBBY)
	_eq("settings frozen", h.set_settings(3, false, 1), false)
	hs._left_confirm(_idx(hs, "ready"))
	await _wait(func(): return h.all_ready())
	_eq("host ready and all ready: only Start", _enabled(hs), [["prep", false], ["ready", false], ["start", true], ["disband", false]])
	_eq("the cursor jumps to Start the Game", hs.left_list.rows[hs.left_list.index].id, "start")
	_eq("hint Start", hs.hint_label.text, "Begin playing the selected chapter.")
	# the client un-readies with Redo Preparations: Start is greyed with the exe's hint while the host is still ready
	cs._left_confirm(_idx(cs, "redo"))
	await _wait(func(): return not h.all_ready())
	_eq("all not ready: every host row grey", _enabled(hs), [["prep", false], ["ready", false], ["start", false], ["disband", false]])
	_eq("hint while the host is ready but not everyone", hs.hint_label.text, "All members are not ready to begin.")
	hs._left_confirm(_idx(hs, "start"))
	_eq("Start refused", h.started, false)
	hs._lobby_back()   # B while ready = un-ready
	await _wait(func(): return not h.any_ready())
	_eq("host un-readied with Back: the cursor is on Ready", hs.left_list.rows[hs.left_list.index].id, "ready")
	# Search for more members (X): back to the waiting page, refused when full
	var waiting := []
	h.state_changed.connect(func(s): waiting.append(s))
	hs._on_lobby_button("menu_x")
	await _wait(func(): return c.state == NetSession.State.WAITING)
	_eq("X = Search for more members: both back to the waiting page", [hs._kind, cs._kind], ["wait", "wait"])
	hs._left_confirm(_idx(hs, "finalize"))
	await _wait(func(): return cs._kind == "prep")
	# ---- start
	var started := []
	hs.start_game.connect(func(): started.append("h"))
	cs.start_game.connect(func(): started.append("c"))
	hs._left_confirm(_idx(hs, "ready"))
	cs._left_confirm(_idx(cs, "ready"))
	await _wait(func(): return h.all_ready())
	hs._left_confirm(_idx(hs, "start"))
	await _wait(func(): return started.size() == 2)
	_eq("Start: both screens leave for the loading page", started.size(), 2)
	# ---- back in the lobby after the stage
	h.return_to_lobby()
	c.return_to_lobby()
	var hs2 := _screen(h)
	var cs2 := _screen(c)
	await process_frame
	_eq("after the stage: Preparations page, nobody ready", [hs2._kind, cs2._kind, h.any_ready()], ["prep", "prep", false])
	hs.queue_free()
	cs.queue_free()
	# ---- Remove a Member (Y)
	var d := _node("Third")
	var why := []
	d.refused.connect(func(r): why.append(r))
	d.join_lobby("127.0.0.1", port)
	await _wait(func(): return not why.is_empty())
	_eq("a finalized team refuses late joiners", why, ["closed"])
	h.reopen()
	await _wait(func(): return c.state == NetSession.State.WAITING)
	var d2 := _node("Third2")
	d2.join_lobby("127.0.0.1", port)
	await _wait(func(): return h.roster.size() == 3 and d2.in_team)
	_eq("a joining member shows on every card list", [hs2.cards.roster.size(), cs2.cards.roster.size()], [3, 3])
	hs2._on_lobby_button("menu_y")
	_eq("Y: Remove a Member mode, the cursor skips the own card", [hs2.card_mode, hs2.cards.selected], [true, 1])
	hs2._unhandled_input(_action("menu_down"))
	_eq("down moves between the other cards", hs2.cards.selected, 2)
	hs2._unhandled_input(_action("menu_ok"))
	_eq("A asks 'Remove this member from the team?'", hs2.popup != null, true)
	var gone := []
	d2.disbanded.connect(func(r): gone.append(r))
	var notices := []
	c.member_left.connect(func(n): notices.append(n))
	_ok(hs2.popup)
	await _wait(func(): return not gone.is_empty())
	_eq("Yes kicks the member", gone, ["kicked"])
	await _wait(func(): return h.roster.size() == 2)
	_eq("the other client got the notice", notices, ["Third2"])
	_eq("notice text", cs2._notices.size() + (1 if cs2.notice != "" else 0), 1)
	# ---- leave / disband popups and where they lead
	var ends := []
	cs2.team_left.connect(func(k): ends.append("c:" + k))
	hs2.team_left.connect(func(k): ends.append("h:" + k))
	cs2.left_list.index = _idx(cs2, "leave")
	cs2._left_confirm(_idx(cs2, "leave"))
	_eq("Leave This Team asks first", cs2.popup != null and ends.is_empty(), true)
	cs2.popup.press("menu_cancel", true)   # No
	await process_frame
	_eq("No keeps the client in the team", ends.is_empty() and c.in_team, true)
	cs2._left_confirm(_idx(cs2, "leave"))
	_ok(cs2.popup)
	await _wait(func(): return h.roster.size() == 1)
	_eq("Yes leaves: Co-op Mode (client)", ends, ["c:client"])
	_eq("the slot is free", h.roster.size(), 1)
	hs2._left_confirm(_idx(hs2, "disband"))
	_eq("Disband asks first", hs2.popup != null, true)
	_ok(hs2.popup)
	_eq("Yes disbands: Create a Team (host)", ends, ["c:client", "h:host"])
	# a client losing the team: OK popup, then Co-op Mode
	var h3 := _node("Host3")
	port += 1
	h3.host_lobby({"max": 2, "hard": false, "chapter": 1}, port)
	var c3 := _node("Guest3")
	c3.join_lobby("127.0.0.1", port)
	await _wait(func(): return c3.in_team)
	var cs3 := _screen(c3)
	var lost := []
	cs3.team_left.connect(func(k): lost.append(k))
	h3.disband()
	await _wait(func(): return cs3.popup != null)
	_eq("team gone: the exe text in an OK popup", cs3.popup.message, "The team has been disbanded.")
	_ok(cs3.popup)
	await process_frame
	_eq("OK -> Co-op Mode", lost, ["lost"])
	for n in [h, c, d, d2, h3, c3]:
		n.shutdown()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://online_test.cfg"))
	print("lobby_screen_test: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(fails)

func _action(a: String) -> InputEvent:
	var e := InputEventAction.new()
	e.action = a
	e.pressed = true
	return e
