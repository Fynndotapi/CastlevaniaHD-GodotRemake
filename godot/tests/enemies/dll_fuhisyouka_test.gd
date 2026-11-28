# Headless test: godot --headless --path godot --script res://tests/enemies/dll_fuhisyouka_test.gd   (docs/enemies/DLL_FuHisyouka.md)
# Values from the DLL (0x88f91588 .. 0x88f91f80): wake box 128 x 128 in the same room, 0.1 s crouch, jump (vx 80 toward the player, vy -110, own gravity 320), wall reversal, landing, 5 s lost timer, death effect.
extends SceneTree
const DIR := "res://assets/enemies_dlc/03/dll_hisyouka/hisyouka"
const DT := 1.0 / 60.0
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _step(e: EnemyBase, n: int) -> void:
	for i in n:
		e._physics_process(DT)

func _clean() -> StageHit:   # 00_00 with the area x 2976..3520, y 384..704 emptied, floor row y 640 over x 3040..3455
	var h := StageHit.load_bin("res://assets/stage00/stage00_00_hit.bin")
	for tx in range(186, 220):
		for ty in range(24, 44):
			h.set_type(tx, ty, 0)
	for tx in range(190, 216):
		h.set_type(tx, 40, 3)
	return h

func _s(hit: StageHit, pos: Vector2, facing: int, target: Node2D, hard := false, room_edge := 99999.0) -> EnemyDllFuHisyouka:
	var z := EnemyDllFuHisyouka.new()
	z.position = pos
	z.facing = facing
	z.hit = hit
	z.room_at = func(p: Vector2) -> int: return 1 if p.x < room_edge else 2
	root.add_child(z)
	z.setup(DIR, {"stats": StageObjects._dlc_stats("DLL_FuHisyouka")}, target, hard)
	return z

