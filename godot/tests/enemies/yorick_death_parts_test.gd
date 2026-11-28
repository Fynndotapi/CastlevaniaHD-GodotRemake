# Yorick death parts (docs/enemies/succ.md "Death parts"): five parts of OPD frame 20, flung by OnDeath, gravity = fall time x 9.8 per update,
# bounce V x (+-0.3, -0.3) on the floor, alpha -2 per update, enemy removed at 0, nothing left behind.
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	SePlayer.enabled = false
	var target := Node2D.new()
	target.position = Vector2(300, 300)
	root.add_child(target)
	var y := EnemyYorick.new()
	y.position = Vector2(400, 300)
	y.facing = 1
	y.is_solid = func(q: Vector2) -> bool: return q.y >= 300.0
	y.on_ground = func() -> bool: return y.position.y >= 300.0
	y.spawn_shot = func(s) -> void: root.add_child(s)
	root.add_child(y)
	y.setup("res://assets/enemies/succ", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/succ/enemy.json")), target)
	for i in 10:
		await physics_frame
		y.position.y = 300.0
	y.receive_hit(200.0)
	y.kill()
	var d := y.death
	_check("death parts made", d != null and d.pieces.size() == 5)
	_check("body hidden", not y.spr.visible)
	_check("parts start at the object point, thrown away from the player", d.p[0] == Vector2.ZERO and d.v[0].x > 0.0 and d.v[4].x > 0.0, str(d.v[0]))
	var vmax := 0.0
	var bounced := false
	var prev_vy: float = d.v[0].y
	for i in 90:
		await physics_frame
		y.position.y = 300.0
		if d != null and is_instance_valid(d):
			for j in 5:
				vmax = maxf(vmax, d.v[j].length())
			if prev_vy > 5.0 and d.v[0].y < 0.0:
				bounced = true
			prev_vy = d.v[0].y
	_check("parts moved and fell", vmax > 0.0 and d.ang[0] > 0.0, "angle " + str(d.ang[0]))
	_check("a part bounced off the floor (vy x -0.3)", bounced)
	for i in 400:
		await physics_frame
		y.position.y = 300.0
	var left := root.get_children().filter(func(c): return c != target and c != y)
	_check("nothing left 5 s after death", left.size() == 0, str(left.map(func(c): return c.get_class())))
	_check("enemy removed after the fade", y.removed or not y.visible)
	print("FAILS ", fails)
	quit(1 if fails > 0 else 0)
