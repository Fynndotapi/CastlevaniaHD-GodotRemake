# Per-class cost of one _physics_process call (manual timing; not headless). godot --path godot --script res://tests/tools/perf_names.gd
extends SceneTree
var main: Node
var f := 0
func _init() -> void:
	main = load("res://main/main.tscn").instantiate()
	root.add_child(main)
func _process(_d: float) -> bool:
	f += 1
	if f == 90:
		var so: Node
		for c in main.get_children():
			if c.get_script() != null and c.get_script().resource_path.ends_with("stage_objects.gd"):
				so = c
		var by := {}
		for c in so.get_children():
			var s: Script = c.get_script()
			var k: String = s.resource_path.get_file() if s != null else c.get_class()
			if not by.has(k): by[k] = []
			by[k].append(c)
		var rows := []
		for k in by:
			var t0 := Time.get_ticks_usec()
			var calls := 0
			for rep in 20:
				for c in by[k]:
					if c.has_method("_physics_process"):
						c._physics_process(1.0 / 60.0)
						calls += 1
			var us := float(Time.get_ticks_usec() - t0)
			if calls > 0:
				rows.append([us / float(calls), k, by[k].size(), us / 20.0])
		rows.sort_custom(func(a, b): return a[3] > b[3])
		for r in rows.slice(0, 14):
			print("COST %-34s n=%-3d per call %.0f us  class total per frame %.0f us" % [r[1], r[2], r[0], r[3]])
		return true
	return false
