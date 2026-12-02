# Headless test: skull break puff and death leave nothing behind (docs/enemies/succ.md steps 7, 8, 11).
extends SceneTree
var th := TestHarness.new(self)

func _init() -> void:
	SePlayer.enabled = false
	var target := Node2D.new()
	target.position = Vector2(5000, 300)
	root.add_child(target)
	var y := EnemyYorick.new()
	y.position = Vector2(400, 300)
	y.facing = 1
	y.is_solid = func(q: Vector2) -> bool: return q.y >= 300.0
	y.on_ground = func() -> bool: return y.position.y >= 300.0
	y.spawn_shot = func(s) -> void: root.add_child(s)
	root.add_child(y)
	y.setup("res://assets/enemies/succ", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/succ/enemy.json")), target)
	for i in 30:
		await physics_frame
		y.position.y = 300.0
	var sk := y.skull
	sk.destroy()
	await physics_frame
	var n_fx := root.get_children().filter(func(c): return c is FxBurst or c is FxBlob).size()
	th.check("break puff emitter started", n_fx > 0, str(n_fx))
	for i in 60:
		await physics_frame
		y.position.y = 300.0
	th.check("puff freed itself", root.get_children().filter(func(c): return c is FxBurst or c is FxBlob).size() == 0)
	th.check("headless after the break", y.state == EnemyYorick.S_HEADLESS)
	y.kill()
	for i in 400:
		await physics_frame
	var left := root.get_children().filter(func(c): return c != target and c != y)
	th.check("nothing left 5 s after death", left.size() == 0, str(left.map(func(c): return c.get_class())))
	th.check("body removed", y.removed or y.is_queued_for_deletion() or not y.visible)
	th.finish()
