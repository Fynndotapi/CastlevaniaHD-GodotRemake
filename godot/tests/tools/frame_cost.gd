# Tool: godot --headless --path godot --script res://tests/tools/frame_cost.gd [-- 00_00 00_01 ...]
# M6/01 performance: CPU cost per frame on a stage, solo, player standing at the start point (headless = no rendering, so this is
# game logic only). Settles 3 s, then measures 10 s: physics step time and process frame time (avg / p95 / max, Performance monitors),
# then the per-class cost of one _physics_process call for StageObjects children (perf_names.gd method) and the players.
extends SceneTree
const STAGES := ["00_00", "00_01", "00_05"]
const SETTLE := 3.0
const MEASURE := 10.0

func _stats(a: Array) -> String:
	if a.is_empty():
		return "-"
	var s := a.duplicate()
	s.sort()
	var sum := 0.0
	for v in s:
		sum += v
	return "avg %.2f  p95 %.2f  max %.2f ms" % [sum / s.size(), s[int(s.size() * 0.95)], s[-1]]

func _init() -> void:
	GameInput.setup()
	await process_frame
	var only := OS.get_cmdline_user_args()
	for stage_id in STAGES if only.is_empty() else only:
		var host := Node2D.new()
		root.add_child(host)
		var l := StageLoader.new()
		l.build(host, stage_id, [{"char": 0, "color": 0}], 0)
		var t := 0.0
		while t < SETTLE:
			await physics_frame
			t += 1.0 / 60.0
		var phys := []
		var proc := []
		var steps := 0
		var t0 := Time.get_ticks_usec()
		while t < SETTLE + MEASURE:
			await process_frame
			phys.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
			proc.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
			t += 1.0 / 60.0
			steps += 1
		var wall := float(Time.get_ticks_usec() - t0) / 1000.0
		var so: StageObjects = l.objs
		print("STAGE %s  nodes %d  objects %d  StageObjects children %d  enemies %d  bones %d" % [stage_id, Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_COUNT), so.get_child_count(), so.all_enemies().size(), so.bones.size()])
		print("  physics step  ", _stats(phys))
		print("  process frame ", _stats(proc))
		print("  wall per frame %.2f ms over %d frames" % [wall / steps, steps])
		# per-class cost (20 extra calls each; state advances, fine for a measurement run)
		var by := {}
		var nodes: Array = so.get_children()
		nodes.append_array(l.players)
		for c in nodes:
			var s: Script = c.get_script()
			var k: String = s.resource_path.get_file() if s != null else c.get_class()
			if not by.has(k):
				by[k] = []
			by[k].append(c)
		var rows := []
		for k in by:
			var us0 := Time.get_ticks_usec()
			var calls := 0
			for rep in 20:
				for c in by[k]:
					if is_instance_valid(c) and c.has_method("_physics_process"):
						c._physics_process(1.0 / 60.0)
						calls += 1
			var us := float(Time.get_ticks_usec() - us0)
			if calls > 0:
				rows.append([us / float(calls), k, by[k].size(), us / 20.0])
		rows.sort_custom(func(a, b): return a[3] > b[3])
		var total := 0.0
		for r in rows:
			total += r[3]
		print("  per-class _physics_process total %.2f ms per frame; top 15:" % (total / 1000.0))
		for r in rows.slice(0, 15):
			print("    %-36s n=%-3d per call %6.0f us  class per frame %6.0f us" % [r[1], r[2], r[0], r[3]])
		host.queue_free()
		await process_frame
		await process_frame
	quit(0)
