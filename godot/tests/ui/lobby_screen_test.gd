# Headless test: godot --headless --path godot --script res://tests/ui/lobby_screen_test.gd
# Online lobby screen (roadmap M5/22 + M5/23): host and client screens on real localhost sessions (each in its own subtree). Checks the
# grey-out table (page x role x ready state -> enabled rows), the Finalize / Ready / Start flow and its refusals, hints, Search for more
# members, Remove a Member, character / chapter changes reaching the other console, the Disband / Leave popups and where they lead, the
# member-left notice and team-lost popup, and the cards.
extends SceneTree
const NetSessionT := preload("res://net/net_session.gd")
var th := TestHarness.new(self)
var port := 24760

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
	await th.setup()
	MenuInput.setup()
	await process_frame
	SaveData.set_current(SaveData.new())
	SaveData.sel_chapter = 1
	SaveData.sel_hard = false
	port += 1
	var h := th.net_node("Host")
	h.char_id = 1
	h.host_lobby({"max": 3, "hard": false, "chapter": 1}, port)
	var c := th.net_node("Guest")
	c.char_id = 3
	c.join_lobby("127.0.0.1", port)
	await th.wait_for(func(): return h.roster.size() == 2 and c.in_team)
	var hs := _screen(h)
	var cs := _screen(c, "127.0.0.1:%d" % port)
	await process_frame
	hs.cards.finish_slide()
	# ---- waiting page
	th.check_eq("host waiting rows", _enabled(hs), [["invite", true], ["finalize", true], ["disband", true]])
	th.check_eq("client waiting rows", _enabled(cs), [["invite", true], ["leave", true]])
	th.check_eq("host waiting hint", hs.hint_label.text, "Invite to Team")
	th.check_eq("both cards drawn", [hs.cards.roster.size(), cs.cards.roster.size()], [2, 2])
	th.check_eq("local slots", [hs.cards.local_slot, cs.cards.local_slot], [0, 1])
	th.check_eq("the six crests of the frame are hidden", hs.static_cards.all(func(x): return not x.visible), true)
	hs.left_list.index = 1
	hs._on_roster()
	th.check_eq("hint follows the row", [hs.left_list.rows[1].hint], ["Proceed with these team members."])
	hs._left_confirm(0)   # Invite to Team: the cursor moves to the right page
	th.check_eq("Invite moves the cursor to the right page", hs.focus_right, true)
	th.check_eq("the right page shows an address", hs.address_text().contains(":"), true)
	th.check_eq("client shows the address it joined", cs.address_text(), "127.0.0.1:%d" % port)
	hs._lobby_back()
	th.check_eq("Back returns to the left list", hs.focus_right, false)
	# ---- Finalize: both follow to the Preparations page
	hs._left_confirm(_idx(hs, "finalize"))
	await th.wait_for(func(): return c.state == NetSession.State.FINALIZED and cs._kind == "prep")
	th.check_eq("host: Preparations page", hs._kind, "prep")
	th.check_eq("client follows to Preparations", cs._kind, "prep")
	th.check_eq("host prep rows", _enabled(hs), [["prep", true], ["ready", true], ["start", false], ["disband", true]])
	th.check_eq("client prep rows", _enabled(cs), [["prep", true], ["ready", true], ["redo", false], ["leave", true]])
	th.check_eq("the cursor skips greyed Start", hs.left_list.index, 0)
	# ---- Preparations: right page rows
	th.check_eq("host right rows", hs.list.rows.map(func(r): return r.text), ["Change Characters", "Select a Chapter", "Main Menu", "Shop"])
	th.check_eq("client right rows (Request a Chapter)", cs.list.rows.map(func(r): return r.text), ["Change Characters", "Request a Chapter", "Main Menu", "Shop"])
	hs._left_confirm(0)
	th.check_eq("Preparations moves right", hs.focus_right, true)
	hs._lobby_confirm(0)   # Change Characters
	th.check_eq("Select Character runs inside the lobby", hs.mode, SoloLobby.Mode.CHARS)
	th.check_eq("cards stay", hs.cards.visible, true)
	SaveData.sel_char = 2
	hs._char_picked()   # (the colour popup confirms into this)
	th.check_eq("back in the lobby page", hs.mode, SoloLobby.Mode.LOBBY)
	await th.wait_for(func(): return int(c.roster[0][NetSession.R_CHAR]) == 2)
	th.check_eq("the character change reaches the client's card", int(c.roster[0][NetSession.R_CHAR]), 2)
	hs._lobby_back()
	# chapter: host changes the team chapter, client requests one
	hs._chapter_picked(3)
	await th.wait_for(func(): return int(c.settings.chapter) == 3)
	th.check_eq("host chapter reaches the client banner", int(c.settings.chapter), 3)
	cs._chapter_picked(2)
	await th.wait_for(func(): return int(h.roster[1][NetSession.R_REQ_CH]) == 2)
	th.check_eq("the client's request shows on its card on the host", int(hs.cards.roster[1][NetSession.R_REQ_CH]), 2)
	hs._lobby_back()
	# ---- Ready flow
	h.settings.chapter = 98   # no such level
	hs._left_confirm(_idx(hs, "ready"))
	th.check_eq("Ready refused without a valid chapter: OK popup", [hs.popup != null, h.any_ready()], [true, false])
	_ok(hs.popup)
	await process_frame
	h.settings.chapter = 3
	cs._left_confirm(_idx(cs, "ready"))
	await th.wait_for(func(): return bool(h.roster[1][NetSession.R_READY]))
	th.check_eq("client ready: rows grey, Redo Preparations on", _enabled(cs), [["prep", false], ["ready", false], ["redo", true], ["leave", false]])
	th.check_eq("the cursor jumps to Redo Preparations", cs.left_list.rows[cs.left_list.index].id, "redo")
	th.check_eq("the card of the client shows ready on the host", bool(hs.cards.roster[1][NetSession.R_READY]), true)
	hs._lobby_confirm(1)
	th.check_eq("host: Select a Chapter is refused while anybody is ready (settings frozen)", hs.mode, SoloLobby.Mode.LOBBY)
	th.check_eq("settings frozen", h.set_settings(3, false, 1), false)
	hs._left_confirm(_idx(hs, "ready"))
	await th.wait_for(func(): return h.all_ready())
	th.check_eq("host ready and all ready: only Start", _enabled(hs), [["prep", false], ["ready", false], ["start", true], ["disband", false]])
	th.check_eq("the cursor jumps to Start the Game", hs.left_list.rows[hs.left_list.index].id, "start")
	th.check_eq("hint Start", hs.hint_label.text, "Begin playing the selected chapter.")
	# the client un-readies with Redo Preparations: Start is greyed with the exe's hint while the host is still ready
	cs._left_confirm(_idx(cs, "redo"))
	await th.wait_for(func(): return not h.all_ready())
	th.check_eq("all not ready: every host row grey", _enabled(hs), [["prep", false], ["ready", false], ["start", false], ["disband", false]])
	th.check_eq("hint while the host is ready but not everyone", hs.hint_label.text, "All members are not ready to begin.")
	hs._left_confirm(_idx(hs, "start"))
	th.check_eq("Start refused", h.started, false)
	hs._lobby_back()   # B while ready = un-ready
	await th.wait_for(func(): return not h.any_ready())
	th.check_eq("host un-readied with Back: the cursor is on Ready", hs.left_list.rows[hs.left_list.index].id, "ready")
	# Search for more members (X): back to the waiting page, refused when full
	var waiting := []
	h.state_changed.connect(func(s): waiting.append(s))
	hs._on_lobby_button("menu_x")
	await th.wait_for(func(): return c.state == NetSession.State.WAITING)
	th.check_eq("X = Search for more members: both back to the waiting page", [hs._kind, cs._kind], ["wait", "wait"])
	hs._left_confirm(_idx(hs, "finalize"))
	await th.wait_for(func(): return cs._kind == "prep")
	# ---- start
	var started := []
	hs.start_game.connect(func(): started.append("h"))
	cs.start_game.connect(func(): started.append("c"))
	hs._left_confirm(_idx(hs, "ready"))
	cs._left_confirm(_idx(cs, "ready"))
	await th.wait_for(func(): return h.all_ready())
	hs._left_confirm(_idx(hs, "start"))
	await th.wait_for(func(): return started.size() == 2)
	th.check_eq("Start: both screens leave for the loading page", started.size(), 2)
	# ---- back in the lobby after the stage
	h.return_to_lobby()
	c.return_to_lobby()
	var hs2 := _screen(h)
	var cs2 := _screen(c)
	await process_frame
	th.check_eq("after the stage: Preparations page, nobody ready", [hs2._kind, cs2._kind, h.any_ready()], ["prep", "prep", false])
	hs.queue_free()
	cs.queue_free()
	# ---- Remove a Member (Y)
	var d := th.net_node("Third")
	var why := []
	d.refused.connect(func(r): why.append(r))
	d.join_lobby("127.0.0.1", port)
	await th.wait_for(func(): return not why.is_empty())
	th.check_eq("a finalized team refuses late joiners", why, ["closed"])
	h.reopen()
	await th.wait_for(func(): return c.state == NetSession.State.WAITING)
	var d2 := th.net_node("Third2")
	d2.join_lobby("127.0.0.1", port)
	await th.wait_for(func(): return h.roster.size() == 3 and d2.in_team)
	th.check_eq("a joining member shows on every card list", [hs2.cards.roster.size(), cs2.cards.roster.size()], [3, 3])
	hs2._on_lobby_button("menu_y")
	th.check_eq("Y: Remove a Member mode, the cursor skips the own card", [hs2.card_mode, hs2.cards.selected], [true, 1])
	hs2._unhandled_input(_action("menu_down"))
	th.check_eq("down moves between the other cards", hs2.cards.selected, 2)
	hs2._unhandled_input(_action("menu_ok"))
	th.check_eq("A asks 'Remove this member from the team?'", hs2.popup != null, true)
	var gone := []
	d2.disbanded.connect(func(r): gone.append(r))
	var notices := []
	c.member_left.connect(func(n): notices.append(n))
	_ok(hs2.popup)
	await th.wait_for(func(): return not gone.is_empty())
	th.check_eq("Yes kicks the member", gone, ["kicked"])
	await th.wait_for(func(): return h.roster.size() == 2)
	th.check_eq("the other client got the notice", notices, ["Third2"])
	th.check_eq("notice text", cs2._notices.size() + (1 if cs2.notice != "" else 0), 1)
	# ---- leave / disband popups and where they lead
	var ends := []
	cs2.team_left.connect(func(k): ends.append("c:" + k))
	hs2.team_left.connect(func(k): ends.append("h:" + k))
	cs2.left_list.index = _idx(cs2, "leave")
	cs2._left_confirm(_idx(cs2, "leave"))
	th.check_eq("Leave This Team asks first", cs2.popup != null and ends.is_empty(), true)
	cs2.popup.press("menu_cancel", true)   # No
	await process_frame
	th.check_eq("No keeps the client in the team", ends.is_empty() and c.in_team, true)
	cs2._left_confirm(_idx(cs2, "leave"))
	_ok(cs2.popup)
	await th.wait_for(func(): return h.roster.size() == 1)
	th.check_eq("Yes leaves: Co-op Mode (client)", ends, ["c:client"])
	th.check_eq("the slot is free", h.roster.size(), 1)
	hs2._left_confirm(_idx(hs2, "disband"))
	th.check_eq("Disband asks first", hs2.popup != null, true)
	_ok(hs2.popup)
	th.check_eq("Yes disbands: Create a Team (host)", ends, ["c:client", "h:host"])
	# a client losing the team: OK popup, then Co-op Mode
	var h3 := th.net_node("Host3")
	port += 1
	h3.host_lobby({"max": 2, "hard": false, "chapter": 1}, port)
	var c3 := th.net_node("Guest3")
	c3.join_lobby("127.0.0.1", port)
	await th.wait_for(func(): return c3.in_team)
	var cs3 := _screen(c3)
	var lost := []
	cs3.team_left.connect(func(k): lost.append(k))
	h3.disband()
	await th.wait_for(func(): return cs3.popup != null)
	th.check_eq("team gone: the exe text in an OK popup", cs3.popup.message, "The team has been disbanded.")
	_ok(cs3.popup)
	await process_frame
	th.check_eq("OK -> Co-op Mode", lost, ["lost"])
	for n in [h, c, d, d2, h3, c3]:
		n.shutdown()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://online_test.cfg"))
	th.finish()

func _action(a: String) -> InputEvent:
	var e := InputEventAction.new()
	e.action = a
	e.pressed = true
	return e
