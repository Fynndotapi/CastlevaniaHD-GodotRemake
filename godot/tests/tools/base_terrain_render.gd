# Debug render (not headless): godot --path godot --script res://tests/tools/base_terrain_render.gd -- <out dir> <class key>
# BT-2 / BT-3 (docs/ENEMY_AI.md "Base terrain per class"): a walker on the base terrain step (EnemyBase.exe_terrain) in two lanes of one stage:
# lane A walks toward a target behind a wall column and stops at it; lane B is lifted 90 px at frame 30 (and walks off the ledge if it does), falls (frame while airborne), lands and keeps walking.
# PNGs: <out dir>/<key>_wall.png, _fall.png, _landed.png. The target follows the walker at a fixed lead so the class keeps chasing.
extends SceneTree
const FLOOR := 320
const LOW := 480
const LEDGE := 640
const WALL := 160
# key -> [class, asset dir, target lead in px, (optional) feet below the exe point]
static func _kinds() -> Dictionary:
	return {
		"skeleton": [EnemySkeleton, "ya_skl", 110.0],
		"axe_knight": [EnemyAxeKnight, "axe_am", 600.0],
		"moldy_corpse": [EnemyMoldyCorpse, "matan0", 150.0],
		"glasya_labolas": [EnemyGlasyaLabolas, "grasha", 200.0],
		"mimic": [EnemyMimic, "mimi00", 150.0],
		"minotaur": [EnemyMinotaur, "mino_hd", 150.0],
		"persephone": [EnemyPersephone, "pros", 150.0],
		"yorick": [EnemyYorick, "succ", 150.0],
		"malachi": [EnemyMalachi, "evil", 150.0, 39.0],
		"zombie": [EnemyZombie, "zombi", 150.0],
		"skeleton_gunman": [EnemySkeletonGunman, "fu_sg", 150.0],
		"dead_warrior": [EnemyDeadWarrior, "halfh", 150.0, 37.0],
		"disc_armor": [EnemyDiscArmor, "disk00", 150.0],
		"lerajie": [EnemyLerajie, "snip0", 150.0],
		"mummy": [EnemyMum, "mum", 150.0],
		"succubus": [EnemySuccubus, "sakyu", 150.0],
		"eye": [EnemyEye, "eye", 150.0, 7.0],
		"une": [EnemyUne, "sf_une", 150.0, 2.0],
		"plant": [EnemyManEatingPlant, "fu_he", 150.0],
		"merman": [EnemyMerman, "fm68", 150.0],
	}
var out := "user://render"
var key := ""
var lane_a: Array = []   # [enemy, target, facing]
var lane_b: Array = []
var stage := Node2D.new()
var f := 0
var fell := false
var land_at := -1
var air_f := 0

func _init() -> void:
	SePlayer.enabled = false
	var a := OS.get_cmdline_user_args()
	out = a[0]
	key = a[1]
	var bg := ColorRect.new()
	bg.color = Color(0.5, 0.5, 0.5)
	bg.size = Vector2(4000, 4000)
	bg.position = Vector2(-2000, -2000)
	bg.z_index = -4000
	root.add_child(bg)
	stage.scale = Vector2(1.4, 1.4)
	stage.position = Vector2(0, -230 * 1.4)
	root.add_child(stage)
	var hit := _map()
	_draw_map()
	lane_a = _spawn(key, hit, Vector2(240, FLOOR - _feet()), -1)
	lane_b = _spawn(key, hit, Vector2(480, FLOOR - _feet()), 1)

func _feet() -> float:
	var k: Array = _kinds()[key]
	return k[3] if k.size() > 3 else 0.0

func _map() -> StageHit:
	var h := StageHit.new()
	h.w = 100
	h.h = 40
	h.data.resize(h.w * h.h * 2)
	for tx in h.w:
		for ty in h.h:
			var t := 0
			if ty == FLOOR >> 4 and tx < LEDGE >> 4: t = 3
			if ty >= LOW >> 4 and tx >= LEDGE >> 4: t = 3
			if tx == WALL >> 4 and ty >= (FLOOR - 80) >> 4 and ty < FLOOR >> 4: t = 3
			h.data[(ty * h.w + tx) * 2 + 1] = t
	return h

func _draw_map() -> void:
	for r in [Rect2(0, FLOOR, LEDGE, 16), Rect2(LEDGE, LOW, 400, 16), Rect2(WALL, FLOOR - 80, 16, 80)]:
		var c := ColorRect.new()
		c.color = Color(0.3, 0.3, 0.3)
		c.position = r.position
		c.size = r.size
		c.z_index = -3999
		stage.add_child(c)

func _spawn(key: String, hit: StageHit, at: Vector2, face: int) -> Array:
	var kind: Array = _kinds()[key]
	var t := Node2D.new()
	stage.add_child(t)
	var e: EnemyBase = kind[0].new()
	e.position = at
	e.facing = face
	e.hit = hit
	e.is_solid = hit.point
	if "spawn_bone" in e:
		e.spawn_bone = func(b) -> void: b.queue_free()
	if "floor_below" in e:
		e.floor_below = func(p: Vector2, length: float) -> bool: return hit.solid(int(p.x), int(p.y) + 1) or hit.solid(int(p.x), int(p.y) + int(length))
	stage.add_child(e)
	var dir: String = "res://assets/enemies/" + kind[1]
	e.setup(dir, JSON.parse_string(FileAccess.get_file_as_string(dir + "/enemy.json")), t)
	return [e, t, face]

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [out, n])

func _physics_process(_d: float) -> bool:
	f += 1
	for lane in [lane_a, lane_b]:
		var e: EnemyBase = lane[0]
		lane[1].position = e.position + Vector2(_kinds()[key][2] * lane[2], -20.0)
		if "throw_dist" in e:
			e.throw_dist = 4.0   # the skeleton keeps walking (no throw / retreat)
	var b: EnemyBase = lane_b[0]
	if f == 30:
		b.position.y -= 90.0   # knocked up: a fall for the walkers that turn at ledges
		b.vel = Vector2.ZERO
	air_f = air_f + 1 if b.exe_terrain.in_air else 0
	if not fell and air_f == 8:
		fell = true
		_snap(key + "_fall")
		print(key, " fall at frame ", f, " pos ", b.position)
	if fell and land_at < 0 and not b.exe_terrain.in_air:
		land_at = f + 40
		print(key, " landed at frame ", f, " pos ", b.position)
	if f == land_at:
		_snap(key + "_landed")
	if f == 1500:
		_snap(key + "_wall")
		print(key, " wall lane x ", lane_a[0].position.x, " (wall at ", WALL, ")")
		return true
	return false
