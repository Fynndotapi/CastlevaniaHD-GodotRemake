# Headless test: godot --headless --path godot --script res://tests/enemies/enemy_bt2f_terrain_test.gd
# BT-0 / BT-2f (docs/ENEMY_AI.md, docs/enemies/frank.md "Leap mover and terrain"): the Creature registers the Init probe rect (-12, -88, 12, 0), falls under the base
# gravity off a ledge, stops at a wall, and the leap is vel writes only: gravity off from the take-off to the timed landing, phase gravities 480 / 240 / 3000,
# the clock ends it at 0.9 s + the land time of the 16 px line probe, a wall / ceiling pushes out through the base collision, the afterimage trail lives in S_AIR.
extends SceneTree
var th := TestHarness.new(self)
const FLOOR := 320

func _map(floor_to := 100, wall_tx := -1, ceil_row := -1) -> StageHit:
	var h := TestHarness.flat_floor(FLOOR, 100)
	for tx in range(floor_to, h.w):
		h.data[((FLOOR >> 4) * h.w + tx) * 2 + 1] = 0
	if wall_tx >= 0:
		for ty in range(8, FLOOR >> 4):
			h.data[(ty * h.w + wall_tx) * 2 + 1] = 3
	if ceil_row >= 0:
		for tx in h.w:
			h.data[(ceil_row * h.w + tx) * 2 + 1] = 3
	return h

func _make(hit: StageHit, at: Vector2, facing := 1) -> EnemyCreature:
	var m := EnemyCreature.new()
	m.position = at
	m.facing = facing
	m.hit = hit
	m.is_solid = hit.point
	m.on_se = func(_id: int, _p: Vector2) -> void: pass
	root.add_child(m)
	m.setup("res://assets/enemies/frank", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/frank/enemy.json")), null)
	return m

func _leap(m: EnemyCreature, to_x: float) -> void:
	m._ensure_init()   # Init runs before the first Think; else it would reset the state
	m.land_at = Vector2(to_x, FLOOR)
	m._go(EnemyCreature.S_JUMP)

func _probes() -> void:
	var m := _make(_map(), Vector2(400, FLOOR))
	m._ensure_init()
	var t: EnemyTerrain = m.exe_terrain
	th.check("uncapped mover set", t.uncapped)
	th.check("head (0, -87)", t.n_heads == 1 and t.heads[0] == Vector2(0, -87), str(t.heads[0]))
	th.check("feet (0, -1) (-12, -1) (12, -1)", t.n_feet == 3 and t.feet[0] == Vector2(0, -1) and t.feet[1] == Vector2(-12, -1) and t.feet[2] == Vector2(12, -1), str(t.feet))
	var wy := [-4, -20, -36, -52, -68, -84]
	var ok := t.n_walls == 6
	for i in mini(t.n_walls, 6):
		ok = ok and t.walls[i] == Vector2(12, wy[i])
	th.check("walls x 12 at y -4 .. -84 (6)", ok, str(t.walls.slice(0, t.n_walls)))
	m.queue_free()

func _ledge_and_wall() -> void:
	var m := _make(_map(25), Vector2(400, FLOOR))   # floor ends at x = 400
	m._ensure_init()   # Init (-> idle) before the state is set
	m._go(EnemyCreature.S_FWD)
	var fell: bool = await th.wait_until(func() -> bool: return m.exe_terrain.in_air and m.position.y > FLOOR + 4, 120)
	th.check("walks off a ledge and falls under the base gravity", fell, "y %.1f" % m.position.y)
	m.queue_free()
	var w := _make(_map(100, 30), Vector2(455, FLOOR))
	w._ensure_init()
	w._go(EnemyCreature.S_FWD)
	for i in 100:
		await physics_frame
	th.check("walk into a wall stops at the base push-out (x < 468.5)", w.position.x > 455.0 and w.position.x <= 468.5, "x %.2f" % w.position.x)
	w.queue_free()

func _leap_arc() -> void:
	var m := _make(_map(), Vector2(400, FLOOR))
	await physics_frame
	_leap(m, 300.0)
	var vy5 := INF
	var vy9 := INF
	var grav_off := true
	var trail_seen := false
	var t_land := -1.0
	var air_frames := 0
	for i in 400:
		await physics_frame
		if m.state == EnemyCreature.S_AIR:
			air_frames += 1
			grav_off = grav_off and not m.exe_terrain.gravity_on
			trail_seen = trail_seen or (m.trail != null and m.trail.shown)
			if vy5 == INF and m.t >= 0.5:
				vy5 = m.vel.y
			if m.t < 0.9:
				vy9 = m.vel.y   # the last update before the 3000 phase
		elif m.state == EnemyCreature.S_LAND:
			t_land = float(i)
			break
	th.check("vy ~ 0 at t = 0.5 (240 - 480 x 0.5)", absf(vy5) < 12.0, "vy %.2f" % vy5)
	th.check("vy ~ 96 at t = 0.9 (0 + 240 x 0.4)", absf(vy9 - 96.0) < 12.0, "vy %.2f" % vy9)
	th.check("gravity off through the leap, on after", grav_off and m.exe_terrain.gravity_on, "")
	var land_t := m.land_t
	await physics_frame   # the S_LAND entry runs on the next Think
	th.check("the leap ended at 0.9 s + land_t (> 0 from the line probe)", t_land > 0.0 and land_t > 0.0 and land_t < 0.2, "land_t %.4f" % land_t)
	th.check("trail made in S_AIR, freed at the landing", trail_seen and m.trail == null)
	th.check("lands on the floor row (base collision, x moved toward the spot)", absf(m.position.y - float(FLOOR)) < 3.0 and m.position.x < 380.0, str(m.position))
	m.queue_free()

func _leap_contacts() -> void:
	var w := _make(_map(100, 18), Vector2(400, FLOOR), -1)   # wall column x 288..303, 100 px away
	await physics_frame
	_leap(w, 200.0)
	var vx_in_wall := 0.0
	for i in 150:
		await physics_frame
		if w.position.x < 320.0 and vx_in_wall == 0.0:
			vx_in_wall = w.vel.x
	th.check("a wall mid-leap pushes out without zeroing vx", w.position.x >= 303.0 + 12.0 and vx_in_wall < 0.0, "x %.1f vx %.1f" % [w.position.x, vx_in_wall])
	w.queue_free()
	var c := _make(_map(100, -1, 12), Vector2(400, FLOOR), -1)   # a ceiling slab at y 192..207
	await physics_frame
	_leap(c, 380.0)
	var top := 9999.0
	for i in 150:
		await physics_frame
		top = minf(top, c.position.y)
	th.check("a ceiling pushes down (head below the slab)", top >= 208.0 + 86.0 and top < FLOOR - 1.0, "min y %.1f" % top)
	c.queue_free()

func _init() -> void:
	SePlayer.enabled = false
	_probes()
	await _ledge_and_wall()
	await _leap_arc()
	await _leap_contacts()
	th.finish()
