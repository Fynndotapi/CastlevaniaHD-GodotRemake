# Headless: godot --headless --path godot --script res://tests/stage/camera_intro_focus_test.gd
# Boss intro camera focus (puppet.md fix list PC, docs/CAMERA.md "Stage intro"): 0.5 s wait, 0.5 s ease to the focus at zoom 1, hold (2.0 s base / 8.5 s Puppet),
# then the 0.8 s out-and-in to the player; no focus -> state 4 path (no hold).
extends SceneTree
var fails := 0
func check(c: bool, msg: String) -> void:
	print(("ok   " if c else "FAIL ") + msg)
	if not c:
		fails += 1

func _init() -> void:
	call_deferred("_run")

func _hold_time(hold: float) -> float:
	var p := Node2D.new()
	p.position = Vector2(300, 700)
	root.add_child(p)
	var cam := PlayerCamera.new()
	p.add_child(cam)
	cam.setup(Vector2(6000, 1500))
	cam.start_intro(Vector2(3000, 900), hold)
	var t := 0.0
	var t2 := -1.0
	var t3 := -1.0
	while t < 20.0 and cam.intro_state != 6:
		cam._intro_step(1.0 / 60.0)
		t += 1.0 / 60.0
		if cam.intro_state == 2 and t2 < 0.0: t2 = t
		if cam.intro_state == 3 and t3 < 0.0: t3 = t
	var held := t3 - t2
	p.queue_free()
	return held

func _run() -> void:
	var h0 := _hold_time(2.0)
	check(absf(h0 - 2.0) < 0.05, "base boss: holds on the focus 2.0 s (%.2f)" % h0)
	var h1 := _hold_time(8.5)
	check(absf(h1 - 8.5) < 0.05, "Puppet Master: holds 8.5 s (%.2f)" % h1)
	var p := Node2D.new()
	root.add_child(p)
	var cam := PlayerCamera.new()
	p.add_child(cam)
	cam.setup(Vector2(6000, 1500))
	check(cam.intro_focus == null and cam.intro_hold == 0.0, "no focus: today's path (hold 0)")
	cam.start_intro(Vector2(3000, 900), 2.0)
	for i in 70:   # 0.5 s wait + 0.5 s ease are done at tick ~61
		cam._intro_step(1.0 / 60.0)
	check(cam.intro_state == 2 and absf(cam.z - 1.0) < 0.001, "after 1.0 s: state 2 at zoom 1")
	var want := cam._clamp_off(Vector2(3000, 900) - cam._scr() * 0.5, 1.0)
	check(cam.off.distance_to(want) < 1.0, "view centred on the focus point (clamped)")
	var e := EnemyBase.new()
	e.position = Vector2(10, 20)
	check(e.camera_focus() == [Vector2(10, 20), 2.0], "EnemyBase.camera_focus = (position, 2.0)")
	var pu := EnemyPuppet.new()
	pu.position = Vector2(5, 5)
	pu.spawn_pos = Vector2(2288, 1116)
	check(pu.camera_focus() == [Vector2(2288, 1116), 8.5], "EnemyPuppet.camera_focus = (set point, 8.5)")
	print("fails=", fails)
	quit(fails)
