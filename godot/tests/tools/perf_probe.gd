# Debug probe (not headless): godot --path godot --script res://tests/tools/perf_probe.gd -- <char id> <seconds>
# Loads main.tscn, logs fps / frame times / node + object counts once a second.
extends SceneTree
var main: Node
var t := 0.0
var next := 1.0
var dur := 20.0
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		SaveData.sel_char = int(a[0])
	if a.size() > 1:
		dur = float(a[1])
	main = load("res://main/main.tscn").instantiate()
	root.add_child(main)
func _process(d: float) -> bool:
	t += d
	if t >= next:
		next += 1.0
		print("PERF t=%d fps=%d proc=%.1fms phys=%.1fms nodes=%d objs=%d orphans=%d draws=%d mem=%dMB" % [int(t), Performance.get_monitor(Performance.TIME_FPS), Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), int(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0)])
	return t > dur
