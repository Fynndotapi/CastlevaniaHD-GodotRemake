# Headless test: godot --headless --path godot --script res://tests/enemies/dll_fufugubara_test.gd   (docs/enemies/DLL_FuFugubara.md)
# Values from the DLL (0x88e91578 .. 0x88e91d60): walk 40 (Hard 64) with wall / ledge turns, shoot trigger (player ahead within 128, -32 < dy < 80, after 1 s of walking), 1 s shoot stand, death effect.
extends SceneTree
const DIR := "res://assets/enemies_dlc/03/dll_fuguba/fuguba"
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

func _s(hit: StageHit, pos: Vector2, facing: int, target: Node2D, hard := false) -> EnemyDllFuFugubara:
	var z := EnemyDllFuFugubara.new()
	z.position = pos
	z.facing = facing
	z.hit = hit
	z.room_at = func(p: Vector2) -> int: return 1 if p.y < 5000.0 else 2
	root.add_child(z)
	z.setup(DIR, {"stats": StageObjects._dlc_stats("DLL_FuFugubara")}, target, hard)
	return z

func _init() -> void:
	var hit := _clean()
	var t := Node2D.new()
	root.add_child(t)
	t.position = Vector2(9000, 9000)
	var z := _s(hit, Vector2(3200, 620), 1, t)
	_step(z, 4)
	_check("on the floor, walks right at 40, anim 0", absf(z.position.y - 640.0) <= 1.0 and z.state == EnemyDllFuFugubara.S_WALK and z.vel.x == 40.0 and z.spr.animation == &"a000", "%s %s" % [z.position, z.vel])
	var hd := _s(hit, Vector2(3200, 620), -1, t, true)
	_step(hd, 4)
	_check("Hard walks left at 64", hd.vel.x == -64.0)
	_check("probes: walls (-+8, -14), floor (dir x 4, 6)", z.p_wall_l_ofs == Vector2(-8, -14) and z.p_wall_r_ofs == Vector2(8, -14) and z.p_floor_ofs == Vector2(4, 6))
	# ledge turn: floor ends at tile 212 (x 3392): probe (x + 4, y + 6)
	var l := _s(_clean(212), Vector2(3300, 640), 1, t)
	_step(l, 4)
	var guard := 0
	while l.dir > 0.0 and guard < 400:
		_step(l, 1)
		guard += 1
	_check("turns at the ledge (x about 3388), walking left", l.dir == -1.0 and l.vel.x == -40.0 and l.position.x > 3376.0 and l.position.x < 3396.0, str(l.position))
	var h2 := _clean()
	for ty in range(30, 40):
		h2.set_type(213, ty, 3)
	var w := _s(h2, Vector2(3300, 640), 1, t)
	_step(w, 4)
	guard = 0
	while w.dir > 0.0 and guard < 600:
		_step(w, 1)
		guard += 1
	_check("turns at the wall (x about 3400)", w.dir == -1.0 and w.position.x > 3388.0 and w.position.x < 3405.0, str(w.position))
	# shoot: not before 1 s of walking, only when the player is ahead within 128 and -32 < dy < 80
	var a := _s(hit, Vector2(3200, 640), 1, t)
	t.position = Vector2(3200 + 100, 640)
	_step(a, 30)
	_check("player ahead but under 1 s: still walking", a.state == EnemyDllFuFugubara.S_WALK, str(a.state))
	t.position = Vector2(a.position.x - 100, 640)
	_step(a, 40)
	_check("player behind: no shot", a.state == EnemyDllFuFugubara.S_WALK and a.shots_requested == 0)
	t.position = Vector2(a.position.x + 140, 640)
	_step(a, 2)
	_check("player 140 px ahead: out of range", a.state == EnemyDllFuFugubara.S_WALK)
	t.position = Vector2(a.position.x + 100, 640 - 100)
	_step(a, 2)
	_check("player 100 px above: out of dy range", a.state == EnemyDllFuFugubara.S_WALK)
	t.position = Vector2(a.position.x + 100, 640 - 20)
	_step(a, 2)
	_check("player 100 ahead, 20 up: shoot state, still, anim 1, one record pushed", a.state == EnemyDllFuFugubara.S_SHOOT and a.vel.x == 0.0 and a.spr.animation == &"a001" and a.shots_requested == 1, "%s %s" % [a.state, a.shots_requested])
	var sh: DllShotFumaFugubara = a.shots[0] if a.shots.size() == 1 else null
	_check("the record builds a DllShotFumaFugubara at (x, y - 8), dir from the walker, power = ATK", sh != null and sh.position.is_equal_approx(a.position + Vector2(0, -8)) and sh.dir == 1.0 and sh.atk == float(a.atk) and sh.flags == 0x40000042)
	_step(a, 58)
	_check("1 s later it walks again", a.state == EnemyDllFuFugubara.S_SHOOT)
	_step(a, 4)
	_check("back to walking at 40", a.state == EnemyDllFuFugubara.S_WALK and a.vel.x == 40.0 and a.shots_requested == 1, "%s %s" % [a.state, a.vel])
	if sh != null:
		sh.queue_free()
	# death: hidden, effect at (x, y - 8), frees itself
	var d := _s(hit, Vector2(3200, 640), 1, t)
	_step(d, 4)
	d.kill()
	var before := root.get_child_count()
	_step(d, 1)
	_check("death: hidden, removed, effect spawned, gravity off", not d.spr.visible and d.removed and not d.terrain.gravity_on and root.get_child_count() == before + 1)
	var fx: Node = root.get_child(root.get_child_count() - 1)
	_check("effect at (x, y - 8)", fx is AnimatedSprite2D and (fx as AnimatedSprite2D).position.is_equal_approx(d.position + Vector2(0, -8)), str(fx.position))
	for i in 90:
		await physics_frame
	_check("effect frees itself", not is_instance_valid(fx) or fx.is_queued_for_deletion())
	print("fails: ", fails)
	quit(fails)
