# Debug probe: which top-level nodes cost physics/process time (disables each in turn). godot --path godot --script res://tests/tools/perf_probe2.gd -- <char id>
extends SceneTree
var main: Node
var frames := 0
var cands: Array = []
var idx := -1
var acc_p := 0.0
var acc_f := 0.0
var n := 0
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		SaveData.sel_char = int(a[0])
	main = load("res://main/main.tscn").instantiate()
	root.add_child(main)
func _collect(node: Node, depth: int) -> void:
	for c in node.get_children():
		cands.append(c)
		if depth < 1 and (c is StageObjects or c.name == "StageObjects"):
			_collect(c, depth + 1)
func _process(d: float) -> bool:
	frames += 1
	if frames == 120:
		_collect(main, 0)
		print("PERF2 candidates ", cands.size())
	if frames > 120:
		acc_p += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
		acc_f += Performance.get_monitor(Performance.TIME_PROCESS)
		n += 1
		if n >= 90:
			var nm := "baseline" if idx < 0 else "%s (%s)" % [cands[idx].name, cands[idx].get_class()]
			print("PERF2 %-40s phys=%.2fms proc=%.2fms" % [nm, acc_p / n * 1000.0, acc_f / n * 1000.0])
			if idx >= 0 and is_instance_valid(cands[idx]):
				cands[idx].process_mode = Node.PROCESS_MODE_INHERIT
			idx += 1
			acc_p = 0.0; acc_f = 0.0; n = 0
			if idx >= cands.size():
				return true
			cands[idx].process_mode = Node.PROCESS_MODE_DISABLED
	return false
