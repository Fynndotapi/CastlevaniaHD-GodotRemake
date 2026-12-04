# Headless test: godot --headless --path godot --script res://tests/enemies/enemy_bt6_terrain_test.gd
# BT-6 (docs/ENEMY_AI.md "Base terrain per class"): bosses / own-flow classes on EnemyBase.exe_terrain.
# Merman (fm68, Init 0x822df398, action setup 0x822df850): body box 0 + 3 px -> probes; every setup sets +0x11d = 1; swim clears the probes and +0x11d, leap clears the
# probes (own gravity); walk re-registers; a death while walking falls under the base gravity, a death in the water keeps flying up at -200.
extends SceneTree
var th := TestHarness.new(self)
const FLOOR := 320

func _make(cls: GDScript, dir: String, at: Vector2, target: Node2D, hit: StageHit) -> EnemyBase:
	var e: EnemyBase = cls.new()
	e.position = at
	e.hit = hit
	e.is_solid = hit.point
	root.add_child(e)
	var p := "res://assets/enemies/" + dir
	e.setup(p, JSON.parse_string(FileAccess.get_file_as_string(p + "/enemy.json")), target)
	return e

func _merman(hit: StageHit, target: Node2D) -> void:
	var m: EnemyMerman = _make(EnemyMerman, "fm68", Vector2(400, FLOOR - 90), target, hit)
	await th.wait_until(func(): return m.exe_terrain.registered, 10, "merman probes")
	var t: EnemyTerrain = m.exe_terrain
	th.check("fm68: Init probes (3 feet, head, walls) from the body box, gravity on", t.n_feet == 3 and t.n_heads == 1 and t.n_walls >= 1 and t.gravity_on, "%d %s" % [t.n_feet, t.feet])
	var air := 0
	for i in 240:
		await physics_frame
		air += 1 if t.in_air else 0
		if not t.in_air and air > 3:
			break
	th.check("fm68: lands on the floor row under the base gravity", air > 3 and not t.in_air and m.vel.y == 0.0 and absf(m.position.y - float(FLOOR)) < 3.5, "air %d y %.2f" % [air, m.position.y])
	m._set_action(EnemyMerman.A_SWIM)
	th.check("fm68: swim setup clears the probes and +0x11d", not t.registered and t.n_feet == 0 and not t.gravity_on)
	m._set_action(EnemyMerman.A_LEAP)
	th.check("fm68: leap setup: no probes, +0x11d = 1", not t.registered and t.n_feet == 0 and t.gravity_on)
	m._set_action(EnemyMerman.A_WALK)
	th.check("fm68: walk setup re-registers the probes", t.registered and t.n_feet == 3 and t.gravity_on)
	m._set_action(EnemyMerman.A_APPROACH)
	th.check("fm68: approach keeps the probes", t.registered and t.n_feet == 3)
	m.position.y -= 80.0
	m.vel = Vector2.ZERO
	m._set_action(EnemyMerman.A_DEATH)
	var y0 := m.position.y
	for i in 30:
		await physics_frame
	th.check("fm68: a death while walking leaves the probes on: the base gravity pulls it down after the -200 throw", m.vel.y > -200.0 and t.registered, "vy %.1f" % m.vel.y)
	m.queue_free()
	var s: EnemyMerman = _make(EnemyMerman, "fm68", Vector2(400, FLOOR - 90), target, hit)
	await physics_frame
	s._set_action(EnemyMerman.A_SWIM)
	s._set_action(EnemyMerman.A_DEATH)
	for i in 30:
		await physics_frame
	th.check("fm68: a death in swim keeps flying up at -200 (no base gravity)", s.vel.y == -200.0 and not s.exe_terrain.registered, "vy %.1f" % s.vel.y)
	s.queue_free()

func _brauner(hit: StageHit) -> void:
	var b := EnemyBrauner.new()
	b.position = Vector2(400, FLOOR - 120)
	b.hit = hit
	b.is_solid = hit.point
	root.add_child(b)
	b.setup("res://assets/enemies/brau00", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/brau00/enemy.json")), null)
	await physics_frame
	var t: EnemyTerrain = b.exe_terrain
	th.check("brau: state 0 registers the frame 0 box probes with gravity", b.state == EnemyBrauner.S_WAIT and t.registered and t.n_feet == 3 and t.gravity_on, "%d %s" % [t.n_feet, t.feet])
	var air := 0
	for i in 240:
		await physics_frame
		air += 1 if t.in_air else 0
		if not t.in_air and air > 3:
			break
	var fy: float = t.feet[0].y
	th.check("brau: stands on the floor under the base gravity (feet %.0f)" % fy, not t.in_air and absf(b.position.y + fy + 1.0 - float(FLOOR)) < 3.0 and b.vel.y == 0.0, "air %d y %.2f" % [air, b.position.y])
	b.state = EnemyBrauner.S_HOVER
	b.sub = 0
	await physics_frame
	th.check("brau: any other state clears +0x11d, +0x125 and the counts", not t.registered and not t.gravity_on and t.n_feet == 0 and t.n_walls == 0)
	b.state = EnemyBrauner.S_WAIT
	await physics_frame
	th.check("brau: back in state 0 it registers again", t.registered and t.gravity_on and t.n_feet == 3)
	b.queue_free()

# Dracula form 2 (x1dr01, Init 0x8227a778): foot (0, 70), walls (48, 0) (48, 16) (48, -16), gravity on; S5 switches +0x11d off while it hovers.
func _form2(hit: StageHit, target: Node2D) -> void:
	var f := DraculaForm2.new()
	f.position = Vector2(300, FLOOR - 200)
	f.facing = 1
	f.hit = hit
	f.is_solid = hit.point
	root.add_child(f)
	f.players = [target]
	var dir := "res://assets/enemies/boss_x1dr01"
	f.setup(dir, JSON.parse_string(FileAccess.get_file_as_string(dir + "/enemy.json")), target, false)
	f._ensure_init()
	f.active = true
	f.start_from(Vector2(300, FLOOR - 200), 1)   # 0x8227a110 puts P at floor - 70 (tile ray), then Init registers the probes
	var t: EnemyTerrain = f.exe_terrain
	th.check("x1dr01: Init probes: foot (0, 70), walls (48, 0) (48, 16) (48, -16), gravity on", t.registered and t.n_feet == 1 and t.feet[0] == Vector2(0.0, 70.0) and t.n_walls == 3 and t.walls[1] == Vector2(48.0, 16.0) and t.walls[2] == Vector2(48.0, -16.0) and t.gravity_on, "%d %d" % [t.n_feet, t.n_walls])
	f.position.y -= 80.0
	var air := 0
	for i in 240:
		await physics_frame
		air += 1 if t.in_air else 0
		if not t.in_air and air > 3:
			break
	th.check("x1dr01: falls under the base gravity and lands with the feet on the floor row (P = floor - 70)", air > 3 and absf(f.position.y - float(FLOOR - 70)) < 3.0 and f.vel.y == 0.0, "air %d y %.2f" % [air, f.position.y])
	f.queue_free()

func _init() -> void:
	SePlayer.enabled = false
	var hit := TestHarness.flat_floor(FLOOR, 60)
	var target := Node2D.new()
	target.position = Vector2(5000, FLOOR)
	root.add_child(target)
	await _merman(hit, target)
	await _brauner(hit)
	await _form2(hit, target)
	th.finish()
