# Headless test: godot --headless --path godot --script res://tests/gimmicks/chest_stand_test.gd
# Regression: the open prompt/RT open must work for a player standing on the floor (feet y == chest y), not only while jumping.
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	GameInput.setup()
	var s := GDScript.new()
	s.source_code = "extends Node2D\nvar gold := 0\nvar mp := 0.0\nvar max_mp := 100.0\nvar mp_recovery := 0.0\nvar inventory := []\n"
	s.reload()
	var p: Node2D = s.new()
	root.add_child(p)
	var so := StageObjects.new()
	so.data = StageObjects.load_data("00_00")
	so.players = [p]
	root.add_child(so)
	var c: GimmickChest
	for o in so.data.get("objects", []):
		if o.name == "treasureBox" and int(o.mode) == 0:
			c = GimmickChest.add_to(so, o)
			break
	await physics_frame
	p.position = c.position + Vector2(10, 0)         # standing: feet exactly on the chest's floor line
	await physics_frame
	_check("prompt shows when standing", c.prompt.visible)
	p.position = c.position + Vector2(10, -20)       # jumping
	await physics_frame
	_check("prompt shows when airborne", c.prompt.visible)
	p.position = c.position + Vector2(10, 1)         # below the floor line
	await physics_frame
	_check("no prompt below the floor", not c.prompt.visible)
	_check("try_open works when standing", c.try_open(_at(p, c.position + Vector2(-26, 0))))
	print("DONE fails=", fails)
	quit(1 if fails else 0)

func _at(p: Node2D, pos: Vector2) -> Node2D:
	p.position = pos
	return p
