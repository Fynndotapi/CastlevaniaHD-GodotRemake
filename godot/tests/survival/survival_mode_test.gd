# Headless test: godot --headless --path godot --script res://tests/survival/survival_mode_test.gd
# Survival fix list 1-2 (docs/SURVIVAL.md "Mode flag", "Lobby differences"; roadmap M5/28): the play mode value (0 solo, 1 Co-op, 2 Survival) and its one getter
# `StageSession.survival()`, the Online Play Survival row, Create a Team without the Chapter row, Finalize Team / Start the Game needing 2+ members.
extends SceneTree
var fails := 0
var port := 24870

func _eq(name: String, got, want) -> void:
	if got != want:
		fails += 1
		print("FAIL ", name, ": got ", got, " want ", want)
	else:
		print("PASS ", name)

func _wait(cond: Callable, max_s := 4.0) -> bool:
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

func _init() -> void:
	SaveData.debug_open_all = false
	OnlineConfig.path = "user://online_test.cfg"
	GameInput.setup()
	MenuInput.setup()
	await process_frame
	SaveData.set_current(SaveData.new())
	_eq("play mode starts at 0 (local)", StageSession.play_mode, StageSession.MODE_SOLO)
	_eq("survival() false in mode 0", StageSession.survival(), false)
	# ---- the Online Play row and Match Setup
	var m := OnlineMenu.new()
	root.add_child(m)
	await process_frame
	_eq("Survival Mode row is enabled", m.list.is_enabled(1), true)
	m.list.index = 1
	m.list._place_pen()
	m.list.check_on_confirm = false
	m.list.handle("menu_ok")
	_eq("Survival Mode opens Match Setup", m.page, OnlineMenu.Page.MATCH)
	_eq("session choice = Survival", OnlineMenu.survival, true)
	m.list.index = 2
	m.list.handle("menu_ok")
	_eq("Create a Team page", m.page, OnlineMenu.Page.CREATE)
	_eq("Create a Team rows: no Chapter row in Survival", m.list.rows.map(func(r): return r.text), ["Player Max", "Team Type", "Difficulty", "Port", "Create Team"])
	var st := m.settings()
	_eq("settings carry survival and chapter 1", [st.survival, st.chapter], [true, 1])
	m.queue_free()
	OnlineMenu.survival = false   # Co-op: the Chapter row is back
	var m2 := OnlineMenu.new()
	m2.page = OnlineMenu.Page.CREATE
	root.add_child(m2)
	await process_frame
	_eq("Co-op Create a Team keeps the Chapter row", m2.list.rows.map(func(r): return r.text), ["Player Max", "Team Type", "Difficulty", "Chapter", "Port", "Create Team"])
	m2.queue_free()
	# ---- the session: host sets the mode at creation, a client takes it from the host's settings on join
	var h := _node("H")
	h.char_id = 1
	h.host_lobby({"max": 3, "hard": false, "chapter": 4, "survival": true}, port)
	_eq("host: play mode 2 after team creation", StageSession.play_mode, StageSession.MODE_SURVIVAL)
	_eq("host: survival() true", StageSession.survival(), true)
	_eq("Survival chapter forced to 1", h.settings.chapter, 1)
	_eq("host alone: Finalize refused (needs 2+)", h.finalize(), false)
	_eq("host alone: still waiting", h.state, NetSession.State.WAITING)
	StageSession.play_mode = StageSession.MODE_SOLO   # prove the client sets it itself
	var c := _node("C")
	c.char_id = 2
	c.join_lobby("127.0.0.1", port)
	await _wait(func(): return h.roster.size() == 2 and c.in_team)
	_eq("client: settings.survival from the host", bool(c.settings.survival), true)
	_eq("client: play mode 2 on join", StageSession.play_mode, StageSession.MODE_SURVIVAL)
	_eq("2 members: Finalize accepted", h.finalize(), true)
	await _wait(func(): return c.state == NetSession.State.FINALIZED)
	h.set_ready(true)
	c.set_ready(true)
	await _wait(func(): return h.all_ready())
	_eq("2 members ready: Start accepted", h.try_start(), true)
	# ---- Co-op: one member may Finalize and Start; play mode 1
	var h2 := _node("H2")
	h2.char_id = 1
	h2.host_lobby({"max": 2, "hard": false, "chapter": 1}, port + 1)
	_eq("Co-op host: play mode 1", StageSession.play_mode, StageSession.MODE_COOP)
	_eq("Co-op: min members 1", h2.min_members(), 1)
	_eq("Co-op alone: Finalize works", h2.finalize(), true)
	h2.set_ready(true)
	_eq("Co-op alone: Start works", h2.try_start(), true)
	# Survival team: Start refused when a member leaves before it (1 member left)
	var h3 := _node("H3")
	h3.char_id = 1
	h3.host_lobby({"max": 2, "survival": true}, port + 2)
	h3.state = NetSession.State.FINALIZED
	h3.roster[0][NetSession.R_READY] = true
	_eq("Survival Start refused with 1 member", h3.try_start(), false)
	h3.shutdown()
	_eq("shutdown returns the play mode to 0", StageSession.play_mode, StageSession.MODE_SOLO)
	for n in [h, c, h2]:
		n.shutdown()
	OnlineMenu.survival = false
	quit(1 if fails > 0 else 0)
