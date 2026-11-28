# Headless: godot --headless --path godot --script res://tests/enemies/white_dragon_detach_test.gd
# Regression (V 2026-11-02): after an attack the head must stay at the neck's tip (distance head <-> node 17 stays chain-like).
extends SceneTree
var fails := 0

func _run(facing: int) -> float:
	var target := Node2D.new()
	target.position = Vector2(500 + facing * 200, 260)
	root.add_child(target)
	var d := EnemyWhiteDragon.new()
	d.position = Vector2(500, 200)
	d.facing = facing
	d.is_solid = func(p: Vector2) -> bool: return p.x < 480.0 if facing > 0 else p.x > 520.0
	d.spawn_shot = func(s) -> void: root.add_child(s)
	root.add_child(d)
	d.setup("res://assets/enemies/wdrag", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/wdrag/enemy.json")), target)
	await physics_frame
	await physics_frame
	var worst := 0.0
	var worst_f := 0
	for f in 2400:
		await physics_frame
		var gap := d.head_world().distance_to(d.world(17))
		if gap > worst:
			worst = gap
			worst_f = f
	print("facing ", facing, " worst head-node17 gap ", worst, " at frame ", worst_f)
	d.queue_free()
	target.queue_free()
	return worst

func _init() -> void:
	SePlayer.enabled = false
	for fc in [1, -1]:
		var w: float = await _run(fc)
		if w > 40.0:
			fails += 1
			print("FAIL head detached from the neck, gap ", w, " facing ", fc)
	print("PASS" if fails == 0 else "FAILS ", fails)
	quit(fails)
