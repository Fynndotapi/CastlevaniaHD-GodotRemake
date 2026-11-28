# Headless test: godot --headless --path godot --script res://tests/characters/water_test.gd   (docs/roadmap/M1/76, docs/gimmicks/sluice.md "Water volumes")
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	var hit := StageHit.load_bin("res://assets/stage00/stage00_00_hit.bin")
	var so := StageObjects.new()
	root.add_child(so)
	so.setup(hit, "00_00", [])
	var water: GimmickSluiceWater = so.nodes_by_index[52]
	var lever: LeverSwitch = so.nodes_by_index[50]
	_check("one water body registered", so.waters.size() == 1)
	_check("pool A is full at start", water.is_water(Vector2(1200, 1420)) and water.is_water(Vector2(1300, 1560)))
	_check("outside the pool is dry", not water.is_water(Vector2(1100, 1500)) and not water.is_water(Vector2(1200, 1400)) and not water.is_water(Vector2(1200, 1570)))
	_check("lower room B is dry at start", not water.is_water(Vector2(1500, 1890)))
	for i in 30: await physics_frame   # Mermen spawned in water enter the swim state after the first walk think (takes up to ~0.3 s since the Merman routines rebuild 251a4f1 / 17b7409; 3 frames before)
	var mermen := 0
	var swimming := 0
	for e in so.static_enemies:
		if e is EnemyMerman:
			mermen += 1
			if e.state == EnemyMerman.A_SWIM: swimming += 1
	_check("6 mermen, the 2 spawned in the pool swim, 4 on the lower floor walk", mermen == 6 and swimming == 2, "m=%d s=%d" % [mermen, swimming])
	lever.message()
	for i in 27: await physics_frame
	_check("draining", water.state == 2)
	for i in 150: await physics_frame
	_check("mid drain: surface moved down", water.level < 0.7 and water.level > 0.0 and not water.is_water(Vector2(1200, 1450)) and water.is_water(Vector2(1200, 1560)), "lv=%.2f" % water.level)
	_check("mid drain: B is filling", water.fill > 0.3 and water.is_water(Vector2(1500, 1900)) and not water.is_water(Vector2(1500, 1780)), "fill=%.2f" % water.fill)
	for i in 250: await physics_frame
	_check("drained: A dry, B full", water.level == 0.0 and not water.is_water(Vector2(1200, 1560)) and water.fill == 1.0 and water.is_water(Vector2(1500, 1780)))
	_check("room B floor line counts as water (Mermen stand on y 1904)", water.is_water(Vector2(1500, 1904)) and not water.is_water(Vector2(1500, 1905)))
	_check("drained pool A has no water, even on its floor line", not water.is_water(Vector2(1200, 1568)))
	for i in 60: await physics_frame
	var in_b_swim := 0
	var in_a_walk := 0
	for e in so.static_enemies:
		if e is EnemyMerman and not e.removed:
			if e.position.x >= 1296 and e.position.y > 1700 and e.state == EnemyMerman.A_SWIM: in_b_swim += 1
			if e.position.y < 1700 and e.state != EnemyMerman.A_SWIM: in_a_walk += 1
	_check("the 4 Mermen in the flooded room B swim", in_b_swim >= 4, str(in_b_swim))
	_check("the 2 Mermen of drained pool A stop swimming (walk / fall)", in_a_walk == 2, str(in_a_walk))
	var floor_ok := true
	for e in so.static_enemies:
		if e is EnemyMerman and e.position.y > 1904.5: floor_ok = false
	_check("swimmers never sink into the floor", floor_ok)
	print("water_test: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(1 if fails else 0)
