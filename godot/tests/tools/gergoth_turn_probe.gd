# Debug probe (headless): facing before / after the turn in both directions.
extends SceneTree
func _init() -> void:
	var target := Node2D.new()
	target.position = Vector2(3800, 300)
	root.add_child(target)
	for f in [1, -1]:
		var e := EnemyGergoth.new()
		e.position = Vector2(3300, 300)
		e.is_solid = func(p: Vector2) -> bool: return p.y >= 300.0
		root.add_child(e)
		e.setup("res://assets/enemies/boss_fafni_00", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/boss_fafni_00/enemy.json")), target)
		e.set_physics_process(false)
		e.jp.set_physics_process(false)
		e._physics_process(1.0 / 60.0)
		e.facing = f
		e._place_sprite()
		e._enter(EnemyGergoth.S_TURN)
		for i in 150:
			e._physics_process(1.0 / 60.0)
			e.jp._physics_process(1.0 / 60.0)
		var sp: Sprite2D = e.jp.sprites[5]
		print("sprite5 flip_h ", sp.flip_h, " pos ", sp.position, " vis ", sp.visible, " jpvis ", e.jp.visible)
		print("start facing ", f, " -> ", e.facing, " state ", e.state, " flip ", e.jp.flip)
	quit()
