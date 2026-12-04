# Headless test: godot --headless --path godot --script res://tests/enemies/enemy_asyu_terrain_test.gd
# BT-6a (docs/ENEMY_AI.md, docs/enemies/asyu.md "Leap mover and terrain"): Astarte on the base terrain step. Init probe rect (-6, -56, 6, -1), +0x11d (gravity) 0 only
# from the leap launch to the landing, the landing is the base collision's in-air byte, the back line probe walks in 16 px steps, she can be hit mid-leap
# (no can-hit gate), the wall break clears the probes, a walk into a wall stops at the base push-out.
extends SceneTree
var th := TestHarness.new(self)
const FLOOR := 320
const DIR := "res://assets/enemies/boss_asyu"

func _map(wall_tx := -1) -> StageHit:
	var h := TestHarness.flat_floor(FLOOR, 100)
	if wall_tx >= 0:
		for ty in range(8, FLOOR >> 4):
			h.data[(ty * h.w + wall_tx) * 2 + 1] = 3
	return h

func _make(hit: StageHit, at: Vector2, facing := 1) -> EnemyAsyu:
	var m := EnemyAsyu.new()
	m.position = at
	m.facing = facing
	m.hit = hit
	m.is_solid = hit.point
	root.add_child(m)
	m.players = []
	m.setup(DIR, JSON.parse_string(FileAccess.get_file_as_string(DIR + "/enemy.json")), null)
	m._ensure_init()
	return m

func _probes() -> void:
	var m := _make(_map(), Vector2(500, FLOOR))
	var t: EnemyTerrain = m.exe_terrain
	th.check("uncapped mover set", t.uncapped)
	th.check("head (0, -55)", t.n_heads == 1 and t.heads[0] == Vector2(0, -55), str(t.heads[0]))
	th.check("feet (0, -2) (-6, -2) (6, -2)", t.n_feet == 3 and t.feet[0] == Vector2(0, -2) and t.feet[1] == Vector2(-6, -2) and t.feet[2] == Vector2(6, -2), str(t.feet))
	var wy := [-5, -21, -37, -53]
	var ok := t.n_walls == 4
	for i in mini(t.n_walls, 4):
		ok = ok and t.walls[i] == Vector2(6, wy[i])
	th.check("walls x 6 at y -5 -21 -37 -53", ok, str(t.walls.slice(0, t.n_walls)))
	m.queue_free()

func _back_probe() -> void:
	var m := _make(_map(26), Vector2(500, FLOOR))   # wall column x 416..431: the back line (from x = 500, step 16) first hits cell 26 at x = 420, 80 px
	m._mv._leap_start()
	th.check("back probe: hit 80 px (16 px steps) -> d = 64, vx0 = 64 x -1 x 0.7 x 2.2727", is_equal_approx(m.vel.x, -64.0 * 0.7 * 2.2727272), "vx %.3f" % m.vel.x)
	m.queue_free()
	var w := _make(_map(30), Vector2(500, FLOOR), -1)   # facing left, so the back line runs right
	w.position.x = 488.0   # start cell is the wall cell itself: distance 0 -> d = -16 (a short hop forward)
	w._mv._leap_start()
	th.check("back probe: a wall in the start cell gives d = -16 (short hop the other way)", is_equal_approx(w.vel.x, -16.0 * 0.7 * 2.2727272), "vx %.3f" % w.vel.x)
	w.queue_free()
	var f := _make(_map(), Vector2(500, FLOOR))
	f._mv._leap_start()
	th.check("no wall within 150 px: d = 150", is_equal_approx(f.vel.x, -150.0 * 0.7 * 2.2727272), "vx %.3f" % f.vel.x)
	f.queue_free()

func _leap() -> void:
	var m := _make(_map(), Vector2(500, FLOOR))
	for i in 3:
		await physics_frame
	m._go(EnemyAsyu.S_LEAP1)
	var grav_ok := true
	var air := false
	var hit_ok := false
	var landed := false
	for i in 400:
		await physics_frame
		var in_leap: bool = m.state == EnemyAsyu.S_AIR or m.state == EnemyAsyu.S_FALL
		if m.state == EnemyAsyu.S_LEAP1 or m.state == EnemyAsyu.S_LEAP2:
			grav_ok = grav_ok and m.exe_terrain.gravity_on
		if in_leap:
			air = true
			grav_ok = grav_ok and not m.exe_terrain.gravity_on
			if m.state == EnemyAsyu.S_AIR and not hit_ok:
				hit_ok = not m.has_method("hittable") and not m.hurt_boxes().is_empty()
		if m.state == EnemyAsyu.S_LAND:
			landed = true
			break
	await physics_frame   # the S_LAND entry (vx = 0) runs on the next Think
	th.check("gravity off from the launch to the landing, on in the states before / after", air and grav_ok and m.exe_terrain.gravity_on, "")
	th.check("lands through the base collision on the floor row (not in the air, vx 0)", landed and not m.exe_terrain.in_air and absf(m.position.y - float(FLOOR)) < 4.0 and m.vel.x == 0.0, "y %.2f vx %.2f in_air %s" % [m.position.y, m.vel.x, str(m.exe_terrain.in_air)])
	th.check("mid-leap: a hurt box is up and no hittable() override gates it (the exe has no can-hit gate)", hit_ok)
	m._dth._break_wall()
	th.check("the wall break clears the probes (+0x125 = 0, counts 0)", not m.exe_terrain.registered and m.exe_terrain.n_feet == 0 and m.exe_terrain.n_walls == 0 and m.exe_terrain.n_heads == 0)
	m.queue_free()

func _wall_walk() -> void:
	var w := _make(_map(30), Vector2(455, FLOOR))   # wall column x 480..495: she stops with her side probe (x + 6 + 1) in it
	for i in 3:
		await physics_frame
	w.facing = 1
	w._go(EnemyAsyu.S_LUNGE)   # the swing-A lunge (160 px/s decaying over 0.5 s = 40 px) pushes her into the wall column
	for i in 60:
		await physics_frame
	th.check("a lunge into a wall stops at the base push-out (x <= 474.0)", w.position.x > 455.0 and w.position.x <= 474.0 and absf(w.position.y - float(FLOOR)) < 2.0, "%s" % str(w.position))
	w.queue_free()

func _init() -> void:
	SePlayer.enabled = false
	_probes()
	_back_probe()
	await _leap()
	await _wall_walk()
	th.finish()
