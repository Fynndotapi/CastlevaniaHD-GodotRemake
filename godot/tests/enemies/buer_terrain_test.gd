# Headless test: godot --headless --path godot --script res://tests/enemies/buer_terrain_test.gd   (docs/enemies/buer.md "Terrain and slopes")
# Buer on the exe base collision (EnemyTerrain, Init probes foot (0, 22), walls (22, 0) / (14, 14), head (0, -22)): rolls on a tile floor, stops and
# turns at a tile wall (+0x115), and Think's landing / slope block 0x822ca190..0x822ca924 (turn on landing uphill, uphill roll x 0.8).
extends SceneTree
var fails := 0
const FLOOR_ROW := 25           # floor tiles from y 400
const FEET := 22.0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _grid() -> StageHit:
	var h := StageHit.new()
	h.w = 120
	h.h = 40
	h.data.resize(120 * 40 * 2)
	for x in 120:
		for y in 40:
			h.data[(y * 120 + x) * 2] = 0
			h.data[(y * 120 + x) * 2 + 1] = 3 if y >= FLOOR_ROW else 0
	return h

const STUB := """extends Node2D
func target_point() -> Vector2: return position + Vector2(0, -20.5)
"""

func _make(target: Node2D, x: float, g: StageHit) -> EnemyBuer:
	var m := EnemyBuer.new()
	m.position = Vector2(x, FLOOR_ROW * 16 - FEET)
	m.facing = 1
	m.hit = g
	m.staged = true
	root.add_child(m)
	m.setup("res://assets/enemies/buer", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/buer/enemy.json")), target)
	return m

func _until(cond: Callable, n: int) -> bool:
	for i in n:
		await physics_frame
		if cond.call(): return true
	return false

func _init() -> void:
	SePlayer.enabled = false
	var gs := GDScript.new()
	gs.source_code = STUB
	gs.reload()
	var p: Node2D = gs.new()
	p.position = Vector2(-3000, 0)
	root.add_child(p)
	var g := _grid()
	for y in range(FLOOR_ROW - 4, FLOOR_ROW):   # a wall at tile column 40 (x 640)
		g.set_type(40, y, 3)
	var m := _make(p, 560.0, g)
	await physics_frame
	await physics_frame
	_check("Init probes: foot (0, 22), walls (22, 0) / (14, 14), head (0, -22)", m.terrain.n_feet == 1 and m.terrain.feet[0] == Vector2(0, 22) and m.terrain.n_walls == 2 and m.terrain.walls[0] == Vector2(22, 0) and m.terrain.walls[1] == Vector2(14, 14) and m.terrain.n_heads == 1 and m.terrain.heads[0] == Vector2(0, -22), str(m.terrain.n_feet, m.terrain.feet, m.terrain.n_walls, m.terrain.walls.slice(0, 2), m.terrain.heads))
	m.wait = 0.0
	var rolling := await _until(func(): return m.state == EnemyBuer.S_ROLL, 30)
	await _until(func(): return false, 20)
	_check("rolls on the tile floor at 30 px/s, centre 22 above it", rolling and absf(m.vel.x - 30.0) < 0.01 and absf(m.position.y - (FLOOR_ROW * 16 - FEET)) < 0.5 and not m.terrain.in_air, str(m.vel, m.position))
	var turned := await _until(func(): return m.dir < 0.0, 300)
	_check("the tile wall stops it (wall probe 22 + 1 ahead) and turns it round (+0x115)", turned and m.vel.x < 0.0 and m.position.x <= 640.0 - 22.0, str(m.position.x))
	m.queue_free()
	await physics_frame
	# slope block decisions (+0x124 set, slope tile under (x, y + 22)); bit 4 = rises to the right
	var s := _make(p, 300.0, g)
	await physics_frame
	var tx := int(s.position.x) >> 4
	var ty := int(s.position.y + FEET) >> 4
	g.set_type(tx, ty, 0x45)
	s.state = EnemyBuer.S_ROLL
	s.speed = 30.0
	s.dir = 1.0
	s.vel = Vector2(30.0, 0.0)
	s.terrain.in_air = false
	s.terrain.slope = true
	s.air_latch = true
	s._slope()
	_check("landing on a bit-4 slope going right (uphill): turns round", s.dir == -1.0 and s.vel.x == -30.0 and not s.air_latch, str(s.dir, s.vel))
	s._slope()
	_check("rolling left on it (downhill): full 30 px/s", s.vel.x == -30.0)
	s.dir = 1.0
	s.vel = Vector2(30.0, 0.0)
	s._slope()
	_check("rolling right on it (uphill, state 1): unit(v) x 30 x 0.8 = 24", is_equal_approx(s.vel.x, 24.0), str(s.vel))
	s.state = EnemyBuer.S_FAST
	s.vel = Vector2(120.0, 0.0)
	s._slope()
	_check("state 3 uphill: 120 x 0.8 = 96", is_equal_approx(s.vel.x, 96.0), str(s.vel))
	s.state = EnemyBuer.S_ACCEL
	s.vel = Vector2(50.0, 0.0)
	s._slope()
	_check("other states: velocity untouched", s.vel.x == 50.0)
	g.set_type(tx, ty, 0x41)   # no bit 4: rises to the left
	s.state = EnemyBuer.S_ROLL
	s.dir = -1.0
	s.vel = Vector2(-30.0, 0.0)
	s.air_latch = true
	s._slope()
	_check("landing on a slope without bit 4 going left (uphill): turns round", s.dir == 1.0 and s.vel.x == 30.0)
	s.dir = -1.0
	s.vel = Vector2(-30.0, 0.0)
	s._slope()
	_check("rolling left on it (uphill): 24", is_equal_approx(s.vel.x, -24.0), str(s.vel))
	s.terrain.in_air = true
	s._slope()
	_check("airborne: the landing latch is set", s.air_latch)
	s.queue_free()
	print("DONE fails=", fails)
	quit(1 if fails else 0)
