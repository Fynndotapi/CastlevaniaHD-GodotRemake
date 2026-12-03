extends SceneTree
var th := TestHarness.new(self)

func _init() -> void:
	await process_frame
	GameInput.setup()
	GameInput.menu_mode = 0
	for axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		for direction in [-1.0, 1.0]:
			for magnitude in [GameInput.LSTICK_DZ - 0.01, GameInput.LSTICK_DZ + 0.01]:
				var event := InputEventJoypadMotion.new()
				event.axis = axis
				event.axis_value = direction * magnitude
				Input.parse_input_event(event)
				await process_frame
				var expected: float = direction if magnitude > GameInput.LSTICK_DZ else 0.0
				var value := GameInput.axis("left", "right") if axis == JOY_AXIS_LEFT_X else float(int(GameInput.held("down")) - int(GameInput.held("up")))
				th.check_near("axis %s direction %s at %.3f" % [axis, direction, magnitude], value, expected)
		var release := InputEventJoypadMotion.new()
		release.axis = axis
		release.axis_value = 0.0
		Input.parse_input_event(release)
		await process_frame
	th.finish()
