# Headless test: godot --headless --path godot --script res://tests/enemies/stage_enemies_test.gd
# Smoke test: stage00_00 set.dat enemies are instantiated with the real hit map and run 5 s without script errors.
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	var hit := StageHit.load_bin("res://assets/stage00/stage00_00_hit.bin")
	var p := Node2D.new()
	p.position = Vector2(400, 400)
	root.add_child(p)
	var so := StageObjects.new()
	root.add_child(so)
	so.setup(hit, "00_00", [p])
	var count := {}
	for e in so.static_enemies:
		var n: String = e.asset_dir.get_file()
		count[n] = count.get(n, 0) + 1
	print("instantiated: ", count, " skipped: ", so.skipped)
	_check("fleaman placed (13)", count.get("nirus", 0) == 13, str(count.get("nirus", 0)))
	_check("merman placed (6)", count.get("fm68", 0) == 6, str(count.get("fm68", 0)))
	_check("bone pillar skulls (2*1 + 7*2 = 16)", count.get("honeb", 0) == 16, str(count.get("honeb", 0)))
	for i in 300: await physics_frame
	var bad := 0
	for e in so.static_enemies:
		if not e.removed and (is_nan(e.position.x) or absf(e.position.y) > 100000.0):
			bad += 1
	_check("all enemies keep finite positions", bad == 0, str(bad))
	print("DONE fails=", fails)
	quit(1 if fails else 0)
