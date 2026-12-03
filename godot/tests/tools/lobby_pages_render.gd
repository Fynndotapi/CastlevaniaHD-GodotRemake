# Debug render (not headless): godot --path godot --script res://tests/tools/lobby_pages_render.gd -- <out dir>
# The four multiplayer lobby pages from the exe tables (docs/menus/multiplayer-lobby.md, MN-multiplayer-lobby-9): 0xe host waiting, 0xf client waiting, 0xc host
# Preparations, 0xd client Preparations, each in its states (cursor left / right, ready, everyone ready, full team). No network: the NetSession is filled by hand.
# Writes <out dir>/lobby_<page>_<state>.png.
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
		["0e_host_wait_left", func(): return _page(true, false, 3, {})],
		["0e_host_wait_right", func(): return _page(true, false, 3, {"right": true})],
		["0f_client_wait_left", func(): return _page(false, false, 3, {})],
		["0c_host_prep_left", func(): return _page(true, true, 3, {})],
		["0c_host_prep_right", func(): return _page(true, true, 3, {"right": true})],
		["0c_host_prep_ready_not_all", func(): return _page(true, true, 3, {"ready": [0]})],
		["0c_host_prep_all_ready", func(): return _page(true, true, 3, {"ready": [0, 1, 2]})],
		["0d_client_prep_left", func(): return _page(false, true, 3, {})],
		["0d_client_prep_right", func(): return _page(false, true, 3, {"right": true})],
		["0d_client_prep_ready", func(): return _page(false, true, 3, {"ready": [1]})],
		["0c_host_prep_survival", func(): return _page(true, true, 2, {"survival": true})],
	]

# a lobby screen of `n_members` members; opts: right = cursor on the right list, ready = roster slots that are ready, survival
func _page(host: bool, prep: bool, n_members: int, opts: Dictionary) -> Node:
	var n := NetSession.new()
	n.lobby = true
	n._host = host
	n.state = (NetSession.State.FINALIZED if prep else NetSession.State.WAITING) as NetSession.State
	n.settings = {"max": 6, "hard": false, "chapter": 4, "survival": bool(opts.get("survival", false))}
	for i in n_members:
		var r := [i + 1, [1, 2, 3, 6, 7, 4][i], ["Pooper619", "Guest", "Alpha", "Beta", "Gamma", "Delta"][i], 0, false, 0, false, [0, 20, 90, 200, 400, 700][i], 0x7FF]
		n.roster.append(r)
	for i in opts.get("ready", []):
		n.roster[i][NetSession.R_READY] = true
	n.local_slot = 0 if host else 1
	root.add_child(n)
	var s := LobbyScreen.create(n, "192.168.1.20:24680")
	root.add_child(s)
	s.cards.finish_slide()
	if opts.get("right", false):
		s._focus(true)
	return s

func _process(_d: float) -> bool:
	ticks += 1
	if ticks % 120 == 1:
		if scr != null:
			scr.queue_free()
		if step >= steps.size():
			return true
		scr = steps[step][1].call()
	elif ticks % 120 == 100 and scr != null:
		root.get_texture().get_image().save_png("%s/lobby_%s.png" % [out, steps[step][0]])
		step += 1
	return false
