# Headless test: godot --headless --path godot --script res://tests/enemies/ghost_exe_test.gd   (docs/enemies/sf_bor.md)
# Pivot placement (24, 22), direction x speed movement, 150 px pull-back, death effects that free themselves.
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	SePlayer.enabled = false
	var target := Node2D.new()
	target.position = Vector2(5000, 100)
	root.add_child(target)
	var g := EnemyGhost.new()
	g.position = Vector2(100, 100)
	root.add_child(g)
	g.setup("res://assets/enemies/sf_bor", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/sf_bor/enemy.json")), target)
	await physics_frame
	await physics_frame
	_check("art hangs from the pivot (24, 22)", g.origin_shift == Vector2(-24, -22))
	_check("render layer 5 (part vt+0xb0(5)): in front of the players", g.z_index == DrawOrder.FRONT, str(g.z_index))
	_check("faded: +-5 box around the position", g.boxes().size() == 1 and g.boxes()[0] == Rect2(95, 95, 10, 10), str(g.boxes()))
	for i in 270: await physics_frame
	var b: Rect2 = g.boxes()[0]
	var bx := -6.0 if g.facing == g.art_dir else -8.0   # mirrored about the pivot when facing right
	_check("opaque: body box 14 x 14 at (-6, -8) from the pivot (mirrored by facing)", b.size == Vector2(14, 14) and is_equal_approx(b.position.x, g.position.x + bx) and is_equal_approx(b.position.y, g.position.y - 8.0), str(b, g.facing))
	_check("state 1 faces along the velocity (0x82242960, last 10th count)", g.facing == (-1 if g.vel.x <= 0.0 else 1) or int(g.counter) % 10 != 0, str(g.facing, g.vel))
	var v0 := g.vel
	g.vel = Vector2(5, 0); g._face_vel(); var r1 := g.facing
	g.vel = Vector2(0, 5); g._face_vel(); var r2 := g.facing
	g.vel = Vector2.ZERO; g.facing = 1; g._face_vel(); var r3 := g.facing
	_check("0x82242960: vx > 0 right, vx <= 0 left, zero velocity keeps", r1 == 1 and r2 == -1 and r3 == 1)
	g._face_point(g.position + Vector2(-3, 40)); var p1 := g.facing
	g._face_point(g.position + Vector2(0, 40)); var p2 := g.facing
	_check("0x82242a88: left of it faces left, straight below keeps", p1 == -1 and p2 == -1)
	g.vel = v0
	_check("velocity = direction x speed (about s)", g.vel.length() > 17.0 and g.vel.length() < 23.0, str(g.vel.length()))
	_check("dir stays a unit vector", is_equal_approx(g.dir.length(), 1.0))
	target.position = g.position + Vector2(10, 0)
	for i in 60: await physics_frame
	_check("chase faces the target point (0x82242a88 every 50th count)", g.facing == 1, str(g.facing))
	_check("chase, speed up to 2 s near the player", g.state == EnemyGhost.S_CHASE and g.vel.length() > 30.0 and g.vel.length() <= 40.01, str(g.vel.length()))
	g.kill()
	for i in 3: await physics_frame
	var fx := func() -> int:
		return root.get_children().filter(func(c): return c is FxSprite or c is FxBlob or c is FxBurst).size()
	_check("death: effects exist (anim 5 flame + emitter)", fx.call() >= 2, str(fx.call()))
	_check("ghost hidden, removed", g.removed and not g.visible)
	for i in 600: await physics_frame
	_check("all effects freed after 10 s", fx.call() == 0, str(fx.call()))
	print("DONE fails=", fails)
	quit(1 if fails else 0)
