# Headless test: godot --headless --path godot --script res://tests/enemies/enemy_bt6b_troop_test.gd
# BT-6 (docs/ENEMY_AI.md "Base terrain per class", docs/enemies/troop.md "Base collision"): the Gurkha Master registers 3 floor probes (anchor foot - 1, x 0 / +8 / -8)
# and, while |vel.x| > 1e-5, 5 wall probes (8, -16 .. -72) at the end of every Think (0x82367848); the base collision gives the fall (00_05 places two 34 px above
# the floor), the landing and the wall push-out. No own floor / wall code.
extends SceneTree
var th := TestHarness.new(self)
const DIR := "res://assets/enemies/troop"
const FLOOR := 304

func _world() -> StageHit:
	var h := StageHit.new()
	h.w = 200
	h.h = (FLOOR >> 4) + 8
	h.data.resize(h.w * h.h * 2)
	for tx in h.w:
		for ty in range(FLOOR >> 4, h.h):
			h.data[(ty * h.w + tx) * 2 + 1] = 3
	return h

func _mk(x: float, y: float, face: int, world: StageHit) -> EnemyGurkhaMaster:
	var e := EnemyGurkhaMaster.new()
	e.position = Vector2(x, y)
	e.facing = face
	e.hit = world
	e.is_solid = world.point
	e.on_se = func(_id: int, _p: Vector2) -> void: pass
	root.add_child(e)
	e.setup(DIR, JSON.parse_string(FileAccess.get_file_as_string(DIR + "/enemy.json")), null)
	return e

func _init() -> void:
	SePlayer.enabled = false
	var e := _mk(400.0, FLOOR - 34.0, 1, _world())   # 00_05 x 1116 / 1416: 34 px above the floor
	await th.step(3)
	var t: EnemyTerrain = e.exe_terrain
	th.check("3 feet (0, -1) (8, -1) (-8, -1), no walls while still", t.n_feet == 3 and t.feet[0] == Vector2(0, -1) and t.feet[1] == Vector2(8, -1) and t.feet[2] == Vector2(-8, -1) and t.n_walls == 0, str(t.feet))
	var landed: bool = await th.wait_until(func() -> bool: return not t.in_air and e.position.y > FLOOR - 0.5, 120)
	th.check("34 px above the floor: falls under the base gravity and lands (1..2 px into the row)", landed and e.position.y - FLOOR < 2.5, "y %.2f" % e.position.y)
	e._enter(EnemyGurkhaMaster.S_FWD)
	await th.wait_until(func() -> bool: return t.n_walls > 0, 30)
	th.check("moving: 5 wall probes (8, -16) .. (8, -72)", t.n_walls == 5 and t.walls[0] == Vector2(8, -16) and t.walls[4] == Vector2(8, -72), str(t.walls.slice(0, t.n_walls)))
	e.queue_free()
	for face in [1, -1]:
		var w := _world()
		for ty in range(0, FLOOR >> 4):
			w.data[(ty * w.w + 40) * 2 + 1] = 3   # a wall column at x 640..655
		var x0 := 600.0 if face == 1 else 700.0
		var k := _mk(x0, FLOOR, face, w)
		await th.step(3)
		k._enter(EnemyGurkhaMaster.S_FWD)
		await th.wait_seconds(6.0)
		var gap := (640.0 - k.position.x) if face == 1 else (k.position.x - 656.0)
		th.check("facing %d: the walk is stopped by the wall push-out (gap %.1f, moved %.1f)" % [face, gap, k.position.x - x0], absf(k.position.x - x0) > 1.0 and gap > 0.0 and gap < 20.0)
		k.queue_free()
	th.finish()
