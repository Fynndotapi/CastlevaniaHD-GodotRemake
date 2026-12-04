# Headless test: godot --headless --path godot --script res://tests/gimmicks/chest_stand_test.gd
# Regression: the open prompt/RT open must work for a player standing on the floor (feet y == chest y), not only while jumping.
extends SceneTree
var th := TestHarness.new(self)


func _init() -> void:
	GameInput.setup()
	var s := GDScript.new()
	s.source_code = "extends Node2D\nvar gold := 0\nvar mp := 0.0\nvar max_mp := 100.0\nvar mp_recovery := 0.0\nvar inventory := []\nfunc body_rect() -> Rect2:\n\treturn Rect2(position + Vector2(-4, -40), Vector2(8, 39))\n"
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
	th.check("prompt shows when standing", c.prompt.visible)
	p.position = c.position + Vector2(10, -10)       # jumping: body centre (feet - 20.5) still in the area
	await physics_frame
	th.check("prompt shows when airborne", c.prompt.visible)
	p.position = c.position + Vector2(10, -12)       # body centre above floor - 32, body box still overlapping
	await physics_frame
	th.check("no prompt with the body centre above the area", not c.prompt.visible)
	p.position = c.position + Vector2(10, 20)        # feet below the floor line, centre inside
	await physics_frame
	th.check("prompt with feet below, body centre inside", c.prompt.visible)
	p.position = c.position + Vector2(27, 0)         # body box overlaps, centre is past x + 26
	await physics_frame
	th.check("no prompt with the body centre past the side", not c.prompt.visible)
	th.check("try_open works when standing", c.try_open(_at(p, c.position + Vector2(-26, 0))))
	th.finish()

func _at(p: Node2D, pos: Vector2) -> Node2D:
	p.position = pos
	return p
