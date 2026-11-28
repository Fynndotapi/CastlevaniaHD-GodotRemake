# Audit tool: godot --headless --path godot --script res://tests/tools/puppet_audit.gd [-- 00_03 ...]
# Roadmap M5/29 puppet audit. Builds every stage of main.gd STAGES as host + one client (real_stage_online_test pattern), then moves the client's
# player (and the host's) next to one enemy of every script class in turn, ~0.3 s each, so the puppet's boxes() / contact_boxes() / draw run.
# Also compares EnemyBase.visual_state() (anim, visibility, skeleton anim / flip) of the host's and the client's copy: "VISUAL MISMATCH" lines.
# Script errors go to stderr as "SCRIPT ERROR": run with `2>&1 | grep -B1 -A4 "SCRIPT ERROR"` and read which enemy file they name.
extends SceneTree
var port := 24950
const STAGES := ["00_00", "00_01", "00_02", "00_05", "00_07", "00_08", "00_03", "00_04", "00_09", "00_10", "00_11"]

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

func _put(p: Player, pos: Vector2) -> void:
	p.position = pos
	p.fx = pos.x
	p.fy = pos.y

var mismatches := 0

func _visual_diff(h: EnemyBase, c: EnemyBase) -> Dictionary:
	var a := h.visual_state()
	var b := c.visual_state()
	var out := {}
	for k in a:
		if a[k] != b.get(k):
			out[k] = [a[k], b.get(k)]
	return out

func _init() -> void:
	GameInput.setup()
	await process_frame
	var only := OS.get_cmdline_user_args()
	for stage_id in STAGES:
		if not only.is_empty() and not (stage_id in only):
			continue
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
		var ld := []
		for n in t:
			var specs := []
			for r in n.roster:
				specs.append({"char": int(r[NetSession.R_CHAR]), "color": 0})
			seed(n.start_seed)
			var l := StageLoader.new()
			l.build(n.get_parent(), stage_id, specs, n.local_slot)
			n.attach(l.players, l.objs, l.session, l.chests())
			ld.append(l)
		var host_es: Array = ld[0].objs.all_enemies()
		var seen := {}
		var visits: Array = []   # [index, script path]
		for i in host_es.size():
			var sp: String = host_es[i].get_script().resource_path
			if not seen.has(sp):
				seen[sp] = i
				visits.append([i, sp])
		print("== ", stage_id, ": ", host_es.size(), " enemies, ", visits.size(), " classes")
		for v in visits:
			var he: EnemyBase = host_es[v[0]]
			var ce: EnemyBase = ld[1].objs.all_enemies()[v[0]]
			print("   visit ", v[1].get_file(), " at ", he.position)
			_put(ld[1].players[1], he.position + Vector2(20, 0))
			_put(ld[0].players[0], he.position + Vector2(-20, 0))
			for k in 20:
				await physics_frame
			# visual state host vs client (what the player sees): a difference must persist over 150 more frames (state changes in flight are fine; a lost unreliable packet heals with the 2 s refresh)
			var diff := _visual_diff(he, ce)
			if not diff.is_empty():
				for k in 150:
					await physics_frame
				diff = _visual_diff(he, ce)
			if not diff.is_empty():
				print("   VISUAL MISMATCH ", v[1].get_file(), " ", diff)
				mismatches += 1
			# force the puppet through its box / draw code even when asleep
			ce.boxes()
			if ce.has_method("contact_boxes"):
				ce.contact_boxes()
			ce.queue_redraw()
		await _wait(func(): return false, 5.0)
		for n in t:
			n.shutdown()
			n.get_parent().queue_free()
		await process_frame
		await process_frame
	print("puppet_audit: done, visual mismatches: ", mismatches)
	quit(0)
