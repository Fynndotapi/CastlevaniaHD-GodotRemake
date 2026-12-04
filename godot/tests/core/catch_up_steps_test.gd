# Headless test: the web catch-up limit (project.godot physics/common/max_physics_steps_per_frame.web = 3, desktop 8) and that
# game speed stays right at normal frame rates (60 physics ticks per wall-clock second). Roadmap M6/01 "Catch-up steps".
#   tools_ext/godot/Godot_v4.7.2-stable_win64_console.exe --headless --path godot/godot --script res://tests/core/catch_up_steps_test.gd
extends SceneTree
var th := TestHarness.new(self)

func _init() -> void:
	await th.setup()
	th.check_eq("desktop catch-up steps", Engine.max_physics_steps_per_frame, 8)
	th.check_eq("web override (feature tag) = 3", ProjectSettings.get_setting("physics/common/max_physics_steps_per_frame.web"), 3)
	th.check_eq("physics rate 60", Engine.physics_ticks_per_second, 60)
	th.check_eq("time scale 1", Engine.time_scale, 1.0)
	var ticks := [0]
	var count := func(): ticks[0] += 1
	physics_frame.connect(count)
	var t0 := Time.get_ticks_msec()
	await th.wait_seconds(1.0)
	var dt := (Time.get_ticks_msec() - t0) / 1000.0
	physics_frame.disconnect(count)
	var rate: float = ticks[0] / dt
	th.check("%.1f physics ticks per second at normal frame rate (55..65)" % rate, rate >= 55.0 and rate <= 65.0)
	th.finish()
