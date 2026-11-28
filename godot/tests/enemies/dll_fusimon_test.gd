# Headless test: godot --headless --path godot --script res://tests/enemies/dll_fusimon_test.gd   (docs/enemies/DLL_FuSimon.md)
# Values from the DLL (0x88f11578 .. 0x88f12128): patrol 40 (Hard 64) with wall / ledge turns, range box 128 x 80, approach, whip at < 80 px ahead (region at OPD frame 4), cooldown 0.8, lost 5 s, death effect.
extends SceneTree
const DIR := "res://assets/enemies_dlc/03/dll_sklsimon/sklsimon"
const DT := 1.0 / 60.0
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _step(e: EnemyBase, n: int) -> void:
	for i in n:
		e._physics_process(DT)

func _clean(floor_to := 216) -> StageHit:   # 00_00 with x 2976..3520, y 384..704 emptied, floor row y 640 over x 3040..(floor_to * 16)
	var h := StageHit.load_bin("res://assets/stage00/stage00_00_hit.bin")
	for tx in range(186, 220):
		for ty in range(24, 44):
			h.set_type(tx, ty, 0)
	for tx in range(190, floor_to):
		h.set_type(tx, 40, 3)
	return h

func _s(hit: StageHit, pos: Vector2, facing: int, target: Node2D, hard := false) -> EnemyDllFuSimon:
	var z := EnemyDllFuSimon.new()
	z.position = pos
	z.facing = facing
	z.hit = hit
	z.room_at = func(p: Vector2) -> int: return 1 if p.y < 5000.0 else 2
	root.add_child(z)
	z.setup(DIR, {"stats": StageObjects._dlc_stats("DLL_FuSimon")}, target, hard)
	return z

