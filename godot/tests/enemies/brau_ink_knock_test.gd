# Headless test: godot --headless --path godot --script res://tests/enemies/brau_ink_knock_test.gd   (docs/enemies/brau.md fix list INK5, built 2026-11-13)
# The ink's hit callback 0x824a36d8: velocity = hit direction x the attacker's +0x18 (the attack's knock speed, int, no clamp); an attack with 0 leaves it at 0.
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	SePlayer.enabled = false
	var mk := func(pos: Vector2) -> BraunerInk:
		var b := BraunerInk.new()
		b.position = pos
		b.heading = Vector2.UP
		b.is_solid = func(p: Vector2) -> bool: return p.y >= 595.0
		root.add_child(b)
		return b
	var a: BraunerInk = mk.call(Vector2(3500, 450))
	await physics_frame
	await physics_frame
	HitCheck.mark_attack(a, Vector2(3400, 450), 300.0)
	a.take_player_hit(1.0, 0, Vector2(0, 0))
	_check("swing with knock speed 300 sends the ink at 300 px/s away from the attacker", a.state == 2 and absf(a.vel.length() - 300.0) < 0.01 and a.vel.x > 0.0, str(a.vel))
	var b: BraunerInk = mk.call(Vector2(3500, 450))
	await physics_frame
	await physics_frame
	HitCheck.mark_attack(b, Vector2(3400, 450), 0.0)
	b.take_player_hit(1.0, 0, Vector2(0, 0))
	_check("an attack with 0 knock speed leaves it at 0", b.state == 2 and b.vel.length() < 0.01, str(b.vel))
	var c: BraunerInk = mk.call(Vector2(3500, 450))
	await physics_frame
	await physics_frame
	HitCheck.mark_attack(c, Vector2(3500, 500), 777.9)
	c.take_player_hit(1.0, 0, Vector2(0, 0))
	_check("the knock speed is an int with no clamp (777.9 -> 777, straight up)", absf(c.vel.length() - 777.0) < 0.01 and c.vel.y < 0.0, str(c.vel))
	print("fails=", fails)
	quit(fails)
