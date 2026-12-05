# Headless test: overlays the exe draws at "joint depth - 0.001" (demon wings, Final Guard afterimage, Dullahan head flame)
# sit behind every body joint (JntPlayer.min_draw_z). godot --headless --path godot --script res://tests/enemies/joint_overlay_depth_test.gd
extends SceneTree
var th := TestHarness.new(self)

func _add(e: EnemyBase, dir: String, target: Node2D = null) -> void:
	if target == null:
		e.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(e)
	e.setup("res://assets/enemies/" + dir, JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/%s/enemy.json" % dir)), target)

func _lowest_joint(jp: JntPlayer) -> int:
	var lo := 1 << 30
	for s in jp.sprites:
		if s.has_meta("drawn"):
			lo = mini(lo, DrawOrder.effective_z(s))
	return lo

func _behind(name: String, overlay_z: int, jp: JntPlayer) -> void:
	th.check("%s behind every joint (%d < %d)" % [name, overlay_z, _lowest_joint(jp)], overlay_z < _lowest_joint(jp))
	th.check("%s still above the stage/gimmick bands" % name, overlay_z > DrawOrder.GIMMICK)

func _clear() -> void:   # free the enemies and let them go before the next body is built (mixed teardown crashed the headless exit)
	for c in root.get_children():
		if c is EnemyBase or c is FxSprite:
			c.queue_free()
	for i in 3:
		await physics_frame

func _init() -> void:
	var tg := Node2D.new()
	root.add_child(tg)
	for pair in [[EnemyFireDemon.new(), "frdm00"], [EnemyThunderDemon.new(), "thdm00"], [EnemySeaDemon.new(), "sedm00"]]:
		_add(pair[0], pair[1])
		_behind("%s wings" % pair[1], DrawOrder.effective_z(pair[0].spr), pair[0].jp)
	var fg := EnemyFinalGuard.new()
	_add(fg, "final00")
	_behind("Final Guard afterimage", DrawOrder.effective_z(fg.trail), fg.jp)
	await _clear()
	var d := EnemyDullahan.new()
	_add(d, "dula00", tg)
	var before := root.get_child_count()
	d._flame(Vector2.ZERO, 1.0, Vector2.ZERO)
	var f: Node = root.get_child(root.get_child_count() - 1) if root.get_child_count() > before else null
	th.check("Dullahan flame spawned", f != null)
	if f != null:
		_behind("Dullahan head flame", DrawOrder.effective_z(f), d.jp)
	await _clear()
	th.finish()
