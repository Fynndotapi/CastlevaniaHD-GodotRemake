# Headless: godot --headless --path godot --script res://tests/stage/target_label_test.gd
# Stage start = Full Screen (puppet.md PT1) and the boss Target label (PT3).
extends SceneTree
var fails := 0
func check(c: bool, msg: String) -> void:
	print(("ok   " if c else "FAIL ") + msg)
	if not c:
		fails += 1

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var p := Node2D.new()
	p.position = Vector2(300, 700)
	root.add_child(p)
	var cam := PlayerCamera.new()
	p.add_child(cam)
	cam.setup(Vector2(6000, 1500))
	var fit := cam.zoom_for(PlayerCamera.FULL)
	check(cam.fit and absf(cam.z - fit) < 1e-6 and cam.z < 1.0, "stage start: Full Screen zoom %.3f, fit flag" % cam.z)
	check(cam.off.distance_to(cam._fit_off(fit)) < 0.01, "stage start: fitted view")
	var e := EnemyBase.new()
	e.position = Vector2(3000, 900)
	root.add_child(e)
	cam.start_intro(e.position, 8.5)
	var t := 0.0
	var landed := false
	while cam.intro_state <= 1 and t < 5.0:
		cam._intro_step(1.0 / 60.0)
		t += 1.0 / 60.0
		if cam.intro_state == 2 and not landed:
			landed = true
	check(absf(cam.intro_z0 - fit) < 1e-6, "intro start zoom = fit zoom")
	check(landed and absf(cam.z - 1.0) <= 1e-5, "state 1 ends on zoom 1.0 (%.7f)" % cam.z)
	var lab := TargetLabel.create(cam, e)
	root.add_child(lab)
	await process_frame
	check(lab.want_visible(), "label visible during the intro")
	var sp := lab.screen_point()
	var want := (e.position - cam.global_position) * cam.z
	check(sp.distance_to(want) < 0.01, "label point = enemy screen point")
	lab._process(0.0)
	check(lab.spr.visible and lab.spr.region_rect == Rect2(0, 128, 256, 128), "English row, 256 x 128 quad")
	cam.intro_state = 6
	cam.fit = false
	check(not lab.want_visible(), "hidden after the intro outside Full Screen")
	cam.fit = true
	check(lab.want_visible(), "visible in Full Screen")
	e.killed = true
	check(not lab.want_visible(), "hidden once the enemy is killed")
	e.killed = false
	e.free()
	check(not lab.want_visible(), "hidden once the enemy is freed")
	print("fails=", fails)
	quit(fails)
