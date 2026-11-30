# Tool: godot --headless --path godot --script res://tests/tools/net_bandwidth.gd [-- 00_00 00_01 ...]
# M5/34 bandwidth audit: host + one client on each stage (lobby -> StageLoader), both players at their start points, 6 s measured after a 3 s settle.
# Prints per client: ENEMIES (enemy snapshots + the shot stream) and the player streams (PLAYER, VIS of one player), and the top enemy classes by bytes.
# Payload bytes only (var_to_bytes; no ENet / UDP headers).
extends SceneTree
var port := 25210
const STAGES := ["00_00", "00_01", "00_05"]
const SECONDS := 6.0

func _wait(cond: Callable, max_s := 4.0) -> bool:
	var t := 0.0
	while not cond.call():
		if t > max_s:
			return false
		await physics_frame
		t += 1.0 / 60.0
	return true

func _node(nm: String) -> NetSession:
	var side := Node2D.new()
	side.name = nm
	root.add_child(side)
	set_multiplayer(SceneMultiplayer.new(), side.get_path())
	var n := NetSession.new()
	n.my_name = nm
	side.add_child(n)
	return n

func _init() -> void:
	GameInput.setup()
	SePlayer.enabled = false
	await process_frame
	var only := OS.get_cmdline_user_args()
	for stage_id in STAGES if only.is_empty() else only:
		port += 1
		var t := [_node("H"), _node("C")]
		t[0].char_id = 1
		t[0].host_lobby({"max": 2, "hard": false, "chapter": 1}, port)
		t[1].char_id = 2
		t[1].join_lobby("127.0.0.1", port)
		await _wait(func(): return t[0].roster.size() == 2 and t[1].in_team)
		t[0].finalize()
		await _wait(func(): return t.all(func(x): return x.state == NetSession.State.FINALIZED))
		for x in t:
			x.set_ready(true)
		await _wait(func(): return t[0].all_ready())
		t[0].try_start()
		await _wait(func(): return t.all(func(x): return x.started))
		for n in t:
			var specs := []
			for r in n.roster:
				specs.append({"char": int(r[NetSession.R_CHAR]), "color": 0})
			seed(n.start_seed)
			var l := StageLoader.new()
			l.build(n.get_parent(), stage_id, specs, n.local_slot)
			n.attach(l.players, l.objs, l.session, l.chests())
		await _wait(func(): return false, 3.0)
		var h: NetSession = t[0]
		h.measure = true
		t[1].measure = true
		var e0: int = h.enemy_bytes_total
		await _wait(func(): return false, SECONDS)
		var enemies := float(h.enemy_bytes_total - e0) / SECONDS
		var pl := float(t[1].player_bytes_total) / SECONDS
		var vs := float(t[1].vis_bytes_total) / SECONDS
		print("== %s: per client ENEMIES %.1f KB/s, one player's PLAYER %.2f KB/s + VIS %.2f KB/s" % [stage_id, enemies / 1000.0, pl / 1000.0, vs / 1000.0])
		var ks: Array = h.enemy_bytes_by_class.keys()
		ks.sort_custom(func(a, b): return h.enemy_bytes_by_class[a] > h.enemy_bytes_by_class[b])
		for k in ks.slice(0, 8):
			print("   %-36s %.1f KB/s" % [k, float(h.enemy_bytes_by_class[k]) / SECONDS / 1000.0])
		for n in t:
			n.shutdown()
			n.get_parent().queue_free()
		await process_frame
		await process_frame
	quit(0)
