extends SceneTree
var th := TestHarness.new(self)

func _init() -> void:
	await process_frame
	GameInput.setup()
	MenuInput.setup()
	GameInput.menu_mode = 0
	for action in ["menu_left", "menu_right", "menu_up", "menu_down", "menu_lt", "menu_rt"]:
		th.check_near("menu threshold unchanged from upstream: " + action, InputMap.action_get_deadzone(action), 7849.0 / 32767.0)
	# Native reader + gameplay threshold: 20308 is still neutral; 20309 moves.
	# Fixed reference counts exercise the actual boundary independently of LSTICK_DZ.
	for axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		for direction in [-1.0, 1.0]:
			for raw in [16384, 20308, 20309]:
				var event := InputEventJoypadMotion.new()
				event.axis = axis
				event.axis_value = direction * raw / (32768.0 if direction < 0 else 32767.0)
				Input.parse_input_event(event)
				await process_frame
				var value := GameInput.axis("left", "right") if axis == JOY_AXIS_LEFT_X else float(int(GameInput.held("down")) - int(GameInput.held("up")))
				th.check_near("native raw axis %s side %s count %s" % [axis, direction, raw], value, direction if raw == 20309 else 0.0)
		var neutral := InputEventJoypadMotion.new()
		neutral.axis = axis; neutral.axis_value = 0.0
		Input.parse_input_event(neutral)
		await process_frame
	th.check_near("right trigger threshold unchanged from upstream", InputMap.action_get_deadzone("interact"), 7849.0 / 32767.0)
	th.check_near("left trigger threshold unchanged from upstream", InputMap.action_get_deadzone("item"), 7849.0 / 32767.0)
	for axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		for direction in [-1.0, 1.0]:
			for magnitude in [GameInput.GAMEPLAY_DIRECTION_DZ - 0.01, GameInput.GAMEPLAY_DIRECTION_DZ + 0.01]:
				var event := InputEventJoypadMotion.new()
				event.axis = axis
				event.axis_value = direction * magnitude
				Input.parse_input_event(event)
				await process_frame
				var expected: float = direction if magnitude > GameInput.GAMEPLAY_DIRECTION_DZ else 0.0
				var value := GameInput.axis("left", "right") if axis == JOY_AXIS_LEFT_X else float(int(GameInput.held("down")) - int(GameInput.held("up")))
				th.check_near("axis %s direction %s at %.3f" % [axis, direction, magnitude], value, expected)
		var release := InputEventJoypadMotion.new()
		release.axis = axis
		release.axis_value = 0.0
		Input.parse_input_event(release)
		await process_frame
	th.finish()
