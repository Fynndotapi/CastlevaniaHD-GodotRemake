# Headless test: godot --headless --path godot --script res://tests/stage/moving_collider_test.gd
# WA-AL09i: StageMover.moving_flag (kind word bit 29) + StageHit.moving_collider_at (all four edges inclusive) + the Daybreak unit ending on it.
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	var hit := StageHit.new()
	var mf := GimmickMoveFloor.new()
	var tf := GimmickTurnFloor.new()
	var pend := GimmickPendulum.new()
	var pan := GimmickBalance.Pan.new()
	_check("moveFloor / pendulum / balance pan carry the flag", mf.moving_flag and pend.moving_flag and pan.moving_flag)
	_check("turnFloor, elevator, push box do not", not tf.moving_flag and not GimmickElevator.new().moving_flag and not GimmickPushBox.new().moving_flag)
	mf.position = Vector2(100, 200)
	mf.w = 32.0
	mf.h = 16.0
	tf.position = Vector2(300, 200)
	tf.w = 32.0
	tf.h = 16.0
	hit.movers = [mf, tf]
	_check("on the moveFloor: true", hit.moving_collider_at(100, 205))
	_check("right / bottom edges are inclusive (x1, y1)", hit.moving_collider_at(116, 216) and hit.moving_collider_at(84, 200))
	_check("one px outside: false", not hit.moving_collider_at(117, 205) and not hit.moving_collider_at(100, 217))
	_check("on the turnFloor: false", not hit.moving_collider_at(300, 205))
	mf.enabled = false
	_check("a disabled mover is skipped", not hit.moving_collider_at(100, 205))
	mf.enabled = true
	var u := DaybreakSoldier.new()
	u.setup_unit(1, Vector2(100, 205), 2, 0, Callable())
	u.terrain = hit
	root.add_child(u)
	u._update(1.0 / 60.0)
	_check("a unit with the feet on a moving floor ends (0.5 s fade)", u.fading)
	var u2 := DaybreakSoldier.new()
	u2.setup_unit(1, Vector2(300, 205), 2, 0, Callable())
	u2.terrain = hit
	root.add_child(u2)
	u2._update(1.0 / 60.0)
	_check("a unit on a turnFloor does not", not u2.fading)
	print("FAILS ", fails)
	quit(1 if fails > 0 else 0)
