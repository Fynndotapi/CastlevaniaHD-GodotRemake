# Headless test: godot --headless --path godot --script res://tests/enemies/enemy_bt3_terrain_test.gd
# BT-3 (docs/ENEMY_AI.md "Base terrain per class"): the state-driven +0x11d / +0x125 writes of the movers that had no terrain.
# Succubus (sakyu): the kiss hold clears the probes and gravity (0x82349da8), the release re-registers them and sets +0x11d = 1, death clears +0x125 and she
# sinks 4 px/s. Lerajie (snip0): the wall cling clears +0x11d, leaving the wall sets it again. Dead Warrior (halfh): the airborne Think tail adds 5 per update.
extends SceneTree
var th := TestHarness.new(self)
const FLOOR := 320

func _make(cls: GDScript, dir: String, at: Vector2, target: Node2D, hit: StageHit) -> EnemyBase:
	var e: EnemyBase = cls.new()
	e.position = at
	e.hit = hit
	e.is_solid = hit.point
	if "staged" in e:
		e.staged = true
	root.add_child(e)
	var p := "res://assets/enemies/" + dir
	e.setup(p, JSON.parse_string(FileAccess.get_file_as_string(p + "/enemy.json")), target)
	return e

func _succubus(hit: StageHit, target: Node2D) -> void:
	var s: EnemySuccubus = _make(EnemySuccubus, "sakyu", Vector2(400, FLOOR), target, hit)
	s.param = 1
	await th.wait_until(func(): return s.exe_terrain.registered and s.state == EnemySuccubus.WAIT, 120, "succubus awake")
	var t: EnemyTerrain = s.exe_terrain
	th.check("sakyu: Init probes registered, gravity on", t.registered and t.n_feet == 3 and t.gravity_on, "%d" % t.n_feet)
	target.position = Vector2(430, FLOOR)
	s.state = EnemySuccubus.KISS
	s.sub = 0
	await th.wait_until(func(): return s.sub == 1, 60, "kiss hold")
	th.check("sakyu: the kiss hold clears the probes and gravity", not t.registered and t.n_feet == 0 and not t.gravity_on)
	s.t = EnemySuccubus.KISS_T + 0.1
	await th.wait_until(func(): return s.sub == 2, 60, "kiss release")
	th.check("sakyu: the release re-registers the probes and sets +0x11d", t.registered and t.n_feet == 3 and t.gravity_on)
	s.kill()
	await th.wait_until(func(): return s.state == EnemySuccubus.DEAD, 60, "death")
	await physics_frame
	var y0 := s.position.y
	for i in 60:
		await physics_frame
	th.check("sakyu: death clears +0x125, she sinks 4 px/s", not t.registered and absf((s.position.y - y0) - 4.0) < 0.8, "%.2f" % (s.position.y - y0))
	s.queue_free()

func _lerajie(hit: StageHit, target: Node2D) -> void:
	var l: EnemyLerajie = _make(EnemyLerajie, "snip0", Vector2(400, FLOOR), target, hit)
	await th.wait_until(func(): return l.state == EnemyLerajie.S_IDLE and not l.exe_terrain.in_air, 120, "lerajie idle")
	th.check("snip0: gravity on at a state entry", l.exe_terrain.gravity_on)
	l._enter(EnemyLerajie.S_WALL)
	th.check("snip0: the wall cling clears +0x11d", not l.exe_terrain.gravity_on)
	l._enter(EnemyLerajie.S_JUMP_FWD)
	th.check("snip0: a jump sets +0x11d again", l.exe_terrain.gravity_on)
	l.kill()
	await th.wait_until(func(): return l.state == EnemyLerajie.S_DEATH and l.sub >= 4 and l.anim == 17, 300, "lerajie death landing")
	var y_land := l.position.y
	await physics_frame
	th.check("snip0: after the death landing gravity stays on and the body stays on the floor", l.exe_terrain.gravity_on and absf(l.position.y - y_land) < 1.0 and l.exe_terrain.air_t == 0.0, "%s %.2f" % [l.exe_terrain.gravity_on, l.position.y - y_land])
	for tx in hit.w:
		hit.data[((FLOOR >> 4) * hit.w + tx) * 2 + 1] = 0
	await physics_frame
	for i in 20:
		await physics_frame
	th.check("snip0: the floor removed under the dead body -> it falls", l.position.y > y_land + 4.0, "%.2f" % (l.position.y - y_land))
	l.queue_free()

func _warrior(hit: StageHit, target: Node2D) -> void:
	var w: EnemyDeadWarrior = _make(EnemyDeadWarrior, "halfh", Vector2(400, FLOOR - 37 - 60), target, hit)
	var vy := []
	for i in 12:
		await physics_frame
		vy.append(w.vel.y)
	var steps := 0
	for i in range(1, vy.size()):
		if vy[i] > vy[i - 1] + 5.0:   # base gravity (>= 10 px/s per update at g 1) plus the +5 tail: a step above the base alone
			steps += 1
	th.check("halfh: airborne velocity grows faster than the base gravity alone (+5 per update tail)", steps >= 3, str(vy))
	w.queue_free()

func _init() -> void:
	SePlayer.enabled = false
	var hit := TestHarness.flat_floor(FLOOR, 60)
	var target := Node2D.new()
	target.position = Vector2(5000, FLOOR)
	root.add_child(target)
	await _succubus(hit, target)
	await _lerajie(hit, target)
	await _warrior(hit, target)
	th.finish()
