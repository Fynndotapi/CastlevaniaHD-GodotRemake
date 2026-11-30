# Tool (windowed, NOT headless): godot --path godot --rendering-method gl_compatibility --disable-vsync --script res://tests/tools/process_cost.gd [-- 00_00 ...]
# M6/01 web rendering: what the per-rendered-frame _process half costs (PerfReadout showed ~3.6 ms per frame on desktop). Builds the stage solo
# like frame_cost.gd, settles 3 s, then lists: nodes processing (script _process / internal) by class, nodes with a script _draw,
# the per-class cost of one script _process call, and how many canvas items redraw per frame (NOTIFICATION_DRAW count).
extends SceneTree
const SETTLE := 3.0

var _t_proc := 0
var _acc := 0.0

func _window_ms(frames: int) -> float:   # avg process_frame -> frame_pre_draw over `frames` rendered frames
	_acc = 0.0
	for i in frames:
		await process_frame
		_t_proc = Time.get_ticks_usec()
		await RenderingServer.frame_pre_draw
		_acc += (Time.get_ticks_usec() - _t_proc) / 1000.0
	return _acc / frames

func _init() -> void:
	GameInput.setup()
	await process_frame
	var only := OS.get_cmdline_user_args()
	var flow := "--flow" in only   # boot the real game (main/flow.tscn) instead; pass `--flow --stage 00_00`
	if flow:
		only = ["flow"]
	for stage_id in (["00_00"] if only.is_empty() else only):
		var host: Node
		if flow:
			host = load("res://main/flow.tscn").instantiate()
			root.add_child(host)
		else:
			host = Node2D.new()
			root.add_child(host)
			var l := StageLoader.new()
			l.build(host, stage_id, [{"char": 0, "color": 0}], 0)
		var t := 0.0
		while t < SETTLE:
			await process_frame
			t += 1.0 / 60.0
		var nodes: Array = []
		var stack: Array = [host]
		while not stack.is_empty():
			var n: Node = stack.pop_back()
			stack.append_array(n.get_children())
			nodes.append(n)
		var proc := {}
		var internal := {}
		var drawers := {}
		for n in nodes:
			var s: Script = n.get_script()
			var k: String = s.resource_path.get_file() if s != null else n.get_class()
			if n.is_processing() and s != null and n.has_method("_process"):
				if not proc.has(k):
					proc[k] = []
				proc[k].append(n)
			if n.is_processing_internal():
				internal[n.get_class()] = internal.get(n.get_class(), 0) + 1
			if s != null and n.has_method("_draw"):
				drawers[k] = drawers.get(k, 0) + 1
		print("STAGE %s  nodes %d  canvas items %d" % [stage_id, nodes.size(), Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
		print("  internal processing: ", internal)
		print("  script _draw: ", drawers)
		# redraws per frame: wrap via draw signal on every CanvasItem
		var counts := {}
		for n in nodes:
			if n is CanvasItem:
				var s2: Script = n.get_script()
				var k2: String = s2.resource_path.get_file() if s2 != null else n.get_class()
				(n as CanvasItem).draw.connect(func(): counts[k2] = counts.get(k2, 0) + 1)
		for i in 60:
			await process_frame
		var crow := []
		for k in counts:
			crow.append([counts[k] / 60.0, k])
		crow.sort_custom(func(a, b): return a[0] > b[0])
		print("  redraws per frame (top): ", crow.slice(0, 15))
		var rows := []
		for k in proc:
			var us0 := Time.get_ticks_usec()
			var calls := 0
			for rep in 20:
				for c in proc[k]:
					if is_instance_valid(c):
						c._process(1.0 / 60.0)
						calls += 1
			var us := float(Time.get_ticks_usec() - us0)
			if calls > 0:
				rows.append([us / 20.0, k, proc[k].size()])
		rows.sort_custom(func(a, b): return a[0] > b[0])
		var total := 0.0
		for r in rows:
			total += r[0]
		print("  script _process per frame total %.2f ms over %d classes" % [total / 1000.0, rows.size()])
		for r in rows.slice(0, 20):
			print("    %7.1f us  x%-3d %s" % [r[0], r[2], r[1]])
		var base: float = await _window_ms(120)
		var spr: Array = []
		for n in nodes:
			if is_instance_valid(n) and n is AnimatedSprite2D and n.is_processing_internal():
				spr.append(n)
				n.set_process_internal(false)
		var no_spr: float = await _window_ms(120)
		for n in spr:
			if is_instance_valid(n): n.set_process_internal(true)
		print("  process window avg %.2f ms;  with %d AnimatedSprite2D internal process off %.2f ms" % [base, spr.size(), no_spr])
		# ablations: every top-level CanvasItem under the host hidden, then the host's subtree paused (process off)
		var hid: Array = []
		for n in nodes:
			if is_instance_valid(n) and n is CanvasItem and n.visible and not (n.get_parent() is CanvasItem):
				hid.append(n)
				n.visible = false
		var hidden_ms: float = await _window_ms(120)
		for n in hid:
			if is_instance_valid(n): n.visible = true
		host.process_mode = Node.PROCESS_MODE_DISABLED
		var paused_ms: float = await _window_ms(120)
		host.process_mode = Node.PROCESS_MODE_INHERIT
		var empty_ms := 0.0
		print("  stage hidden (%d roots) %.2f ms;  stage paused %.2f ms" % [hid.size(), hidden_ms, paused_ms])
		# bisect: pause each child (3 levels down the most expensive one) and report the saving
		var cur: Node = host
		for depth in 4:
			var best: Node = null
			var best_save := 0.0
			var full: float = await _window_ms(60)
			var kids := cur.get_children()
			for c in kids:
				if not is_instance_valid(c) or c.get_child_count() == 0 and not c.is_processing() and not c.is_physics_processing():
					continue
				c.process_mode = Node.PROCESS_MODE_DISABLED
				var ms: float = await _window_ms(40)
				if is_instance_valid(c): c.process_mode = Node.PROCESS_MODE_INHERIT
				var save := full - ms
				if save > 0.15:
					print("    %s/%s (%s, %d kids): -%.2f ms" % [cur.name, c.name, c.get_class(), c.get_child_count(), save])
				if save > best_save:
					best_save = save
					best = c
			if best == null:
				break
			cur = best
		host.queue_free()
		await process_frame
	quit()
