# Debug probe (headless): the organ drips' entries after 400 ticks.
extends SceneTree
func _init() -> void:
	var target := Node2D.new()
	target.position = Vector2(3800, 300)
	root.add_child(target)
	var e := EnemyGergoth.new()
	e.position = Vector2(3300, 300)
	e.is_solid = func(p: Vector2) -> bool: return p.y >= 300.0
	root.add_child(e)
	e.setup("res://assets/enemies/boss_fafni_00", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/boss_fafni_00/enemy.json")), target)
	e.set_physics_process(false)
	e.jp.set_physics_process(false)
	for i in 402:
		e._physics_process(1.0 / 60.0)
		e.jp._physics_process(1.0 / 60.0)
	for en in e.drips._st:
		print("s ", en.s, " on ", en.on, " pos ", en.pos, " splash ", en.splash, " v ", en.v)
	print("gergoth y ", e.position.y)
	quit()
