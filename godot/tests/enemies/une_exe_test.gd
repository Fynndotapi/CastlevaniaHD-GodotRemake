# Headless test: godot --headless --path godot --script res://tests/enemies/une_exe_test.gd   (docs/enemies/sf_une.md checklist 2026-11-02)
# Wake box on the target point (body middle) with int truncation, line probe from the part point to the target point, never mirrored, frame pivot placement,
# death: anim paused, (c, c, c, c) fade on the whole body, debris / puff at the object position, everything frees itself.
extends SceneTree
var fails := 0

const STUB := """extends Node2D
func target_point() -> Vector2: return position + Vector2(0, -20.5)
"""

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _fx() -> Array:
	return root.get_children().filter(func(c): return c is FxBurst or c is FxBlob or c is FxSprite)

func _make(target: Node2D, at: Vector2, facing := 1) -> EnemyUne:
	var u := EnemyUne.new()
	u.position = at
	u.facing = facing
	u.is_solid = func(q: Vector2) -> bool: return q.y >= at.y + 2.0
	root.add_child(u)
	u.setup("res://assets/enemies/sf_une", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/sf_une/enemy.json")), target)
	return u

func _init() -> void:
	SePlayer.enabled = false
	var gs := GDScript.new()
	gs.source_code = STUB
	gs.reload()
	var t: Node2D = gs.new()
	t.position = Vector2(2000, 300)
	root.add_child(t)
	var u := _make(t, Vector2(400, 300), 1)
	for i in 5: await physics_frame
	_check("set.dat flip never mirrors her", u.facing == u.art_dir and not u.spr.flip_h, str(u.facing))
	# wake box: the TARGET POINT (feet - 20.5) within int |dx| < 128, int |dy| < 64 of the position
	t.position = Vector2(400 + 127.9, 300 + 20.5)   # point (527.9, 300): dx int 127: inside
	_check("dx 127.9 inside", u._sees_target())
	t.position = Vector2(400 + 128.1, 300 + 20.5)
	_check("dx 128.1: int 128 is outside", not u._sees_target())
	t.position = Vector2(400, 300 + 20.5 + 63.9)   # point y = 363.9: dy int 63 inside
	_check("dy 63.9 inside", u._sees_target())
	t.position = Vector2(400, 300 + 20.5 + 64.1)
	_check("dy 64.1 outside", not u._sees_target())
	t.position = Vector2(400, 300 + 20.5 - 63.9)   # 63.9 above
	_check("dy -63.9 inside", u._sees_target())
	# the feet 20 px below the part point count as dy 0 (body middle = feet - 20.5)
	t.position = Vector2(400, 300 + 20.5 + 63.0)
	_check("feet 83.5 px below the position: body middle 63 below, inside", u._sees_target())
	# line probe from the part point (position) to the target point; rooms differ
	u.room_at = func(p: Vector2) -> int: return 0 if p.x < 450.0 else 1
	var hitmap := StageHit.new()
	t.position = Vector2(500, 300 + 20.5)
	u.hit = null
	u.is_solid = func(q: Vector2) -> bool: return absf(q.x - 450.0) < 3.0 and q.y < 310.0
	_check("other room, a wall on the line: stays hidden", not u._sees_target())
	u.is_solid = func(q: Vector2) -> bool: return false
	_check("other room, clear line: wakes", u._sees_target())
	# placement: canvas pivot (63, 63) on the position
	var off: Vector2 = u.sf.get_meta("offsets")[&"f000"][0]
	_check("frame 0 image at (59 - 63, 57 - 63) from the position", off + u.origin_shift == Vector2(-4, -6), str(off) + " " + str(u.origin_shift))
	# death: anim paused, (c, c, c, c), emitters at the position
	t.position = Vector2(2000, 300)
	u.is_solid = func(q: Vector2) -> bool: return q.y >= 302.0
	u.woken = true
	for i in 90: await physics_frame
	_check("biting", u.state == EnemyUne.S_BITE)
	u.receive_hit(9999.0)
	_check("death state", u.state == EnemyUne.S_DEAD)
	_check("body anim paused on death (+0x4c = 0)", u.spr.speed_scale == 0.0)
	var fr: int = u.spr.frame
	for i in 15: await physics_frame
	_check("anim stays on its frame", u.spr.frame == fr)
	_check("fade: all four channels equal", is_equal_approx(u.modulate.r, u.modulate.a) and u.modulate.a < 1.0 and u.modulate.g == u.modulate.b, str(u.modulate))
	var burst := root.get_children().filter(func(c): return c is FxBurst)
	_check("two emitters; debris at (x, y + 8), puff at (x, y - 8)", burst.size() == 2, str(burst.size()))
	if burst.size() == 2:
		var ys := [burst[0].position.y, burst[1].position.y]
		ys.sort()
		_check("emitter positions from the object position", is_equal_approx(ys[0], 292.0) and is_equal_approx(ys[1], 308.0) and is_equal_approx(burst[0].position.x, 400.0), str(ys))
	for i in 30: await physics_frame
	_check("hidden after 0.5 s", u.removed and not u.visible)
	u.queue_free()
	for i in 360: await physics_frame
	_check("effects free themselves", _fx().is_empty(), str(_fx().size()))
	print("DONE fails=", fails)
	quit(1 if fails else 0)
