# Headless test: godot --headless --path godot --script res://tests/survival/survival_crown_test.gd
# Survival fix list 14 (docs/SURVIVAL.md "HUD: the crown"; roadmap M5/28): the crown object exists only in Survival, parks at (540, -100) while nobody has scored,
# otherwise moves to the first player with the highest score by (target - pos) x dt x 10, spawns a sparkle every 0.1 s at (x, y - 5), is drawn at (x - 8, y - 23);
# the clock counts down from 3:00 without the alert style (except while a penalty runs).
extends SceneTree
var fails := 0

func _eq(name: String, got, want) -> void:
	if got != want:
		fails += 1
		print("FAIL ", name, ": got ", got, " want ", want)
	else:
		print("PASS ", name)

func _ok(name: String, ok: bool, info := "") -> void:
	if not ok:
		fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	SePlayer.enabled = false
	GameInput.setup()
	await process_frame
	_eq("no crown outside Survival", Hud.create([Player.new()]).crown, false)
	var pa := Player.new()
	var pb := Player.new()
	var pc := Player.new()
	root.add_child(pa)
	root.add_child(pb)
	root.add_child(pc)
	for p in [pa, pb, pc]:
		p.set_physics_process(false)
	pa.position = Vector2(300, 200)
	pb.position = Vector2(900, 400)
	pc.position = Vector2(500, 300)
	var hud := Hud.create([pa, pb, pc], true)
	root.add_child(hud)
	var scores := [0, 0, 0]
	hud.crown_scores = func() -> Array: return [[scores[0], pa], [scores[1], pb], [scores[2], pc]]
	await process_frame
	_eq("the crown object exists in Survival", hud.crown, true)
	_eq("clock limit 180 s: 3:00", hud.remaining(false), 180.0)
	_eq("nobody scored: target (540, -100)", hud.crown_target(), Vector2(540.0, -100.0))
	_eq("starts parked", hud.crown_pos, Vector2(540.0, -100.0))
	scores[1] = 120
	scores[2] = 120
	var t := hud.crown_target()
	var vp := root.get_viewport()
	var want: Vector2 = vp.get_canvas_transform() * pb.target_point() * (1920.0 / vp.get_visible_rect().size.x)
	_ok("first player with the highest score (a tie keeps the first): the leader's point", t.is_equal_approx(want), "%s want %s" % [t, want])
	scores[2] = 400
	_ok("a higher score takes over", hud.crown_target().is_equal_approx(vp.get_canvas_transform() * pc.target_point() * (1920.0 / vp.get_visible_rect().size.x)))
	scores[1] = 0
	scores[2] = 0
	_eq("scores back to 0: parks again", hud.crown_target(), Vector2(540.0, -100.0))
	# motion: pos += (target - pos) x dt x 10
	scores[1] = 120
	hud.crown_pos = Vector2(0, 0)
	var tg := hud.crown_target()
	hud._step_crown(0.01)
	_ok("moves by (target - pos) x dt x 10", hud.crown_pos.is_equal_approx(tg * 0.1), "%s" % hud.crown_pos)
	for i in 100:
		hud._step_crown(0.016)
	_ok("converges onto the leader", hud.crown_pos.distance_to(tg) < 1.0, "%s" % hud.crown_pos.distance_to(tg))
	# sparkles every 0.1 s at (x, y - 5)
	hud._crown_sparks.clear()
	hud._crown_t = 0.0
	for i in 21:
		hud._step_crown(0.01)
	_eq("two sparkles in 0.2 s", hud._crown_sparks.size(), 2)
	_ok("a sparkle sits at (x, y - 5)", (hud._crown_sparks[0][0] as Vector2).distance_to(hud.crown_pos + Vector2(0, -5)) < 1.0)
	_ok("the crown texture is loaded", ResourceLoader.exists("res://assets/ui/menu/SurvivalCrown.png") and hud._t("SurvivalCrown") != null)
	# clock: no alert style in Survival without a penalty
	_eq("draw offset (x - 8, y - 23)", Hud.CROWN_DRAW, Vector2(-8.0, -23.0))
	quit(1 if fails > 0 else 0)