func _init() -> void:
	var hit := _clean()
	var t := Node2D.new()
	root.add_child(t)
	t.position = Vector2(9000, 9000)
	# 1. first frames: dropped onto the floor row (y 640), state 1 right after the new state, anim 1 (crouched), body rect from frame 0's box (-6, -30, 12, 30) -> (-6, -29, 6, 1)
	var z := _s(hit, Vector2(3250, 620), 1, t)
	_step(z, 4)
	_check("on the floor row, waiting (player far)", absf(z.position.y - 640.0) <= 1.0 and z.state == EnemyDllFuHisyouka.S_WAIT and not z.airborne, "%s %s" % [z.position, z.state])
	_check("anim 1 (tijimi) while waiting, art faces right", z.spr.animation == &"a001" and z.art_dir == 1)
	_check("body rect from the first box of frame 0: head probe y -28 (rect y0 -29)", z.terrain.registered and z.terrain.heads[0].y == -28.0, str(z.terrain.heads))
	_check("probe slots: walls (-+10, -12), ceiling (0, -35), floor (0, 1)", z.p_wall_l_ofs == Vector2(-10, -12) and z.p_wall_r_ofs == Vector2(10, -12) and z.p_ceil_ofs == Vector2(0, -35) and z.p_floor_ofs == Vector2(0, 1))
	# 2. wake: |dx| < 128 and |dy| < 128 in the same room
	t.position = Vector2(3250 + 130, 640)
	_step(z, 3)
	_check("player 130 px away: still waiting", z.state == EnemyDllFuHisyouka.S_WAIT)
	t.position = Vector2(3250 + 100, 640)
	_step(z, 2)
	_check("player 100 px away: crouch", z.state == EnemyDllFuHisyouka.S_CROUCH or z.state == EnemyDllFuHisyouka.S_JUMP, str(z.state))
	# 3. crouch 0.1 s, then the jump: vx 80 toward the player, vy -110, host gravity off, anim 0
	var guard := 0
	while z.state != EnemyDllFuHisyouka.S_JUMP and guard < 30:
		_step(z, 1)
		guard += 1
	_check("crouch lasts 0.1 s (6 updates), then jump", z.state == EnemyDllFuHisyouka.S_JUMP and guard >= 6 and guard <= 8, str(guard))
	_step(z, 1)
	_check("jump: vx +80 toward the player, vy about -110 + 320 dt, host gravity off, anim 0", z.vel.x == 80.0 and z.vel.y < -100.0 and z.vel.y > -110.0 and not z.terrain.gravity_on and z.spr.animation == &"a000", str(z.vel))
	_check("facing right", z.dir == 1.0 and z.facing == 1)
	# 4. the arc: rises to vy = 0 after 110 / 320 = 0.34 s, lands, crouches again, jumps again
	guard = 0
	while z.state == EnemyDllFuHisyouka.S_JUMP and guard < 200:
		_step(z, 1)
		guard += 1
	_check("landed after about 0.69 s (own gravity 320)", z.state == EnemyDllFuHisyouka.S_CROUCH and guard >= 38 and guard <= 46 and absf(z.position.y - 640.0) <= 2.0, "%d %s" % [guard, z.position])
	_step(z, 1)
	_check("crouch entry turns the host gravity back on", z.terrain.gravity_on and z.spr.animation == &"a001")
	_check("jumped about 55 px toward the player (80 x 0.69)", absf(z.position.x - 3250.0 - 55.0) < 8.0, str(z.position.x))
	# 5. toward the player on the left: new jump faces left (Hard: always; normal 60 %)
	var h := _s(hit, Vector2(3250, 640), 1, t, true)
	t.position = Vector2(3150, 640)
	_step(h, 4)
	guard = 0
	while h.state != EnemyDllFuHisyouka.S_JUMP and guard < 40:
		_step(h, 1)
		guard += 1
	_step(h, 1)
	_check("Hard: jump faces the player on the left (dir -1, vx -80, mirrored)", h.dir == -1.0 and h.vel.x == -80.0 and h.facing == -1, str(h.vel))
	# 6. wall reversal in the air: wall column at x 3408 (tile 213)
	for ty in range(30, 40):
		hit.set_type(213, ty, 3)
	var w := _s(hit, Vector2(3390, 640), 1, t)
	t.position = Vector2(3430, 640)   # player right of the wall: faces right
	_step(w, 4)
	guard = 0
	while w.state != EnemyDllFuHisyouka.S_JUMP and guard < 40:
		_step(w, 1)
		guard += 1
	guard = 0
	while w.dir > 0.0 and guard < 80:
		_step(w, 1)
		guard += 1
	_check("wall ahead in the air: dir reverses, vx -80", w.dir == -1.0 and w.vel.x == -80.0, str(w.vel))
	# 7. lost: player in another room for more than 5 s while it crouches / jumps -> state 0
	var l := _s(hit, Vector2(3100, 640), 1, t)
	l.room_at = func(p: Vector2) -> int: return 1 if p.y < 5000.0 else 2   # rooms by height: the player far below is always another room
	t.position = Vector2(3150, 640)
	_step(l, 4)
	_check("same room: awake", l.state != EnemyDllFuHisyouka.S_WAIT)
	t.position = Vector2(3500, 9000)   # room 2
	_step(l, 60 * 4)
	_check("4 s in another room: still active", l.state != EnemyDllFuHisyouka.S_WAIT)
	_step(l, 60)
	guard = 0
	while l.state != EnemyDllFuHisyouka.S_WAIT and guard < 120:   # checked in the crouch state only (after a landing)
		_step(l, 1)
		guard += 1
	_check("more than 5 s: back to the wait state (at the next crouch update)", l.state == EnemyDllFuHisyouka.S_WAIT and l.lost > 5.0, "%s %f" % [l.state, l.lost])
	# 8. wake by a hit in state 0
	var k := _s(hit, Vector2(3100, 640), 1, t)
	_step(k, 3)
	k._on_hit_alive()
	_step(k, 1)
	_check("hit in state 0 -> crouch", k.state == EnemyDllFuHisyouka.S_CROUCH, str(k.state))
	# 9. death: hidden, effect at (x, y - 8), frees itself, removed
	var d := _s(hit, Vector2(3100, 640), 1, t)
	_step(d, 4)
	d.kill()
	var before := root.get_child_count()
	_step(d, 1)
	_check("death: hidden, removed, effect spawned, gravity off", not d.spr.visible and d.removed and not d.terrain.gravity_on and root.get_child_count() == before + 1)
	_check("no boxes after death", d.boxes().is_empty())
	var fx: Node = root.get_child(root.get_child_count() - 1)
	_check("effect at (x, y - 8)", fx is AnimatedSprite2D and (fx as AnimatedSprite2D).position.is_equal_approx(d.position + Vector2(0, -8)), str(fx.position))
	for i in 90:
		await physics_frame
	_check("effect frees itself", not is_instance_valid(fx) or fx.is_queued_for_deletion())
	print("fails: ", fails)
	quit(fails)
