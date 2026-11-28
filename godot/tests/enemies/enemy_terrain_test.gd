# Headless test: godot --headless --path godot --script res://tests/enemies/enemy_terrain_test.gd
# EnemyTerrain = the exe base terrain step (mover 0x82241f10, base collision 0x82243ea8), on a floor and a wall made in an open part of 00_00.
extends SceneTree
var fails := 0
const DT := 1.0 / 60.0
func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _body(p: Vector2) -> EnemyTerrain:
	var b := EnemyTerrain.new()
	b.pos = p
	b.prev = p
	b.add_foot(Vector2(0, 49))        # contact 50 px below the object point (as Gergoth: ay - 1 - int(y))
	b.add_foot(Vector2(16, 49))
	b.add_foot(Vector2(-16, 49))
	return b

func _init() -> void:
	var hit := StageHit.load_bin("res://assets/stage00/stage00_00_hit.bin")
	# open area inside the arena (x 3200..3456, y 400..800 is air): floor row at y 640, wall column at x 3408
	for tx in range(200, 216):
		hit.set_type(tx, 40, 3)
	for ty in range(30, 40):
		hit.set_type(213, ty, 3)
	_check("the test cells are set", hit.tile_px(3250, 640) == 3 and hit.tile_px(3410, 600) == 3 and hit.tile_px(3250, 600) == 0)
	# standing: the contact row is the floor top (y 640): nothing moves, on the ground
	var b := _body(Vector2(3250.0, 590.0))
	b.resolve(hit, DT)
	_check("standing on the floor: no push, not in the air", b.pos == Vector2(3250.0, 590.0) and not b.in_air and b.foot_i == 0, str(b.pos))
	# falling: no floor below -> airborne, gravity vy += 600 dt + 0.4 T^2 (T = air time after the add)
	b = _body(Vector2(3250.0, 450.0))
	b.vel = Vector2.ZERO
	b.resolve(hit, DT)
	var want := 600.0 * DT + 0.4 * DT * DT
	_check("airborne: gravity 600 dt + 0.8 x 0.5 x T^2 (0x82244bbc)", b.in_air and absf(b.vel.y - want) < 1e-4, "vy %.5f want %.5f" % [b.vel.y, want])
	# fall onto the floor: the mover (capped) then the collision; lands with vy 0 and the contact on the floor top
	var landed := false
	for i in 120:
		b.move(DT)
		b.resolve(hit, DT)
		b.prev = b.pos
		if not b.in_air:
			landed = true
			break
	_check("falls and lands: vy 0, contact on the floor row", landed and b.vel.y == 0.0 and int(b.pos.y + 49.0) + 1 >= 640 and int(b.pos.y + 49.0) + 1 <= 641, "pos %s vy %.1f" % [b.pos, b.vel.y])
	# mover cap: 8 px per 1/60 s
	var m := EnemyTerrain.new()
	m.vel = Vector2(0.0, 900.0)
	m.move(DT)
	_check("mover caps the step at 8 px per 1/60 s (480 px/s)", absf(m.pos.y - 8.0) < 1e-4, str(m.pos))
	m.pos = Vector2.ZERO
	m.vel = Vector2(300.0, 0.0)
	m.move(DT)
	_check("below the cap the step is v dt", absf(m.pos.x - 5.0) < 1e-4, str(m.pos))
	# wall: moving right with a wall probe 42 px ahead, the wall cell at x 3408: pushed out to the last free column
	b = _body(Vector2(3370.0, 590.0))
	b.add_wall(Vector2(42, 16))
	b.vel = Vector2(200.0, 0.0)
	b.resolve(hit, DT)
	_check("wall ahead: pushed back, wall flag (+0x115)", b.wall_hit and b.pos.x < 3370.0 and int(b.pos.x + 43.0) <= 3408, "x %.2f" % b.pos.x)
	b = _body(Vector2(3300.0, 590.0))
	b.add_wall(Vector2(42, 16))
	b.vel = Vector2(200.0, 0.0)
	b.resolve(hit, DT)
	_check("no wall ahead: no push", not b.wall_hit and b.pos.x == 3300.0, "x %.2f" % b.pos.x)
	print("fails=", fails)
	quit(1 if fails > 0 else 0)
