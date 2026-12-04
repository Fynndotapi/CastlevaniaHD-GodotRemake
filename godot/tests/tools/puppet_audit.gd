# Audit tool: godot --headless --path godot --script res://tests/tools/puppet_audit.gd [-- 00_03 ...]
# Roadmap M5/29 puppet audit. Builds every stage of main.gd STAGES as host + one client (real_stage_online_test pattern), then moves the client's
# player (and the host's) next to one enemy of every script class in turn, ~0.3 s each, so the puppet's boxes() / contact_boxes() / draw run.
# Also compares EnemyBase.visual_state() (anim, visibility, skeleton anim / flip) of the host's and the client's copy: "VISUAL MISMATCH" lines,
# and each console's own player against its copy on the other console (Player.visual_state(), M5/34): "PLAYER COPY MISMATCH" lines.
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

## Player copies (M5/34): every console's own player vs its copy on the other console (Player.visual_state(); position within 16 px, frame within one
## send interval: both are polled up to 150 frames before a "PLAYER COPY MISMATCH" line).
var player_mismatches := 0
const PLAYER_KEYS := ["anim", "facing", "visible", "modulate", "rotation", "draw_offset", "palette", "invis", "skeleton", "dead", "down", "low", "ailments", "exe_state", "walk_dir"]

func _player_diff(own: Player, copy: Player) -> Dictionary:
	var a := own.visual_state()
	var b := copy.visual_state()
	var out := {}
	for k in PLAYER_KEYS:
		if a[k] != b[k]:
			out[k] = [a[k], b[k]]
	if (a.pos as Vector2i - b.pos as Vector2i).length() > 16.0:   # the copy trails by one send interval (a falling player moves ~13 px in 1/30 s)
		out["pos"] = [a.pos, b.pos]
	return out

func _check_players(ld: Array, where: String) -> void:
	for side in 2:
		var own: Player = ld[side].players[side]
		var copy: Player = ld[1 - side].players[side]
		var diff := _player_diff(own, copy)
		var k := 0
		while not diff.is_empty() and k < 150:
			await physics_frame
			diff = _player_diff(own, copy)
			k += 1
		if not diff.is_empty():
			print("   PLAYER COPY MISMATCH slot ", side, " ", where, " ", diff)
			player_mismatches += 1

## Nodes added under each console's level after the build, by script (inner classes: "<file>::inner"), players and their subtrees left out.
var _added := [{}, {}]
var _levels := [null, null]

var _vis0: NetVisuals = null   # the host's visuals (which new nodes its world source streams)
var _streamed := {}            # host nodes its world source streams: what is added below them is theirs (a scythe's sprite)

func _script_label(n: Node) -> String:   # file of the node's script, "inner of <nearest file>" for an inner class
	var s: Script = n.get_script()
	if s.resource_path != "":
		return s.resource_path.get_file()
	var a := n.get_parent()
	while a != null and (a.get_script() == null or (a.get_script() as Script).resource_path == ""):
		a = a.get_parent()
	return "inner of " + (((a.get_script() as Script).resource_path.get_file()) if a != null else "level")

func _on_added(n: Node) -> void:
	for side in 2:
		var lv = _levels[side]
		if lv == null or not is_instance_valid(lv) or not lv.is_ancestor_of(n):
			continue
		var a := n.get_parent()
		while a != null and a != lv:
			if a is Player:
				return
			a = a.get_parent()
		if n is Player:
			return
		var s: Script = n.get_script()
		if s == null:
			return
		if side == 0 and _vis0 != null:
			if _vis0.streams_world(n):   # the host's world source relays it (sprite or replica): not host-only
				_streamed[n] = true
				return
			var up := n.get_parent()
			while up != null and up != lv:
				if _streamed.has(up) or up.has_meta("net_shot"):   # below a streamed shot: the client's copy builds its own parts
					return
				up = up.get_parent()
		var key := s.resource_path.get_file()
		if (key == "step_sprite.gd" or key == "fx_sprite.gd") and n.get_parent() != null:   # who made it
			var par := n.get_parent()
			var gp := par.get_parent()
			key += "<" + (_script_label(par) if par.get_script() != null else par.get_class() + (">" + _script_label(gp) if gp != null and gp.get_script() != null else ""))
		if key == "":
			var b := s.get_base_script()
			key = (b.resource_path.get_file() if b != null else "?") + "::inner"
		if key.begins_with("enemy_") or key.contains("::inner") or s.resource_path.begins_with("res://combat/") or s.resource_path.begins_with("res://enemies/"):
			_added[side][key] = int(_added[side].get(key, 0)) + 1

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
		_added = [{}, {}]
		_levels = [t[0].get_parent(), t[1].get_parent()]
		_vis0 = t[0].vis
		if not node_added.is_connected(_on_added):
			node_added.connect(_on_added)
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
			await _check_players(ld, v[1].get_file())
			# force the puppet through its box / draw code even when asleep
			ce.boxes()
			if ce.has_method("contact_boxes"):
				ce.contact_boxes()
			ce.queue_redraw()
		await _wait(func(): return false, 5.0)
		# M5/34: objects the host's enemies made that the client never had (not streamed: inner classes, cosmetic effects, non-harmful parts)
		var only_host := []
		for k in _added[0]:
			if not _added[1].has(k):
				only_host.append("%s x%d" % [k, _added[0][k]])
		only_host.sort()
		print("   HOST-ONLY OBJECTS ", stage_id, " (", only_host.size(), "): ", ", ".join(only_host))
		for n in t:
			n.shutdown()
			n.get_parent().queue_free()
		await process_frame
		await process_frame
	print("puppet_audit: done, visual mismatches: ", mismatches, ", player copy mismatches: ", player_mismatches)
	quit(0)
