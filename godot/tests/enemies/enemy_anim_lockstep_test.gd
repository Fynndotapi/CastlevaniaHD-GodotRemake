# Headless test: godot --headless --path godot --script res://tests/enemies/enemy_anim_lockstep_test.gd
# Enemy / boss body sprites (EnemyBase.spr = StepSprite) advance on the physics step like the logic: the anim position (what HitCheck.frame_boxes
# reads) must equal the number of physics steps taken, at any hitch length, and render frames alone must not move it.
extends SceneTree
var th := TestHarness.new(self)
var e: EnemyBase
var steps := 0

class StepCounter extends Node:
	var t: Object
	func _physics_process(_dt: float) -> void:
		t.steps += 1

func _ticks() -> float:   # unwrapped within one loop: sum of frame durations before the frame + progress
	var sf := e.spr.sprite_frames
	var el := 0.0
	for i in e.spr.frame:
		el += sf.get_frame_duration(e.spr.animation, i)
	return el + e.spr.frame_progress * sf.get_frame_duration(e.spr.animation, e.spr.frame)

func _loop_len() -> float:
	var sf := e.spr.sprite_frames
	var n := 0.0
	for i in sf.get_frame_count(e.spr.animation):
		n += sf.get_frame_duration(e.spr.animation, i)
	return n

func _init() -> void:
	await th.setup()
	e = EnemyBase.new()
	root.add_child(e)
	var c := StepCounter.new()
	c.t = self
	root.add_child(c)
	var dir := "res://assets/enemies/armc02"
	e.setup(dir, JSON.parse_string(FileAccess.get_file_as_string(dir + "/enemy.json")), null)
	th.check("the body sprite is a StepSprite", e.spr is StepSprite)
	e.play(0, true, 1.0)
	var len := _loop_len()
	th.check("anim has a loop to wrap", len > 2.0, "len %f" % len)
	await th.step(2)
	var base_ticks := _ticks()
	var base_steps := steps
	for hitch_ms in [0, 40, 100, 200, 500, 1500]:
		await th.step(3)
		OS.delay_msec(hitch_ms)
		for i in 6:
			await process_frame
			var want := fposmod(base_ticks + float(steps - base_steps), len)
			th.check_near("hitch %d: anim ticks = physics steps" % hitch_ms, _ticks(), want, 0.02)
	# Render frames with physics off: the sprite holds.
	c.set_physics_process(false)
	e.set_physics_process(false)
	e.spr.set_physics_process(false)
	var h := _ticks()
	OS.delay_msec(100)
	await th.step_process(5)
	th.check_near("render-only frames do not move the anim", _ticks(), h, 0.0001)
	th.finish()
