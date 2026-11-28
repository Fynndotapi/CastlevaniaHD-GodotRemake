# Headless test: godot --headless --path godot --script res://tests/enemies/brau_ink_recall_test.gd   (docs/enemies/brau.md fix list INK4, built 2026-11-12)
# Recall 0x82271ae0: inks still flying when the shot is built head into its spawn point and free themselves; landed inks stay; hit inks (state 2) stay.
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	SePlayer.enabled = false
	var mk := func(pos: Vector2) -> BraunerInk:
		var b := BraunerInk.new()
		b.position = pos
		b.heading = Vector2.UP
		b.is_solid = func(p: Vector2) -> bool: return p.y >= 595.0
		root.add_child(b)
		return b
	var fly: BraunerInk = mk.call(Vector2(3488, 450))
	var landed: BraunerInk = mk.call(Vector2(3300, 590))
	landed.vel = Vector2(0, 100)
	var hit: BraunerInk = mk.call(Vector2(3600, 450))
	await physics_frame
	await physics_frame
	for i in 60:
		if landed.state == 3: break
		await physics_frame
	_check("landed ink is in state 3", landed.state == 3, str(landed.state))
	hit.take_player_hit(1.0, 0, Vector2(3600, 500))
	var target := Vector2(3488, 504)
	for b in [fly, landed, hit]:
		if is_instance_valid(b) and not b.dead:
			b.recall(target)
	await physics_frame
	_check("landed ink still state 3", landed.state == 3, str(landed.state))
	_check("flying ink -> state 4", fly.state == 4, str(fly.state))
	_check("hit ink stays state 2", hit.state == 2, str(hit.state))
	var ok := false
	for i in 600:
		await physics_frame
		if not is_instance_valid(fly) or fly.dead:
			ok = true
			break
	_check("recalled ink frees itself near the point", ok)
	print("fails=", fails)
	quit(fails)
