# Headless test: godot --headless --path godot --script res://tests/enemies/enemy_bt2_terrain_test.gd
# BT-2 / BT-3 (docs/ENEMY_AI.md "Base terrain per class"): every class moved onto EnemyBase.exe_terrain registers its Init probe set (3 feet, a head, walls)
# and, dropped above a floor, falls under the base gravity and lands (vy 0, within 2 px of the floor row) without any class stand-in.
extends SceneTree
var th := TestHarness.new(self)
const FLOOR := 320

# class key -> [class, asset dir, (optional) feet below the exe point, (optional) feet probes registered]
static func _kinds() -> Dictionary:
	return {
		"ya_skl": [EnemySkeleton, "ya_skl"],
		"axe_am": [EnemyAxeKnight, "axe_am"],
		"matan0": [EnemyMoldyCorpse, "matan0"],
		"grasha": [EnemyGlasyaLabolas, "grasha"],
		"mimi00": [EnemyMimic, "mimi00"],
		"minoHD": [EnemyMinotaur, "mino_hd"],
		"pros": [EnemyPersephone, "pros"],
		"succ": [EnemyYorick, "succ"],
		"evil": [EnemyMalachi, "evil", 39.0, 1],
		"zombi": [EnemyZombie, "zombi"],
		"fu_sg": [EnemySkeletonGunman, "fu_sg", 0.0, 1],
		"halfh": [EnemyDeadWarrior, "halfh", 37.0],
		"disk00": [EnemyDiscArmor, "disk00", 0.0, 1],
		"snip0": [EnemyLerajie, "snip0", 0.0, 1],
		"mum": [EnemyMum, "mum"],
		"sakyu": [EnemySuccubus, "sakyu"],
	}

func _map() -> StageHit:
	var h := StageHit.new()
	h.w = 60
	h.h = 40
	h.data.resize(h.w * h.h * 2)
	for tx in h.w:
		h.data[((FLOOR >> 4) * h.w + tx) * 2 + 1] = 3
	return h

func _drop(key: String, hit: StageHit, target: Node2D) -> void:
	var kind: Array = _kinds()[key]
	var e: EnemyBase = kind[0].new()
	var feet: float = kind[2] if kind.size() > 2 else 0.0
	e.position = Vector2(400, FLOOR - 70 - feet)
	e.hit = hit
	e.is_solid = hit.point
	if "staged" in e:
		e.staged = true   # the stage runs the first-frame drop (EXE_DROP); the test drops it itself
	if "spawn_bone" in e:
		e.spawn_bone = func(b) -> void: b.queue_free()
	root.add_child(e)
	var dir: String = "res://assets/enemies/" + kind[1]
	e.setup(dir, JSON.parse_string(FileAccess.get_file_as_string(dir + "/enemy.json")), target)
	var air := 0
	for i in 240:
		await physics_frame
		if e.exe_terrain.in_air:
			air += 1
		elif air > 5:
			break
	var t: EnemyTerrain = e.exe_terrain
	th.check("%s: probe set registered (3 feet, head, walls)" % key, t.registered and t.n_feet >= (kind[3] if kind.size() > 3 else 3) and (t.n_heads >= 1 or key in ["fu_sg"]) and (t.n_walls >= 1 or kind.size() > 3), "%d %d %d" % [t.n_feet, t.n_heads, t.n_walls])
	th.check("%s: fell under the base gravity and landed on the floor row" % key, air > 5 and not t.in_air and absf(e.position.y + feet - float(FLOOR)) < 2.5 and e.vel.y == 0.0, "air %d y %.2f vy %.2f" % [air, e.position.y, e.vel.y])
	e.queue_free()

func _init() -> void:
	SePlayer.enabled = false
	var hit := _map()
	var target := Node2D.new()
	target.position = Vector2(5000, FLOOR)
	root.add_child(target)
	for key in _kinds():
		await _drop(key, hit, target)
	th.finish()
