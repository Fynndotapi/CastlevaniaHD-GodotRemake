# Headless test: godot --headless --path godot --script res://tests/gimmicks/rt_chest_test.gd   (docs/roadmap/M1/37)
# RT (JOY_AXIS_TRIGGER_RIGHT, Confirm action per CONTROLS.md) opens a treasureBox through the real input path.
extends SceneTree
var th := TestHarness.new(self)


func _trigger(axis: int, value: float) -> InputEventJoypadMotion:
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = value
	return ev

func _init() -> void:
	GameInput.setup()
	th.check("RT event is the interact action", InputMap.event_is_action(_trigger(JOY_AXIS_TRIGGER_RIGHT, 1.0), "interact"))
	th.check("LT event is not interact", not InputMap.event_is_action(_trigger(JOY_AXIS_TRIGGER_LEFT, 1.0), "interact"))
	await _run()
	th.finish()

# Pull RT fully, wait until the engine reports the action pressed, then release and wait for it to let go.
func _rt(value: float, want_pressed: bool) -> void:
	Input.parse_input_event(_trigger(JOY_AXIS_TRIGGER_RIGHT, value))
	for i in 10:
		await physics_frame
		if Input.is_action_pressed("interact") == want_pressed:
			return

func _press() -> void:
	await _rt(1.0, true)
	await _rt(0.0, false)

# Stub with the player fields that Pickup.apply reads (gold, mp, inventory).
func _stub_player() -> Node2D:
	var s := GDScript.new()
	s.source_code = "extends Node2D\nvar gold := 0\nvar mp := 0.0\nvar max_mp := 100.0\nvar mp_recovery := 0.0\nvar inventory := []\n"
	s.reload()
	return s.new()

func _run() -> void:
	var p := _stub_player()
	root.add_child(p)
	var so := StageObjects.new()
	so.data = StageObjects.load_data("00_00")
	so.players = [p]
	root.add_child(so)
	var chests := []
	for o in so.data.get("objects", []):
		if o.name == "treasureBox" and int(o.mode) == 0:
			chests.append(GimmickChest.add_to(so, o))
	th.check("chests in stage00_00", chests.size() == 17, str(chests.size()))
	await physics_frame

	# 1. RT with the player inside a chest's open area opens that chest
	var a: GimmickChest = chests[0]
	p.position = a.position + Vector2(10, -1)
	await physics_frame
	th.check("prompt shows in range", a.prompt.visible and a.prompt.text == "Open chest", str(a.prompt.visible))
	await th.wait_until(func(): return a.prompt.can_confirm(), 60, "prompt open")
	await _press()
	th.check("RT opens the chest in range", a.opened)
	await physics_frame                          # the prompt hides on the chest's next physics tick
	th.check("prompt hidden after open", not a.prompt.visible)
	th.check("opened chest gives an item", a.item >= 0, str(a.item))

	# 2. RT with nobody in range opens nothing
	p.position = Vector2(-500, -500)
	await physics_frame
	th.check("no prompt out of range", chests.all(func(c): return not c.prompt.visible))
	var closed_before := chests.filter(func(c): return not c.opened).size()
	await _press()
	var closed_after := chests.filter(func(c): return not c.opened).size()
	th.check("RT out of range opens nothing", closed_after == closed_before, "%d -> %d" % [closed_before, closed_after])

	# 3. Two chests both in range: one press opens only the closest one
	var c1: GimmickChest = chests[1]
	var c2: GimmickChest = chests[2]
	c2.position = c1.position + Vector2(20, 0)
	p.position = c1.position + Vector2(5, -1)
	await physics_frame
	th.check("one prompt: the closest chest", c1.prompt.visible and not c2.prompt.visible)
	th.check("both chests in range", c1.area().has_point(p.position) and c2.area().has_point(p.position))
	await th.wait_until(func(): return c1.prompt.can_confirm(), 60, "closest prompt open")
	await _press()
	th.check("closest chest opens", c1.opened)
	await physics_frame
	th.check("prompt moves on after open", not c1.prompt.visible and c2.prompt.visible)
	th.check("farther chest stays shut on the same press", not c2.opened)

	# 4. Next press: the other chest is now the closest one
	p.position = c2.position + Vector2(-2, -1)
	await th.wait_until(func(): return c2.prompt.can_confirm(), 60, "second prompt open")
	await _press()
	th.check("second press opens the other chest", c2.opened)