func _init() -> void:
	var hit := _clean()
	var t := Node2D.new()
	root.add_child(t)
	t.position = Vector2(9000, 9000)   # far (other room)
	# 1. patrol 40 px/s toward the facing; Hard 64
	var z := _s(hit, Vector2(3200, 620), 1, t)
	_step(z, 4)
	_check("on the floor row, patrol right at 40 (art mirrored), anim 0", absf(z.position.y - 640.0) <= 1.0 and z.state == EnemyDllFuSimon.S_PATROL and z.vel.x == 40.0 and z.spr.animation == &"a000", "%s %s" % [z.position, z.vel])
	var hd := _s(hit, Vector2(3200, 620), -1, t, true)
	_step(hd, 4)
	_check("Hard patrol left at 64", hd.vel.x == -64.0)
	_check("probes: walls (-+10, -14), floor (dir x 10, 4)", z.p_wall_l_ofs == Vector2(-10, -14) and z.p_wall_r_ofs == Vector2(10, -14) and z.p_floor_ofs == Vector2(10, 4))
	# 2. ledge turn: floor ends at x 3392 (tile 212): floor probe (x + 10, y + 4) empty from x >= 3382
	var l := _s(_clean(212), Vector2(3300, 640), 1, t)
	_step(l, 4)
	var guard := 0
	while l.dir > 0.0 and guard < 400:
		_step(l, 1)
		guard += 1
	_check("turns at the ledge (x about 3382), rolling left at -40", l.dir == -1.0 and l.vel.x == -40.0 and l.position.x > 3370.0 and l.position.x < 3392.0, str(l.position))
	# 3. wall turn: wall column tile 213 (x 3408): right wall probe (x + 10, y - 14)
	var h2 := _clean()
	for ty in range(30, 40):
		h2.set_type(213, ty, 3)
	var w := _s(h2, Vector2(3300, 640), 1, t)
	_step(w, 4)
	guard = 0
	while w.dir > 0.0 and guard < 600:
		_step(w, 1)
		guard += 1
	_check("turns at the wall (x about 3398)", w.dir == -1.0 and w.position.x > 3385.0 and w.position.x < 3405.0, str(w.position))
	# 4. range box: same room, |dx| < 128, |dy| < 80 -> approach (dir toward the player, v 40)
	var a := _s(hit, Vector2(3200, 640), 1, t)
	_step(a, 4)
	t.position = Vector2(3200 - 140, 640)
	t.position.y = 640
	_step(a, 2)
	_check("player 140 px away in the other room (y rule): patrol", a.state == EnemyDllFuSimon.S_PATROL)
	t.position = Vector2(3200 - 100, 640)
	_step(a, 2)
	_check("player 100 px left in the room: approach, facing left", a.state == EnemyDllFuSimon.S_APPROACH and a.dir == -1.0 and a.vel.x == -40.0, "%s %s %s" % [a.state, a.dir, a.vel])
	# 5. whip: player < 80 px ahead, cooldown (starts at 0.8 = ready) -> whip state, anim 1, v.x 0; region only on OPD frame 4
	t.position = Vector2(a.position.x - 60, 640)
	_step(a, 2)
	_check("player 60 px ahead: whip", a.state == EnemyDllFuSimon.S_WHIP and a.vel.x == 0.0 and a.spr.animation == &"a001", str(a.state))
	var saw_region := false
	var region_ok := false
	for i in 40:
		_step(a, 1)
		await physics_frame
		if a.whip_on:
			saw_region = true
			region_ok = absf(a.whip.size.x - 40.0) < 0.01 and absf(a.whip.size.y - 6.0) < 0.01 and a.whip.end.x <= a.position.x - 8.0 + 0.01
		if a.state != EnemyDllFuSimon.S_WHIP:
			break
	_check("whip region seen on frame 4: 40 x 6, from x - 48 to x - 8 (facing left)", saw_region and region_ok, str(a.whip))
	_check("whip ended, back to the approach, cooldown 0.8 s running", a.state == EnemyDllFuSimon.S_APPROACH and a.cooldown < 0.8, "%s %f" % [a.state, a.cooldown])
	# 6. whip region hurts: percent of base damage with flags 0x400000c1; a player rect inside
	var b := _s(hit, Vector2(3200, 640), 1, t)
	b.whip_on = true
	b.dir = 1.0
	b.whip = Rect2(3208, 618, 40, 6)
	_check("whip region damages a player rect inside it", b.contact_damage(Rect2(3220, 600, 8, 39), 2.0, 2.0, 300.0) > 0.0)
	# 7. lost: out of range for more than 5 s -> patrol
	var m := _s(hit, Vector2(3200, 640), 1, t)
	t.position = Vector2(3090, 640)   # 110 px left: in range, beyond the whip reach
	_step(m, 4)
	_check("approach while in range", m.state == EnemyDllFuSimon.S_APPROACH)
	t.position = Vector2(3090, 9000)
	_step(m, 60 * 5 - 5)
	_check("4.9 s out of range: still approaching", m.state == EnemyDllFuSimon.S_APPROACH)
	_step(m, 30)
	_check("more than 5 s: patrol", m.state == EnemyDllFuSimon.S_PATROL, str(m.state))
	# 8. death: hidden, effect at (x, y - 8), frees itself, removed
	var d := _s(hit, Vector2(3200, 640), 1, t)
	_step(d, 4)
	d.kill()
	var before := root.get_child_count()
	_step(d, 1)
	_check("death: hidden, removed, effect spawned, gravity off", not d.spr.visible and d.removed and not d.terrain.gravity_on and root.get_child_count() == before + 1 and not d.whip_on)
	var fx: Node = root.get_child(root.get_child_count() - 1)
	_check("effect at (x, y - 8)", fx is AnimatedSprite2D and (fx as AnimatedSprite2D).position.is_equal_approx(d.position + Vector2(0, -8)), str(fx.position))
	for i in 90:
		await physics_frame
	_check("effect frees itself", not is_instance_valid(fx) or fx.is_queued_for_deletion())
	print("fails: ", fails)
	quit(fails)
