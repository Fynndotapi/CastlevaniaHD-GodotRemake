# Headless test: godot --headless --path godot --script res://tests/debug/debug_time_test.gd
# Debug time control (docs/DEBUG_MODE.md): speed cycle, pause, frame step; the speed resets when the node leaves the tree.
extends SceneTree
var th := TestHarness.new(self)

func _init() -> void:
	var d := DebugTime.create()
	root.add_child(d)
	await process_frame
	d.cycle_speed()
	th.check_eq("first press: 0.5x", Engine.time_scale, 0.5)
	d.cycle_speed(); d.cycle_speed()
	th.check_eq("third press: 2x", Engine.time_scale, 2.0)
	d.cycle_speed()
	th.check_eq("wraps to 1x", Engine.time_scale, 1.0)
	d.toggle_pause()
	th.check_eq("paused", [d.paused, paused], [true, true])
	await d.step_frame()
	th.check_eq("still paused after a step", [d.paused, paused], [true, true])
	d.toggle_pause()
	th.check_eq("resumed", [d.paused, paused], [false, false])
	d.cycle_speed()
	d.queue_free()
	await process_frame
	th.check_eq("speed reset when the node is freed", Engine.time_scale, 1.0)
	th.finish()
