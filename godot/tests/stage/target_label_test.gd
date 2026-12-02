# Headless: godot --headless --path godot --script res://tests/stage/target_label_test.gd
# Stage start = Full Screen (puppet.md PT1) and the boss Target label (PT3).
extends SceneTree
var th := TestHarness.new(self)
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
	th.check("stage start: Full Screen zoom %.3f, fit flag" % cam.z, cam.fit and absf(cam.z - fit) < 1e-6 and cam.z < 1.0)
	th.check("stage start: fitted view", cam.off.distance_to(cam._fit_off(fit)) < 0.01)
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
	th.check("intro start zoom = fit zoom", absf(cam.intro_z0 - fit) < 1e-6)
	th.check("state 1 ends on zoom 1.0 (%.7f)" % cam.z, landed and absf(cam.z - 1.0) <= 1e-5)
	var lab := TargetLabel.create(cam, e)
	root.add_child(lab)
	await process_frame
	th.check("label visible during the intro", lab.want_visible())
	var sp := lab.screen_point()
	var want := (e.position - cam.global_position) * cam.z
	th.check("label point = enemy screen point", sp.distance_to(want) < 0.01)
	lab._process(0.0)
	th.check("English row, 256 x 128 quad", lab.spr.visible and lab.spr.region_rect == Rect2(0, 128, 256, 128))
	cam.intro_state = 6
	cam.fit = false
	th.check("hidden after the intro outside Full Screen", not lab.want_visible())
	cam.fit = true
	th.check("visible in Full Screen", lab.want_visible())
	e.killed = true
	th.check("hidden once the enemy is killed", not lab.want_visible())
	e.killed = false
	e.free()
	th.check("hidden once the enemy is freed", not lab.want_visible())
	th.finish()
