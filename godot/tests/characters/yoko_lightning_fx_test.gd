# Headless test: godot --headless --path godot --script res://tests/characters/yoko_lightning_fx_test.gd
# Yoko 2026-11-17: HL-C1 chain (5 segments, 0.34 s), HL-S1 flicker sparks (2 frames on, >= 1 off, freed with the bolt), BS-B1 blade box centres.
extends SceneTree
var fails := 0

func _eq(n: String, a, b) -> void:
	if a != b:
		fails += 1
		print("FAIL ", n, ": ", a, " != ", b)

func _segs(world: Node) -> Array:
	return world.get_children().filter(func(c): return c is YokoChainSeg)

func _init() -> void:
	var world := Node2D.new()
	root.add_child(world)
	var l := YokoShot.new()
	l.setup_spirit(2, 1, 5.0, Vector2(100, 400), 2, 0)
	world.add_child(l)
	await physics_frame
	_eq("no chain before the launch", _segs(world).size(), 0)
	var guard := 0
	while l.state < 2 and guard < 100:
		l._physics_process(1.0 / 60.0)
		guard += 1
	var segs := _segs(world)
	_eq("HL-C1 5 segments at the launch", segs.size(), 5)
	for k in segs:
		_eq("segment frame 214..216 and fade colour", [(k as YokoChainSeg).modulate.a > 0.6, (k as YokoChainSeg).modulate.r < 0.6], [true, true])
	for i in 25:
		l._physics_process(1.0 / 60.0)
	_eq("HL-C1 still one chain (once per bolt)", _segs(world).size() <= 5, true)
	for k in segs:
		k._physics_process(1.0 / 60.0)
	for i in 21:
		for k in segs:
			if is_instance_valid(k):
				k._physics_process(1.0 / 60.0)
	await physics_frame
	await physics_frame
	_eq("HL-C1 segments freed after 0.34 s", segs.filter(func(k): return is_instance_valid(k) and not k.is_queued_for_deletion()).size(), 0)
	# HL-S1: slot cycle
	var sparks: Array = l._spark_spr
	_eq("HL-S1 20 slots", sparks.size(), 20)
	var maxrun := 0
	var run := 0
	var seen_off := false
	var lit_frames := 0
	var slot: Sprite2D = sparks[0]
	var prev := false
	var runs: Array = []
	for i in 200:
		l._spark_update(1.0 / 60.0)
		if slot.visible:
			run += 1
		elif run > 0:
			runs.append(run)
			run = 0
	runs.pop_front()   # the first run may have started before the loop
	_eq("HL-S1 every lit run is exactly 2 frames", runs.all(func(r): return r == 2), true)
	_eq("HL-S1 slot lit at least once", runs.size() > 0, true)
	var any_lit := sparks.any(func(s): return s.visible)
	var blue_seen := false
	for i in 100:
		l._spark_update(1.0 / 60.0)
		for s: Sprite2D in sparks:
			if s.visible and s.modulate.r < 0.9:
				blue_seen = true
	_eq("HL-S1 blue sparks appear", blue_seen, true)
	var sp0: Sprite2D = sparks[0]
	l.queue_free()
	await physics_frame
	await physics_frame
	_eq("HL-S1 sparks freed with the bolt", is_instance_valid(sp0), false)
	# BS-B1
	var b := YokoShot.new()
	b.setup_spirit(1, 1, 5.0, Vector2(0, 0), 4, 3)   # angle 0: axis (1, 0)
	world.add_child(b)
	await physics_frame
	b.state = 4
	b.scl = 1.0
	b.position = Vector2(0, 0)
	var bx: Array = b._ice_boxes()
	_eq("BS-B1 centres -10 / 5 / 20 along the axis", bx.map(func(r): return snappedf((r as Rect2).get_center().x, 0.01)), [-10.0, 5.0, 20.0])
	b.scl = 0.5
	bx = b._ice_boxes()
	_eq("BS-B1 centres unscaled, half scaled", [snappedf((bx[2] as Rect2).get_center().x, 0.01), (bx[0] as Rect2).size.x], [20.0, 7.0])
	print("yoko_lightning_fx_test: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(fails)
