# Headless test: godot --headless --path godot --script res://tests/enemies/enemy_bt6m_menace_test.gd
# BT-6m (docs/ENEMY_AI.md "Base terrain per class", docs/enemies/last.md "Terrain"): Menace on the base terrain step. +0x11d per state, feet 0x822a6688 (3 at the
# anchor contact - 1, none in the knock-back flight, stale in the jump flight), own flight velocity jv apart from vel, ray landings inside the 16 px cell lifted
# by the base collision, base fall g 3.0, whole-pixel moves while anchored.
extends SceneTree
var th := TestHarness.new(self)
const FLOOR := 1904
const DIR := "res://assets/enemies/last"

func _make(x := 2400.0, y := float(FLOOR)) -> EnemyMenace:
	var e := EnemyMenace.new()
	e.position = Vector2(x, y)
	e.hit = TestHarness.flat_floor(FLOOR, 200)
	e.is_solid = e.hit.point
	root.add_child(e)
	e.setup(DIR, JSON.parse_string(FileAccess.get_file_as_string(DIR + "/enemy.json")), null)
	e.facing = -1
	e.rng.seed = 7
	e.script_done = true
	e._ensure_init()
	e.set_physics_process(false)
	e.jp.set_physics_process(false)
	return e

func _run(e: EnemyMenace, ticks: int) -> void:
	for i in ticks:
		e._physics_process(1.0 / 60.0)
		e.jp._physics_process(1.0 / 60.0)

func _until(e: EnemyMenace, cond: Callable, n: int) -> bool:
	for i in n:
		_run(e, 1)
		if cond.call():
			return true
	return false

func _init() -> void:
	SePlayer.enabled = false
	var e := _make()
	var t: EnemyTerrain = e.exe_terrain
	th.check("g 3.0 (Init +0xe8), gravity on at the start", t.g == 3.0 and t.gravity_on)
	e.on_shake = func(_d: float, _a: Vector2, _n0: int, _n1: int) -> void: pass
	e._to(EnemyMenace.S_READY)
	_run(e, 3)
	var pose = e.jp.sk.poses[e.jp.from_pose]
	var a: int = int(pose.anchor)
	var ax := float(int(e.position.x + e.jp.joint_pos(a).x) - int(e.position.x))
	var ay := float(int(e.position.y + e.jp.joint_pos(a).y + float(pose.anchorY) * e.jp.body_scale) - 1 - int(e.position.y))
	th.check("ready pose: 3 feet (ax + {0, 16, -16}, anchor contact - 1), no walls", t.n_feet == 3 and t.feet[0] == Vector2(ax, ay) and t.feet[1] == Vector2(ax + 16.0, ay) and t.feet[2] == Vector2(ax - 16.0, ay) and t.n_walls == 0, str(t.feet))
	th.check("standing on the anchor contact: feet y -1 on whole pixel positions", ay == -1.0, str(ay))
	# jump smash
	e.position = Vector2(2400, FLOOR)
	target_far(e)
	e._to(EnemyMenace.S_JUMP)
	_until(e, func(): return e.sub == 1, 30)
	th.check("jump sub 0: gravity off, vel.x 0", not t.gravity_on and e.vel.x == 0.0)
	var feet_c: Array = t.feet.duplicate()
	_until(e, func(): return e.sub == 2, 900)
	_run(e, 6)
	th.check("jump flight: own jv, vel stays 0, feet stale (the crouch set)", e.jv.y < 0.0 and e.vel == Vector2.ZERO and t.n_feet == 3, str(e.jv, e.vel, t.n_feet))
	var landed_y := -1.0
	_until(e, func(): return e.sub == 4, 900)
	landed_y = e.position.y
	th.check("landing: the ground point is the ray hit (inside the floor cell or on it), vel 0, jv 0", landed_y >= FLOOR and landed_y < FLOOR + 16 and e.vel == Vector2.ZERO and e.jv == Vector2.ZERO, str(landed_y))
	_run(e, 1)
	th.check("sub 4: gravity on", t.gravity_on)
	_run(e, 3)
	th.check("lifted onto the surface within a few updates (0..2 px into the row)", e.position.y >= FLOOR - 0.5 and e.position.y < FLOOR + 2.5, str(e.position.y))
	# a deep landing: a ray hit 12 px inside the cell is lifted (not snapped)
	e._land(Vector2(2400, FLOOR + 12))
	th.check("deep landing keeps the ray point (no snap)", e.position.y == FLOOR + 12)
	_run(e, 3)
	th.check("deep landing lifted by the base collision to the row", e.position.y >= FLOOR - 0.5 and e.position.y < FLOOR + 2.5, str(e.position.y))
	# knock-back (from x 1900: past x 2650 the flight slows him down)
	e.position = Vector2(1900, FLOOR)
	e._to(EnemyMenace.S_READY)
	_run(e, 2)
	e._to(EnemyMenace.S_BACK_BODY)
	_run(e, 2)
	th.check("knock-back flight: gravity off, probes off, no feet", not t.gravity_on and e.probes_off and t.n_feet == 0, str(t.n_feet))
	_until(e, func(): return e.sub == 2, 600)
	_run(e, 1)
	th.check("knock-back landing: probes back, gravity still off, feet registered", not e.probes_off and not t.gravity_on and t.n_feet == 3)
	var whole := true
	var moved := false
	for i in 20:
		var x0 := e.position.x
		_run(e, 1)
		if e.sub != 2:
			break
		if e.position.x != x0:
			moved = true
		whole = whole and e.position.x == float(int(e.position.x))
	th.check("slide in whole pixels", whole and moved, str(e.position.x))
	th.check("landing lifted onto the floor row while sliding", e.position.y >= FLOOR - 0.5 and e.position.y < FLOOR + 2.5, str(e.position.y))
	_until(e, func(): return e.state == EnemyMenace.S_DOWN, 900)
	th.check("anim end: gravity on again", t.gravity_on and e.vel == Vector2.ZERO)
	# death
	e._on_death()
	_run(e, 3)
	th.check("death: gravity off every update", e.state == EnemyMenace.S_DEATH and not t.gravity_on)
	e.queue_free()
	# a drop in state 0: base gravity g 3.0, whole pixels, lands
	var d := _make(2400.0, FLOOR - 40.0)
	d._to(EnemyMenace.S_READY)
	var dt: EnemyTerrain = d.exe_terrain
	var ys: Array = []
	var seen_air := false
	for i in 90:
		_run(d, 1)
		seen_air = seen_air or dt.in_air
		ys.append(d.position.y)
	var ints := true
	for y in ys:
		ints = ints and y == float(int(y))
	th.check("40 px above the floor in state 0: falls (in air) and lands on the row", seen_air and d.position.y >= FLOOR - 0.5 and d.position.y < FLOOR + 2.5, str(d.position.y))
	th.check("the fall moves whole pixels (the fraction is dropped each Think)", ints, str(ys.slice(0, 12)))
	th.finish()

func target_far(e: EnemyMenace) -> void:
	e.target_pt = Vector2(1800, FLOOR)
