# Headless test: godot --headless --path godot --script res://tests/enemies/merman_splash_test.gd
# Merman water splash 0x8223dd90 (docs/enemies/fm68.md, Actions "Splash"): 2 columns + 5 droplets, frames, placement, volume follow, life, free.
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _frames(w: WaterSplash) -> Array:
	return w.cols.map(func(c): return int(c.frame))

func _init() -> void:
	SePlayer.enabled = false
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	# type 2 (no water manager): frames 0xa3 / 0xa4 alternating, x - 2 / x + 2, life 0.4, y = the stored surface
	var w2 := WaterSplash.spawn(root, 100.0, 2, 208.0, Callable(), rng)
	var f2 := _frames(w2)
	_check("type 2: 2 columns, frames 0xa3 + 0xa4", w2.cols.size() == 2 and f2.has(0xa3) and f2.has(0xa4), str(f2))
	_check("type 2: columns at x - 8 s + 16 s i (s 0.25)", is_equal_approx(w2.cols[0].x, 98.0) and is_equal_approx(w2.cols[1].x, 102.0))
	_check("type 2: 5 droplets at x + 16 s' - 6.4 s' i (s' 0.5)", w2.drops.size() == 5 and is_equal_approx(w2.drops[0].x, 108.0) and is_equal_approx(w2.drops[4].x, 108.0 - 12.8))
	_check("type 2: life 0.4, droplet speed 10..20", w2.cols.all(func(c): return is_equal_approx(c.life, 0.4)) and w2.drops.all(func(d): return d.speed >= 10.0 and d.speed <= 20.0 and is_equal_approx(d.life, 0.4)))
	_check("droplet angles -(0.785 + 0.314 i + [0, 0.157])", range(5).all(func(i): var a: float = -w2.drops[i].angle; return a >= 0.785 + 0.314 * i - 0.0001 and a <= 0.785 + 0.314 * i + 0.157 + 0.0001))
	_check("layer 5: columns in front of droplets", w2.cols[0].spr.z_index == DrawOrder.FRONT + 1 and w2.drops[0].spr.z_index == DrawOrder.FRONT)
	await physics_frame
	await physics_frame
	_check("first update: all pieces started (state 3), drawn", w2.started and w2.cols.all(func(c): return c.state == 3) and w2.drops.all(func(d): return d.state == 3) and w2.cols[0].spr.visible)
	_check("column drawn at (int x, stored y)", w2.cols[0].spr.position == Vector2(98, 208))
	var sy0: float = w2.cols[0].sy
	for i in 6: await physics_frame
	_check("column grows in phase 3", w2.cols[0].sy > sy0, "%f -> %f" % [sy0, w2.cols[0].sy])
	_check("droplets fly up", w2.drops.all(func(d): return d.rel.y < 0.0), str(w2.drops.map(func(d): return snappedf(d.rel.y, 0.01))))
	for i in 30: await physics_frame
	_check("type 2: freed after its 0.4 s life", not is_instance_valid(w2))
	# type 0 with the manager's volumes: frames 0x9f / 0xa0, life 0.8, column y = volume top + 1 (one volume) / + 2 (both)
	var vols := [Rect2(0, 300, 400, 100), null]
	var rects := func() -> Array: return vols
	var w0 := WaterSplash.spawn(root, 200.0, 0, 0.0, rects, rng)
	var f0 := _frames(w0)
	_check("type 0: frames 0x9f + 0xa0, life 0.8", f0.has(0x9f) and f0.has(0xa0) and w0.cols.all(func(c): return is_equal_approx(c.life, 0.8)), str(f0))
	_check("type 0: x - 8 / x + 8, droplets from x + 32 by 12.8", is_equal_approx(w0.cols[0].x, 192.0) and is_equal_approx(w0.cols[1].x, 208.0) and is_equal_approx(w0.drops[0].x, 232.0) and is_equal_approx(w0.drops[1].x, 219.2))
	await physics_frame
	_check("type 0: column on the volume top + 1", w0.cols[0].spr.position.y == 301.0, str(w0.cols[0].spr.position))
	_check("type 0: droplets on the volume top", is_equal_approx(w0.drops[0].y, 300.0))
	vols[1] = Rect2(0, 500, 100, 50)
	await physics_frame
	_check("both volumes: type 0 column on top + 2", w0.cols[0].spr.position.y == 302.0, str(w0.cols[0].spr.position))
	vols[0] = null
	var a0: float = w0.cols[0].alpha
	await physics_frame
	await physics_frame
	_check("volume gone: column alpha -0.05 per draw", is_equal_approx(a0 - w0.cols[0].alpha, 0.1), "%f %f" % [a0, w0.cols[0].alpha])
	for i in 60: await physics_frame
	_check("type 0: freed after its 0.8 s life", not is_instance_valid(w0))
	# type 1 (volume 1): frames 0xa1 / 0xa2, sy 1.2, life 0.5
	var w1 := WaterSplash.spawn(root, 50.0, 1, 0.0, rects, rng)
	_check("type 1: frames 0xa1 + 0xa2, sy 1.2, life 0.5", _frames(w1).has(0xa1) and _frames(w1).has(0xa2) and w1.cols.all(func(c): return is_equal_approx(c.sy, 1.2) and is_equal_approx(c.life, 0.5)))
	w1.queue_free()
	# Merman: the splash spawns at part 0 with the volume type; it outlives the merman and frees itself
	var stage := Node2D.new()
	root.add_child(stage)
	var e := EnemyMerman.new()
	e.position = Vector2(150, 360)
	e.is_solid = func(_p: Vector2) -> bool: return false
	e.is_water = func(p: Vector2) -> bool: return p.y >= 300.0
	vols[0] = Rect2(0, 300, 400, 100)   # mutate: the lambda holds the array
	vols[1] = null
	e.water_rects = rects
	var ses: Array = []
	e.on_se = func(id: int, _p: Vector2) -> void: ses.append(id)
	stage.add_child(e)
	e._splash()
	var sp: Array = stage.get_children().filter(func(c): return c is WaterSplash)
	_check("merman splash: effect at part 0 x, type 0 (pivot inside volume 0), SE 0x10", sp.size() == 1 and sp[0].type == 0 and is_equal_approx(sp[0].cols[0].x, e._pt().x - 8.0) and ses == [0x10], "%d %s %s %s" % [sp.size(), ses, sp[0].type, sp[0].cols[0].x - e._pt().x])
	e.position = Vector2(150, 250)
	e._splash()
	sp = stage.get_children().filter(func(c): return c is WaterSplash)
	_check("merman splash outside the volumes: type 2", sp.size() == 2 and sp[1].type == 2)
	e.free()
	for i in 60: await physics_frame
	_check("splashes free themselves after the merman is gone", stage.get_children().filter(func(c): return c is WaterSplash).is_empty())
	print("DONE fails=", fails)
	quit(1 if fails else 0)
