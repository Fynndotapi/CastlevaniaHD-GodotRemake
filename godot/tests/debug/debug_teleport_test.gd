# Headless test: godot --headless --path godot --script res://tests/debug/debug_teleport_test.gd
# Debug teleport (docs/DEBUG_MODE.md): points of interest of stage 00_00 (boss Gergoth, boss doors, chests) and the teleport itself.
extends SceneTree
var fails := 0

func _eq(name: String, got, want) -> void:
	if got != want:
		fails += 1
		print("FAIL ", name, ": got ", got, " want ", want)

func _init() -> void:
	var hit := StageHit.load_bin("res://assets/stage00/stage00_00_hit.bin")
	var p := Player.new()
	root.add_child(p)
	var so := StageObjects.new()
	root.add_child(so)
	so.setup(hit, "00_00", [p])
	await physics_frame
	var d := DebugTeleport.create(hit, so, p)
	root.add_child(d)
	d.collect()
	var names: Array = d.points.map(func(x): return x.name)
	_eq("has the stage start", names[0], "Stage start")
	_eq("has the boss", names.any(func(n): return n.begins_with("Boss: ")), true)
	_eq("has boss doors", names.any(func(n): return n.begins_with("Boss door")), true)
	_eq("has chests", names.any(func(n): return n.begins_with("Chest")), true)
	d.goto_point(1)
	_eq("goto_point moves the player", p.position != Vector2.ZERO, true)
	var after := p.position
	d.goto_point(-1 + d.points.size())   # wraps
	_eq("indexes wrap", d.index, d.points.size() - 1)
	d.teleport(Vector2(3356, 300), false)
	_eq("exact teleport (no snap)", p.position, Vector2(3356, 300))
	_eq("sub-pixel feet follow", [p.fx, p.fy], [3356.0, 300.0])
	d.teleport(Vector2(3356, 300))
	_eq("snapped teleport lands on the floor (y 368)", p.position.y, 368.0)
	print("debug_teleport_test: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(fails)
