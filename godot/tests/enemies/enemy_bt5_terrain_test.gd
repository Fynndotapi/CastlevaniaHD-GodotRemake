# Headless test: godot --headless --path godot --script res://tests/enemies/enemy_bt5_terrain_test.gd
# BT-5 (docs/ENEMY_AI.md "Base terrain per class"): the non-movers register their Init probes so a spawn above a floor falls and lands under the base gravity.
# Peeping Eye (0x822cc198): rect (-7, -7, 7, 7) unless param 2, param 1 clears the probes and +0x11d in its dormant state 0 (0x822cc4a8).
# Une (0x82354b68): bud box with top / bottom - 1. Man-eating Plant (0x8235a178): bulb box with top / bottom - 28; a side-foot landing (+0x114) clears the probes (0x8235ab50).
extends SceneTree
var th := TestHarness.new(self)
const FLOOR := 320

func _make(cls: GDScript, dir: String, at: Vector2, target: Node2D, hit: StageHit, param := 0) -> EnemyBase:
	var e: EnemyBase = cls.new()
	e.position = at
	e.hit = hit
	e.is_solid = hit.point
	if "param" in e:
		e.param = param
	root.add_child(e)
	var p := "res://assets/enemies/" + dir
	e.setup(p, JSON.parse_string(FileAccess.get_file_as_string(p + "/enemy.json")), target)
	return e

func _fall(e: EnemyBase, label: String, feet: float) -> void:
	var air := 0
	for i in 240:
		await physics_frame
		if e.exe_terrain.in_air:
			air += 1
		elif air > 5:
			break
	var t: EnemyTerrain = e.exe_terrain
	th.check("%s: fell under the base gravity and landed (feet %.1f below the point)" % [label, feet], air > 5 and not t.in_air and absf(e.position.y + feet - float(FLOOR)) < 2.5 and e.vel.y == 0.0, "air %d y %.2f vy %.2f" % [air, e.position.y, e.vel.y])

func _eye(hit: StageHit, target: Node2D) -> void:
	var e: EnemyEye = _make(EnemyEye, "eye", Vector2(400, FLOOR - 7 - 70), target, hit, 0)
	await physics_frame
	var t: EnemyTerrain = e.exe_terrain
	await th.wait_until(func(): return t.registered, 10, "eye probes")
	th.check("eye param 0: Init rect (-7, -7, 7, 7): 3 feet, head, walls", t.registered and t.n_feet == 3 and t.n_heads == 1 and t.n_walls >= 1 and t.feet[0].y == 6.0 and t.heads[0].y == -6.0, "%s" % [t.feet])
	await _fall(e, "eye param 0", 7.0)
	e.queue_free()
	var e1: EnemyEye = _make(EnemyEye, "eye", Vector2(400, FLOOR - 7 - 70), target, hit, 1)
	await physics_frame
	await physics_frame
	var t1: EnemyTerrain = e1.exe_terrain
	th.check("eye param 1: dormant state 0 clears +0x11d, +0x125 and the counts", not t1.registered and not t1.gravity_on and t1.n_feet == 0 and t1.n_heads == 0 and t1.n_walls == 0)
	var y1 := e1.position.y
	for i in 30:
		await physics_frame
	th.check("eye param 1: no probes, no fall", e1.position.y == y1, "%.2f" % e1.position.y)
	e1.queue_free()
	var e2: EnemyEye = _make(EnemyEye, "eye", Vector2(400, FLOOR - 70), target, hit, 2)
	await physics_frame
	th.check("eye param 2: Init registers nothing", not e2.exe_terrain.registered and e2.exe_terrain.n_feet == 0)
	e2.queue_free()

func _une(hit: StageHit, target: Node2D) -> void:
	var u: EnemyUne = _make(EnemyUne, "sf_une", Vector2(400, FLOOR - 70), target, hit)
	await physics_frame
	var t: EnemyTerrain = u.exe_terrain
	th.check("une: Init probes from the bud box (3 feet, head), gravity on", t.registered and t.n_feet == 3 and t.n_heads == 1 and t.gravity_on, "%d %s" % [t.n_feet, t.feet])
	var fy: float = t.feet[0].y
	await _fall(u, "une", fy + 1.0)
	u.queue_free()

func _plant(hit: StageHit, target: Node2D) -> void:
	var p: EnemyManEatingPlant = _make(EnemyManEatingPlant, "fu_he", Vector2(400, FLOOR - 70), target, hit)
	await physics_frame
	var t: EnemyTerrain = p.exe_terrain
	th.check("plant: Init probes from the bulb box + (0, -28), gravity on", t.registered and t.n_feet == 3 and t.n_heads == 1 and t.gravity_on, "%d %s" % [t.n_feet, t.feet])
	var fy: float = t.feet[0].y
	await _fall(p, "plant", fy + 1.0)
	t.edge = true   # a landing found by a side foot (+0x114)
	await physics_frame
	th.check("plant: +0x114 set -> the next Think clears +0x125 and the counts", not t.registered and t.n_feet == 0 and t.n_heads == 0 and t.n_walls == 0)
	p.queue_free()

func _init() -> void:
	SePlayer.enabled = false
	var hit := TestHarness.flat_floor(FLOOR, 60)
	var target := Node2D.new()
	target.position = Vector2(5000, FLOOR)
	root.add_child(target)
	await _eye(hit, target)
	await _une(hit, target)
	await _plant(hit, target)
	th.finish()
