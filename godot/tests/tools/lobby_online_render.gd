# Debug render (not headless): godot --path godot --script res://tests/tools/lobby_online_render.gd -- <out dir>
# Renders the online menus and the lobby pages (no network: the NetSession is filled by hand) to <out dir>/online_*.png, to compare with
# docs/screens/multiplayer/01..15 (host captures; the client pages come from the exe notes only).
extends SceneTree
var out := ""
var step := 0
var ticks := 0
var scr: Node = null
var steps: Array = []

func _init() -> void:
	GameInput.setup()
	MenuInput.setup()
	out = OS.get_cmdline_user_args()[0]
	SaveData.set_current(SaveData.new_game())
	SaveData.debug_open_all = true
	steps = [
		["online_01_online_play", func(): return _menu(OnlineMenu.Page.ONLINE)],
		["online_02_match_setup", func(): return _menu(OnlineMenu.Page.MATCH)],
		["online_03_create_team", func(): return _menu(OnlineMenu.Page.CREATE)],
		["online_04_join_by_ip", func(): return _menu(OnlineMenu.Page.JOIN)],
		["online_05_host_waiting", func(): return _lobby(true, NetSession.State.WAITING, 3, false)],
		["online_06_host_prep", func(): return _lobby(true, NetSession.State.FINALIZED, 3, false)],
		["online_07_host_all_ready", func(): return _lobby(true, NetSession.State.FINALIZED, 3, true)],
		["online_08_client_waiting", func(): return _lobby(false, NetSession.State.WAITING, 3, false)],
		["online_09_client_prep", func(): return _lobby(false, NetSession.State.FINALIZED, 3, false)],
		["online_10_six_cards", func(): return _lobby(true, NetSession.State.FINALIZED, 6, false)],
	]

func _menu(p: OnlineMenu.Page) -> Node:
	var m := OnlineMenu.new()
	m.page = p
	root.add_child(m)
	return m

func _lobby(host: bool, st: int, n_members: int, all_ready: bool) -> Node:
	var n := NetSession.new()
	n.lobby = true
	n._host = host
	n.state = st as NetSession.State
	n.settings = {"max": 6, "hard": false, "chapter": 1}
	for i in n_members:
		var r := [i + 1, [1, 2, 3, 6, 7, 4][i], ["Pooper619", "Guest", "Alpha", "Beta", "Gamma", "Delta"][i], 0, all_ready, 0, false, [0, 20, 90, 200, 400, 700][i], 0x7FF]
		n.roster.append(r)
	if n_members > 1 and not all_ready:
		n.roster[1][NetSession.R_REQ_CH] = 2
	n.local_slot = 0 if host else 1
	root.add_child(n)
	var s := LobbyScreen.create(n, "192.168.1.20:24680")
	root.add_child(s)
	s.cards.finish_slide()
	return s

func _process(_d: float) -> bool:
	ticks += 1
	if ticks % 12 == 1:
		if scr != null:
			scr.queue_free()
		if step >= steps.size():
			return true
		scr = steps[step][1].call()
	elif ticks % 12 == 9 and scr != null:
		root.get_texture().get_image().save_png("%s/%s.png" % [out, steps[step][0]])
		step += 1
	return false
