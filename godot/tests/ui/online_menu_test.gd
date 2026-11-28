# Headless test: godot --headless --path godot --script res://tests/ui/online_menu_test.gd
# Online menus (roadmap M5/20): Online Play -> Co-op Mode (Match Setup) -> Create a Team / Join by IP. Rows, hints, greyed rows the cursor
# skips, back path, arrow rows (Player Max wraps 2..6, Hard only once unlocked), Port / Address entry (typed, pasted "ip:port"), the settings
# dict and the join request, the main menu entry (no Xbox LIVE popup).
extends SceneTree
var fails := 0

func _init() -> void:
	SaveData.debug_open_all = false
	OnlineConfig.path = "user://online_test.cfg"   # never touch the real user config
	DirAccess.remove_absolute(ProjectSettings.globalize_path(OnlineConfig.path))   # defaults, not the last run
	GameInput.setup()
	MenuInput.setup()
	await process_frame
	SaveData.set_current(SaveData.new())
	SaveData.sel_chapter = 1
	SaveData.sel_hard = false
	# main menu -> online
	var mm := MainMenu.new()
	root.add_child(mm)
	await process_frame
	var got := []
	mm.online_play.connect(func(): got.append("online"))
	mm.list.index = 1
	mm._on_confirm(1)
	_eq("Multiplayer opens Online Play", got, ["online"])
	mm.queue_free()
	# Online Play
	var m := OnlineMenu.new()
	root.add_child(m)
	await process_frame
	_eq("Online Play rows", m.list.rows.map(func(r): return r.text), ["Co-op Mode", "Survival Mode"])
	_eq("Survival Mode enabled (M5/28)", m.list.is_enabled(1), true)
	_eq("hint Co-op Mode", m.hint_label.text, "Join forces online and fight your way through the halls of Castlevania.")
	m.list.move(1)
	_eq("cursor moves to Survival Mode", m.list.index, 1)
	m.list.move(-1)
	_eq("and back to Co-op Mode", m.list.index, 0)
	# a real input event reaches the list in the book page (OnlineMenu._input must pass it on to MenuFrame._input; V 2026-11-28: controls froze)
	for pressed in [true, false]:
		var ev := InputEventAction.new()
		ev.action = &"menu_down"
		ev.pressed = pressed
		Input.parse_input_event(ev)
		await process_frame
		await process_frame
	_eq("menu_down input event moves the cursor", m.list.index, 1)
	m.list.move(-1)
	var back_main := []
	m.to_main_menu.connect(func(): back_main.append(1))
	# Match Setup
	m.list.check_on_confirm = false
	m.list.handle("menu_ok")
	_eq("Co-op Mode -> Match Setup", m.page, OnlineMenu.Page.MATCH)
	_eq("Match Setup rows (+ Nickname, one place for every way in)", m.list.rows.map(func(r): return r.text), ["Quick Match", "Custom Match", "Create a Team", "Join by Code", "Join by IP", "Nickname"])
	_eq("left page shows the current name", m.nick_text(), OnlineConfig.player_name())
	_eq("Quick / Custom enabled (M5/32; the server does the matching)", [m.list.is_enabled(0), m.list.is_enabled(1), m.list.is_enabled(2), m.list.is_enabled(3), m.list.is_enabled(4)], [true, true, true, true, true])
	_eq("cursor starts on Quick Match", m.list.index, 0)
	_eq("hint Quick Match", m.hint_label.text, "Join a Quick Match team.")
	m.list.move(1)
	m.list.move(1)
	_eq("hint Create a Team", m.hint_label.text, "Create a team.")
	m.list.move(1)
	_eq("hint Join by Code", m.hint_label.text, "Join a team with its invite code.")
	m.list.move(1)
	_eq("hint Join by IP", m.hint_label.text, "Join a team by its IP address.")
	m.list.move(-1)
	m.list.move(-1)
	m.list.move(-1)
	m.list.move(-1)
	m.list.move(-1)   # wraps to Nickname
	_eq("wrap", m.list.index, 5)
	_eq("hint Nickname", m.hint_label.text, "Choose the name other players see.")
	# Nickname on Match Setup: typed with spaces (shown in the row while typing), saved, 16 characters at most
	m.list.handle("menu_ok")
	_eq("A on Nickname starts typing", m.edit_row, 5)
	m.edit_text("Count Dracula the Third")
	_eq("left page shows the text being typed", [m.nick_editing(), m.nick_text()], [true, "Count Dracula th_"])
	m.edit_commit()
	_eq("nickname typed, trimmed to 16, saved", [OnlineConfig.player_name(), OnlineConfig.player_name().length() <= 16], ["Count Dracula th", true])
	_eq("left page shows the saved name", [m.nick_editing(), m.nick_text()], [false, "Count Dracula th"])
	m.list.handle("menu_ok")
	m.edit_text("Nobody")
	m.edit_cancel()
	_eq("cancel keeps the old name", [OnlineConfig.player_name(), m.nick_text()], ["Count Dracula th", "Count Dracula th"])
	m.list.move(-1)
	_eq("up to Join by IP", m.list.index, 4)
	# Join by IP
	m.list.handle("menu_ok")
	_eq("-> Join by IP", m.page, OnlineMenu.Page.JOIN)
	_eq("Join rows", m.list.rows.map(func(r): return r.text), ["Address", "Port", "Join"])
	m.join_addr = ""
	var joins := []
	m.join_requested.connect(func(ip, port): joins.append([ip, port]))
	m.list.handle("menu_down")
	m.list.handle("menu_down")
	m.list.handle("menu_ok")
	_eq("Join without an address: the OK popup, no request", [joins.size(), m.popup != null], [0, true])
	m.popup.list.handle("menu_ok")
	await process_frame
	_eq("popup closed", m.popup, null)
	m.list.index = 0
	m.list.handle("menu_ok")
	_eq("A on Address starts typing", m.edit_row, 0)
	m.edit_text("192.168.1.20:25000")
	m.edit_commit()
	_eq("pasted ip:port is split", [m.join_addr, m.join_port], ["192.168.1.20", 25000])
	m.list.index = 1
	m.list.handle("menu_ok")
	m.edit_text("24x6y8z")   # digits only
	m.edit_commit()
	_eq("port takes digits only", m.join_port, 2468)
	m.list.index = 2
	m.list.handle("menu_ok")
	_eq("Join request", joins, [["192.168.1.20", 2468]])
	_eq("parse_address", [OnlineMenu.parse_address("10.0.0.1"), OnlineMenu.parse_address("10.0.0.1:99"), OnlineMenu.parse_address("[::1]:7")], [["10.0.0.1", -1], ["10.0.0.1", 99], ["::1", 7]])
	m.set_busy("Searching for the team...")
	_eq("busy blocks the list", m.list.active, false)
	m.set_busy("")
	# back path
	m._on_back()
	_eq("Back from Join -> Match Setup", m.page, OnlineMenu.Page.MATCH)
	# Create a Team
	m.list.index = 2
	m.list.handle("menu_ok")
	_eq("-> Create a Team", m.page, OnlineMenu.Page.CREATE)
	_eq("Create rows (Private Slots / Country hidden)", m.list.rows.map(func(r): return r.text), ["Player Max", "Team Type", "Difficulty", "Chapter", "Port", "Create Team"])
	_eq("hint Player Max", m.hint_label.text, "Set a maximum number of players for the team.")
	_eq("Player Max default 6", m._value("max"), "6")
	m.change(1)
	_eq("Player Max wraps 6 -> 2", m._value("max"), "2")
	m.change(-1)
	_eq("... and back to 6", m._value("max"), "6")
	m.change(-1)
	_eq("5", m._value("max"), "5")
	m.list.index = 1   # Team Type: Public <-> Invite Only (saved in the config)
	_eq("Team Type default Public", m._value("vis"), "Public")
	m.change(1)
	_eq("Team Type toggles", [m._value("vis"), OnlineConfig.public_lobby], ["Invite Only", false])
	m.change(1)
	_eq("... and back", m._value("vis"), "Public")
	m.list.index = 2   # Difficulty: Hard is locked on a fresh save
	m.change(1)
	_eq("Hard stays locked", m._value("diff"), "Normal")
	SaveData.current().set_cleared(6, false)
	m.change(1)
	_eq("Hard once chapter 6 is cleared", m._value("diff"), "Hard")
	m.change(1)
	_eq("difficulty toggles back", m._value("diff"), "Normal")
	m.list.index = 3   # Chapter: only open chapters
	_eq("chapter 1", m._value("chapter"), "1")
	var open: Array = m.chapters()
	m.change(1)
	_eq("chapter steps to the next open one", SaveData.sel_chapter, open[1])
	m.change(-1)
	m.change(-1)
	_eq("... and wraps backwards", SaveData.sel_chapter, open[open.size() - 1])
	m.change(1)
	_eq("... and forwards", SaveData.sel_chapter, 1)
	_eq("only open chapters are offered (2 needs chapter 1 cleared)", 2 in open, false)
	SaveData.current().set_cleared(1, false)
	_eq("chapter 2 offered once chapter 1 is cleared", 2 in m.chapters(), true)
	m.change(1)
	var sel_before := SaveData.sel_chapter
	SaveData.sel_chapter = 2
	m.list.index = 4
	m.list.handle("menu_ok")
	m.edit_text("30000")
	m.edit_commit()
	var hosts := []
	m.host_requested.connect(func(s): hosts.append(s))
	m.list.index = 5
	m.list.handle("menu_ok")
	_eq("host request dict (online = register with the server, public by default)", hosts, [{"max": 5, "hard": false, "chapter": 2, "port": 30000, "survival": false, "online": true, "public": true}])
	m._on_back()
	_eq("Back from Create -> Match Setup", m.page, OnlineMenu.Page.MATCH)
	_eq("the cursor returns to Create a Team", m.list.index, 2)
	# Join by Code
	m.list.index = 3
	m.list.handle("menu_ok")
	_eq("-> Join by Code", m.page, OnlineMenu.Page.CODE)
	_eq("Code rows", m.list.rows.map(func(r): return r.text), ["Invite Code", "Join"])
	var codes := []
	m.join_code_requested.connect(func(c): codes.append(c))
	m.list.index = 1
	m.list.handle("menu_ok")
	_eq("Join without a code: notice, no request", [codes.size(), m.popup != null], [0, true])
	m.popup.list.handle("menu_ok")
	await process_frame
	m.list.index = 0
	m.list.handle("menu_ok")
	m.edit_text("ab0o1i-c2d3ef9")   # upper case, no 0 O 1 I, 6 characters at most
	m.edit_commit()
	_eq("code typed: upper case, only the code alphabet, 6 characters", m.code_text, "ABC2D3")
	m.list.index = 1
	m.list.handle("menu_ok")
	_eq("Join by Code request", codes, ["ABC2D3"])
	m._on_back()
	# Quick Match
	var quicks := []
	m.quick_requested.connect(func(s): quicks.append(s))
	m.list.index = 0
	m.list.handle("menu_ok")
	_eq("Quick Match request carries the create settings", [quicks.size(), quicks[0].get("online"), quicks[0].get("public")], [1, true, true])
	# Custom Match: filter page, then the result list
	m.list.index = 1
	m.list.handle("menu_ok")
	_eq("-> Custom Match filter", m.page, OnlineMenu.Page.CUSTOM)
	_eq("Custom rows (Country hidden)", m.list.rows.map(func(r): return r.text), ["Difficulty", "Chapter", "Begin Search"])
	_eq("filter defaults Any / Any", [m._value("diff"), m._value("chapter")], ["Any", "Any"])
	m.list.index = 0
	m.change(1)
	_eq("difficulty Any -> Normal", m._value("diff"), "Normal")
	m.change(1)
	_eq("Hard is offered once unlocked (set above)", m._value("diff"), "Hard")
	m.change(1)
	_eq("... and wraps to Any", m._value("diff"), "Any")
	m.list.index = 1
	m.change(1)
	_eq("chapter Any -> 1", m._value("chapter"), "1")
	m.change(-1)
	_eq("... back to Any", m._value("chapter"), "Any")
	m.results = [{"id": "aa", "name": "Alice", "chapter": 2, "hard": false, "players": 2, "max": 4, "age_s": 12}, {"id": "bb", "name": "Bob", "chapter": 1, "hard": true, "players": 1, "max": 6, "age_s": 300}]
	m._enter(OnlineMenu.Page.RESULTS)
	_eq("result rows", m.list.rows.map(func(r): return r.text), ["Alice 2/4", "Bob 1/6"])
	_eq("result hint", m.hint_label.text, "Chapter 2, Normal, 12 s ago.")
	var picks := []
	m.join_online_requested.connect(func(id): picks.append(id))
	m.list.handle("menu_ok")
	_eq("picking a team requests the join", picks, ["aa"])
	m._on_back()
	_eq("Back from the results -> filter", m.page, OnlineMenu.Page.CUSTOM)
	m._on_back()
	_eq("Back from the filter -> Match Setup", m.page, OnlineMenu.Page.MATCH)
	m._on_back()
	m._on_back()
	_eq("Back from Online Play -> main menu", [m.page, back_main.size()], [OnlineMenu.Page.ONLINE, 1])
	# browser build (M5/33): internet play is WebRTC and works there; only Join by IP (ENet / UDP) gives the notice and stays on Match Setup
	m._enter(OnlineMenu.Page.MATCH)
	m.web_build = true
	var web_rows := {}
	for k in m.list.rows.size():
		web_rows[m.list.rows[k].id] = k
	m._on_confirm(web_rows["join"])
	_eq("web build: join shows the notice, stays on Match Setup", [m.popup != null, m.page], [true, OnlineMenu.Page.MATCH])
	if m.popup != null:
		m.popup.list.handle("menu_ok")
	OnlineConfig.webrtc = false   # switched off (or no WebRTC): internet rows give the notice in a browser
	for id in ["quick", "custom", "create", "code"]:
		m._on_confirm(web_rows[id])
		_eq("web build, WebRTC off: " + id + " shows the notice", [m.popup != null, m.page], [true, OnlineMenu.Page.MATCH])
		if m.popup != null:
			m.popup.list.handle("menu_ok")
	OnlineConfig.webrtc = true   # switched on (needs the extension in this desktop test, as the browser has it built in)
	m._on_confirm(web_rows["code"])
	_eq("web build: Join by Code opens its page", [m.popup == null, m.page], [true, OnlineMenu.Page.CODE])
	m._on_back()
	m._on_confirm(web_rows["custom"])
	_eq("web build: Custom Match opens its page", [m.popup == null, m.page], [true, OnlineMenu.Page.CUSTOM])
	m._on_back()
	m._on_confirm(web_rows["create"])
	_eq("web build: Create a Team opens its page", [m.popup == null, m.page], [true, OnlineMenu.Page.CREATE])
	m._on_back()
	m.web_build = false
	OnlineConfig.webrtc = true   # back to the default
	DirAccess.remove_absolute(ProjectSettings.globalize_path(OnlineConfig.path))
	print("online_menu_test: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(fails)

func _eq(name: String, got, want) -> void:
	if got != want:
		fails += 1
		print("FAIL ", name, ": got ", got, " want ", want)
