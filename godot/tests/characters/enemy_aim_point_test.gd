# Headless test: godot --headless --path godot --script res://tests/characters/enemy_aim_point_test.gd
# The enemy aim point (+0xf37c) shared by Charlotte Energy Flow (EF-T1) and the Alucard spirit (AL-T1): x = enemy x, y = enemy y + mid-y of box 0; own aim_point() wins.
extends SceneTree
var fails := 0

class Fake extends Node2D:
	var boxes: Array = []
	func hurt_boxes() -> Array:
		return boxes

class Own extends Fake:
	func aim_point() -> Vector2:
		return Vector2(7, 9)

func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		fails += 1

func _init() -> void:
	var e := Fake.new()
	root.add_child(e)
	e.global_position = Vector2(100, 200)
	e.boxes = [Rect2(60, 120, 100, 40)]   # centre (110, 140): x must stay the enemy x
	_check("x = enemy x, y = mid of box 0", EnemyAimPoint.of(e) == Vector2(100, 140))
	_check("Alucard spirit uses it", AlucardSpirit._aim_point(e) == Vector2(100, 140))
	_check("Charlotte Energy Flow uses it", CharlotteEnergyFlow.centre_of(e) == Vector2(100, 140))
	e.boxes = []
	_check("no box: the enemy position", EnemyAimPoint.of(e) == Vector2(100, 200))
	var o := Own.new()
	root.add_child(o)
	o.boxes = [Rect2(0, 0, 10, 10)]
	_check("own aim_point wins", EnemyAimPoint.of(o) == Vector2(7, 9))
	print("enemy_aim_point_test: %d failure(s)" % fails)
	quit(1 if fails > 0 else 0)
