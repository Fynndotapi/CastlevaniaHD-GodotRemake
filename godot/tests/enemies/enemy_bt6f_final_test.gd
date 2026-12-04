# Headless test: godot --headless --path godot --script res://tests/enemies/enemy_bt6f_final_test.gd
# BT-6f (docs/ENEMY_AI.md "Base terrain per class", docs/enemies/final.md "Terrain"): the Final Guard registers 3 anchor feet and, while moving, 6 walls at the
# end of every Think (0x82310530); the base collision lands, pushes out and drops it; the spawn is the 256 px ray 0x8224ecc8; the aim point is the skeleton origin.
extends SceneTree
var th := TestHarness.new(self)
const FLOOR := 320

func _world(wall_tx := -1, ledge_tx := -1) -> StageHit:
	var h := StageHit.new()
	h.w = 200
	h.h = (FLOOR >> 4) + 8
	h.data.resize(h.w * h.h * 2)
	for tx in h.w:
		if ledge_tx >= 0 and tx >= ledge_tx:
			continue
		for ty in range(FLOOR >> 4, h.h):
			h.data[(ty * h.w + tx) * 2 + 1] = 3
	if wall_tx >= 0:
		for ty in range(0, FLOOR >> 4):
			h.data[(ty * h.w + wall_tx) * 2 + 1] = 3
	return h

func _mk(x: float, y: float, world: StageHit, face := 1) -> EnemyFinalGuard:
	var e := EnemyFinalGuard.new()
	e.position = Vector2(x, y)
	e.facing = face
	e.hit = world
	e.is_solid = world.point
	e.spawn_shot = func(s) -> void: root.add_child(s)
	root.add_child(e)
	e.setup("res://assets/enemies/final00", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/final00/enemy.json")), null)
	return e

func _init() -> void:
	SePlayer.enabled = false
	var e := _mk(400.0, FLOOR, _world())
	e._ensure_init()
	await th.step(4)
	var t: EnemyTerrain = e.exe_terrain
	var a := int(e.jp.sk.poses[e.jp.from_pose].anchor)
	var jpos: Vector2 = e.jp.joint_pos(a)
	var ax := float(int(e.position.x + jpos.x) - int(e.position.x))
	var ay := float(int(e.position.y + jpos.y + float(e.jp.sk.poses[e.jp.from_pose].anchorY) * e.jp.body_scale) - 1 - int(e.position.y))
	th.check("stand: feet at (ax, ay) / +16 / -16", t.n_feet == 3 and t.feet[0] == Vector2(ax, ay) and t.feet[1] == Vector2(ax + 16.0, ay) and t.feet[2] == Vector2(ax - 16.0, ay), "%s ay %.1f" % [str(t.feet), ay])
	th.check("stand: on the floor line (0..2 px into the row), no walls", e.position.y - FLOOR < 2.5 and e.position.y >= FLOOR - 0.5 and t.n_walls == 0, "y %.2f walls %d" % [e.position.y, t.n_walls])
	th.check("aim point = position + anchor_off", e.aim_point() == e.position + e.jp.anchor_off)
	for st in [EnemyFinalGuard.S_FWD, EnemyFinalGuard.S_BACK]:
		e._go(st)
		await th.wait_until(func() -> bool: return absf(e.vel.x) > 0.0 and t.n_walls == 6, 60)
		var aoy: float = e.jp.anchor_off.y
		var want := EnemyFinalGuard.WALL_PROBES
		var ok: bool = t.n_walls == 6
		for i in 6:
			ok = ok and t.walls[i].x == want[i].x and absf(t.walls[i].y - want[i].y - aoy) < 3.0
		th.check("state %d: 6 walls (+ anchor_off.y)" % st, ok, str(t.walls.slice(0, t.n_walls)))
	e._go(EnemyFinalGuard.S_WAIT)
	await th.step(4)
	th.check("waiting: no walls", t.n_walls == 0 or absf(e.vel.x) > 0.0, str(t.n_walls))
	e.queue_free()
	# spawn: no floor within 256 px keeps the y; a floor 40 px below places on it
	var d := _mk(400.0, FLOOR - 40.0, StageHit.new())
	d.hit.w = 200
	d.hit.h = (FLOOR >> 4) + 40
	d.hit.data.resize(d.hit.w * d.hit.h * 2)
	d.spawn_pos = Vector2(400.0, FLOOR - 40.0)
	d._ensure_init()
	th.check("spawn with no floor within 256 px: the set.dat y stays", is_equal_approx(d.position.y, FLOOR - 40.0), "y %.2f" % d.position.y)
	d.queue_free()
	var f := _mk(400.0, FLOOR - 40.0, _world())
	f.spawn_pos = Vector2(400.0, FLOOR - 40.0)
	f._ensure_init()
	await th.step(4)
	th.check("spawn 40 px above a floor: ends on it after the first updates", f.position.y - FLOOR < 2.5 and f.position.y >= FLOOR - 0.5, "y %.2f" % f.position.y)
	f.position.y = FLOOR - 40.0
	var fell: bool = await th.wait_until(func() -> bool: return f.exe_terrain.in_air, 30)
	var down: bool = await th.wait_until(func() -> bool: return f.position.y > FLOOR - 0.5 and not f.exe_terrain.in_air, 240)
	th.check("40 px above: falls under the base gravity and lands", fell and down and f.position.y - FLOOR < 2.5, "y %.2f" % f.position.y)
	f.queue_free()
	# walls: forward (wall column 40 = x 640..655); the walk starts clear of it (the decision probe), then the body is moved 50 px short of it
	var k := _mk(480.0, FLOOR, _world(40), 1)
	k._ensure_init()
	await th.step(4)
	k._go(EnemyFinalGuard.S_FWD)
	await th.wait_until(func() -> bool: return absf(k.vel.x) > 0.0, 60)
	k.position.x = 590.0
	var hw: bool = await th.wait_until(func() -> bool: return k.exe_terrain.wall_hit, 120)
	await th.step(10)
	var gap := 640.0 - k.position.x
	th.check("forward into a wall: wall_hit, stopped short by the base push-out (gap %.1f)" % gap, hw and gap > 0.0 and gap < 80.0)
	k.queue_free()
	# back: facing right, walking left toward a wall column behind it (x 640..655)
	var b := _mk(800.0, FLOOR, _world(40), 1)
	b._ensure_init()
	await th.step(4)
	b._go(EnemyFinalGuard.S_BACK)
	await th.wait_until(func() -> bool: return absf(b.vel.x) > 0.0, 60)
	b.position.x = 700.0
	var hb: bool = await th.wait_until(func() -> bool: return b.exe_terrain.wall_hit, 120)
	await th.step(10)
	th.check("back toward a wall: wall_hit, stopped (x %.1f)" % b.position.x, hb and b.position.x >= 656.0)
	b.queue_free()
	# ledge: over a gap in the floor the body is in the air and falls
	var l := _mk(560.0, FLOOR, _world(-1, 40), 1)
	l._ensure_init()
	await th.step(4)
	l.position.x = 700.0
	var air: bool = await th.wait_until(func() -> bool: return l.exe_terrain.in_air, 30)
	th.check("over a floor gap: in the air under the base gravity", air and l.position.y > FLOOR - 0.5, "y %.1f" % l.position.y)
	l.queue_free()
	th.finish()
