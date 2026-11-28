# Headless test: godot --headless --path godot --script res://tests/enemies/fleaman_head_probe_test.gd
# Fleaman air collision on a real StageHit (docs/enemies/nirus.md "Air collision", 2026-11-08): the probe set 0x82243b90 registers from frame 6
# box 0 (-3, -7, 5, 11) -> head at feet + (1, -17); the hop runs the base mover (vt+0x74) and the base resolve 0x82243ea8 (EnemyTerrain, gravity
# off); a head in a ceiling zeroes the vy term (0x822403e0) but not the gravity term; walls push it out (vx kept); landing = resolve's in-air flag.
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

# 40 x 30 tiles of room 1; floor rows from tile y 20 (px 320), optional ceiling row and wall column.
func _stage(ceil_ty := -1, wall_tx := -1) -> StageHit:
	var sh := StageHit.new()
	sh.w = 40; sh.h = 30
	sh.data = PackedByteArray(); sh.data.resize(sh.w * sh.h * 2)
	for ty in sh.h:
		for tx in sh.w:
			var t := 0
			if ty >= 20 or ty == ceil_ty or tx == wall_tx:
				t = 3
			sh.data[(ty * sh.w + tx) * 2] = 1
			sh.data[(ty * sh.w + tx) * 2 + 1] = t
	return sh

func _make(sh: StageHit, x: float, param := 0) -> EnemyFleaman:
	var e := EnemyFleaman.new()
	e.param = param
	e.position = Vector2(x, 320)
	e.hit = sh
	root.add_child(e)
	e.setup("res://assets/enemies/nirus", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/nirus/enemy.json")), null)
	e.on_se = func(_id: int, _p: Vector2) -> void: pass
	return e

func _init() -> void:
	SePlayer.enabled = false
	_check("head probe = feet + (1, -17)", EnemyFleaman.HEAD_PROBE == Vector2(1, -17))
	# 1. free hop on flat ground: lands back on the floor line through the resolve, x unchanged
	var a := _make(_stage(), 200.0)
	await physics_frame
	await physics_frame
	_check("probe set registered: head (1, -6) about the pivot", a.terrain.registered and a.terrain.heads[0] == Vector2(1, -6) and a.terrain.n_feet == 3, str(a.terrain.heads[0]))
	var top := 320.0
	var landed_ok := false
	var max_sink := 0.0
	for i in 200:
		await physics_frame
		top = minf(top, a.position.y)
		max_sink = maxf(max_sink, a.position.y - 320.0)
		if a.sub == 1 and a.position.y == 320.0:
			landed_ok = true
	_check("hop rises and lands on the floor line (feet = 320)", 320.0 - top > 2.0 and landed_ok, "top=%.1f" % top)
	_check("never sinks into the floor by more than one step", max_sink <= 5.0, "sink=%.2f" % max_sink)
	_check("vertical hop keeps x", absf(a.position.x - 200.0) < 0.01, str(a.position.x))
	a.queue_free()
	# 2. low ceiling: head bump zeroes the vy term, the resolve pushes the head out; the hop never passes the ceiling
	var b := _make(_stage(17), 200.0)   # ceiling tile row 17 = px 272..287: head at feet - 17 -> feet can reach 288 + 17 = 305 at most
	await physics_frame
	var btop := 320.0
	var bumped := false
	for i in 200:
		await physics_frame
		btop = minf(btop, b.position.y)
		if b.airborne and b.jump_v.y == 0.0:
			bumped = true
	_check("ceiling: vy term zeroed by the head probe", bumped)
	_check("ceiling: head stays under the ceiling row (feet >= 304)", btop >= 304.0, "top=%.1f" % btop)
	b.queue_free()
	# 3. wall: a sideways hop into a wall column is pushed back out, vx is kept (no stop)
	var c := _make(_stage(-1, 14), 218.0)   # wall tile column 14 = px 224..239; right wall probe at |left foot x| + 1 = 5 px
	await physics_frame
	c.state = EnemyFleaman.S_CHASE
	c.jump_v = Vector2(150, -450)
	c.height_class = 2
	c._set_sub(2)
	var maxx := 0.0
	for i in 40:
		await physics_frame
		maxx = maxf(maxx, c.position.x)
	_check("wall: the body never enters the wall (x + 5 < 224)", maxx + 5.0 < 224.0 + 1.0, "maxx=%.1f" % maxx)
	_check("wall: vx term kept (no stop)", c.jump_v.x == 150.0, str(c.jump_v))
	c.queue_free()
	# 4. mode 2 (state 3): waits while the point is inside a floor, then registers and hops
	var sh4 := _stage()
	var d := _make(sh4, 200.0, 2)
	d.position = Vector2(200, 340)   # point (feet - 11) = 329 + 1 inside the floor rows
	await physics_frame
	await physics_frame
	_check("mode 2 inside a floor: waits in state 3, no boxes", d.state == EnemyFleaman.S_DROP and d.boxes().is_empty(), "state=%d" % d.state)
	d.position = Vector2(200, 300)   # point 289 + 1 in the air
	await physics_frame
	_check("mode 2 free: probe set registered, state 2", d.state == EnemyFleaman.S_HOP and d.terrain.registered, "state=%d" % d.state)
	d.queue_free()
	print("DONE fails=", fails)
	quit(1 if fails else 0)
