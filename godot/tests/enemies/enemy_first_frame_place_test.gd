# Headless test: godot --headless --path godot --script res://tests/enemies/enemy_first_frame_place_test.gd   (docs/roadmap/M4/CROSSCHECK_LVL2.md)
# Enemies whose first anim is a000 (the SpriteFrames' current animation at setup) got no animation_changed signal, so their first
# frame kept the sprite at (0, 0): the art hung below the feet until the frame changed (Moldy Corpse idled ~43 px in the floor).
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	SePlayer.enabled = false
	var t := Node2D.new()
	t.position = Vector2(9000, 0)
	root.add_child(t)
	for pair in [["moldy_corpse/enemy_moldy_corpse.gd", "matan0"], ["frozen_shade/enemy_frozen_shade.gd", "oferia"], ["aliorumnas/enemy_aliorumnas.gd", "maze"], ["yorick/enemy_yorick.gd", "succ"]]:
		var e = load("res://enemies/" + pair[0]).new()
		e.position = Vector2(100, 300)
		e.is_solid = func(q: Vector2) -> bool: return q.y >= 300.0
		root.add_child(e)
		e.setup("res://assets/enemies/" + pair[1], JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/%s/enemy.json" % pair[1])), t)
		await physics_frame
		await physics_frame
		var o: Vector2 = e.sf.get_meta("offsets")[e.spr.animation][e.spr.frame]
		_check(pair[1] + ": first frame placed at its OPD offset (feet on the position)", e.spr.position.y == o.y + e.origin_shift.y and e.spr.position != Vector2.ZERO, "%s %s %s" % [e.spr.animation, e.spr.position, o + e.origin_shift])
		e.queue_free()
	print("DONE fails=", fails)
	quit(1 if fails > 0 else 0)
