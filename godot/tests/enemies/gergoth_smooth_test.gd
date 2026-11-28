# Headless test: godot --headless --path godot --script res://tests/enemies/gergoth_smooth_test.gd   (roadmap M7/11)
# V: "he is twitchy, as if not pivoting around his sprite". Cause: the ground anchor pinned the leg joint's x in the draw, so every
# time the anchor switched legs (walk, step back, shatter run) the whole body hopped by the foot spacing (40..60 px). Now the anchor's x
# travel is root motion applied to the object. Per 60 Hz frame, in the real stage: the body joint and both leg joints (world space) never
# move more than SMOOTH_MAX px without an anim cut, while walking / stepping back / idle / turning / charging / lashing, and the walk
# covers the ground the anim implies (about 35 px/s) with the feet on the floor line.
extends SceneTree
const DT := 1.0 / 60.0
const SMOOTH_MAX := 4.5
var fails := 0
var g: EnemyGergoth

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	var hit := StageHit.load_bin("res://assets/stage00/stage00_00_hit.bin")
	GameInput.setup()
	var p := Player.new()
	p.hit = hit
	root.add_child(p)
	p.set_physics_process(false)
	var so := StageObjects.new()
	root.add_child(so)
	so.setup(hit, "00_00", [p])
	so.set_physics_process(false)
	g = so.boss as EnemyGergoth
	g.set_physics_process(false)
	g.jp.set_process(false)
	p.position = Vector2(3200, 350)
	p.fx = p.position.x
	p.fy = p.position.y
	g.receive_hit(1.0)
	for i in 600:   # wake, roar
		_step()
		if g.state == EnemyGergoth.S_IDLE:
			break
	var floor_y := g.position.y
	var cases := {"walk": EnemyGergoth.S_WALK, "step back": EnemyGergoth.S_BACK, "idle": EnemyGergoth.S_IDLE, "turn": EnemyGergoth.S_TURN, "charge": EnemyGergoth.S_CHARGE, "lash": EnemyGergoth.S_LASH}
	for name in cases:
		g.position.x = 3320.0
		g.facing = -1
		g._place_sprite()
		g._enter(cases[name])
		g.decide_t = 1.0e9
		var prev_b := Vector2.INF
		var prev_f := Vector2.INF
		var prev_f2 := Vector2.INF
		var prev_anim := -1
		var maxb := 0.0
		var maxf := 0.0
		var x0 := g.position.x
		var frames := 0
		var feet_ok := true
		for i in 240:
			_step()
			if g.state != cases[name] and name != "turn":
				break
			frames += 1
			var b := g.position + g.jp.joint_pos(0)
			var f := g.position + g.jp.joint_pos(5)
			var f2 := g.position + g.jp.joint_pos(13)
			if prev_b != Vector2.INF and g.jp.anim == prev_anim and not (g.jp.step == 0 and g.jp.timer <= g.jp.speed):
				maxb = maxf(maxb, (b - prev_b).length())
				maxf = maxf(maxf, maxf((f - prev_f).length(), (f2 - prev_f2).length()))
			var a := int(g.jp.sk.poses[g.jp.from_pose].anchor)
			if a >= 0 and absf((g.position + g.jp.joint_pos(a)).y - (floor_y - float(g.jp.sk.poses[g.jp.from_pose].anchorY))) > 0.01:
				feet_ok = false
			prev_b = b; prev_f = f; prev_f2 = f2; prev_anim = g.jp.anim
		var travelled := g.position.x - x0
		print("  %s: %d frames, max body %.2f, max leg %.2f px/frame, travel %.1f px" % [name, frames, maxb, maxf, travelled])
		_check("%s: body and legs move smoothly (<= %.1f px per frame)" % [name, SMOOTH_MAX], frames > 20 and maxb <= SMOOTH_MAX and maxf <= SMOOTH_MAX)
		_check("%s: the leg joint stays on the floor line (anchorY above the floor)" % name, feet_ok)
		if name == "walk" or name == "step back":
			var speed := absf(travelled) / (float(frames) * DT)
			_check("%s: speed is the anim's root motion + the MEASURED start push (15..60 px/s) in the facing direction" % name, speed > 15.0 and speed < 60.0 and (travelled < 0.0) == (name == "walk"), "%.1f px/s, dx %.1f" % [speed, travelled])
	print("DONE fails=", fails)
	quit(1 if fails else 0)

func _step() -> void:
	g._physics_process(DT)
	g.jp._process(DT)
