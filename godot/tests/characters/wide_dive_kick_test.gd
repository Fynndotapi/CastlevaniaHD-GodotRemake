extends SceneTree
var th := TestHarness.new(self)

func _init() -> void:
	ProjectSettings.set_setting("gameplay/intentional_bugs/wide_angle_dive_kicks", true)
	for side in [-1, 1]:
		for amount in [0.15, 0.25, 0.34]:
			th.check("wide band %s %s" % [side, amount], GameInput.wide_kick_qualifies(Vector2(side * amount, 0), side, true))
		for amount in [0.0, 0.14, 0.36, 1.0]:
			th.check("outside band %s %s" % [side, amount], not GameInput.wide_kick_qualifies(Vector2(side * amount, 0), side, true))
		th.check("requires D-pad down %s" % side, not GameInput.wide_kick_qualifies(Vector2(side * 0.25, 0), side, false))
		th.check("requires matching direction %s" % side, not GameInput.wide_kick_qualifies(Vector2(-side * 0.25, 0), side, true))
		var normal := Player.dive_kick_velocity(side, false)
		var wide := Player.dive_kick_velocity(side, true)
		th.check_near("normal path angle %s" % side, rad_to_deg(atan2(absf(normal.x), normal.y)), 32.0)
		th.check_near("wide path angle %s" % side, rad_to_deg(atan2(absf(wide.x), wide.y)), 40.0)
		th.check_near("same total speed %s" % side, wide.length(), normal.length())
		th.check("wide moves farther sideways %s" % side, absf(wide.x) > absf(normal.x) and wide.y < normal.y)
	th.check("requires D-pad direction", not GameInput.wide_kick_qualifies(Vector2(0.25, 0), 0, true))
	th.check("vertical stick outside band", not GameInput.wide_kick_qualifies(Vector2(0.25, 0.5), 1, true))
	ProjectSettings.set_setting("gameplay/intentional_bugs/wide_angle_dive_kicks", false)
	for side in [-1, 1]:
		th.check("disabled: wide input uses normal kick %s" % side, Player.dive_kick_velocity(side, true).is_equal_approx(Player.dive_kick_velocity(side, false)))
	th.finish()
