# Headless test: godot --headless --path godot --script res://tests/stage/stage_zone_rules_test.gd
# Stage doc 00_00 fixes 1 / 2 / 3 / 4 on the real data: zone byte 10 drop rule, respawn spot (9 picks, 64 px from a player inside, 256 px drop, picked at the removal),
# start facing from the set.dat flag, the hit map overlay (0 gives the grid back; 00_02's cell blocks over grid-solid tiles).
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _setup(id: String) -> Array:
	var dir := StageLoader.stage_dir(id)
	var hit := StageHit.load_bin(dir + "_hit.bin")
	var p := Player.new()
	p.hit = hit
	root.add_child(p)
	p.set_physics_process(false)
	var so := StageObjects.new()
	root.add_child(so)
	so.setup(hit, id, [p])
	return [hit, p, so]

func _zone(so: StageObjects, name: String, b10: int):
	for z in so.zones:
		if z.z.name == name and int(z.z.b10) == b10:
			return z
	return null

func _init() -> void:
	GameInput.setup()
	# ---- 00_00: zones, start facing
	var a := _setup("00_00")
	var hit: StageHit = a[0]
	var p: Player = a[1]
	var so: StageObjects = a[2]
	var ghost = _zone(so, "sf_bor", 0)
	var zomb = _zone(so, "zombi", 1)
	_check("00_00 has ghost zones (byte 10 = 0) and zombie zones (byte 10 = 1)", ghost != null and zomb != null)
	var keep := true
	for i in 200:
		var pt := so._zone_point(ghost.z, 512)
		if pt.y < float(ghost.z.y0) or pt.y > float(ghost.z.y1) or pt.x < float(ghost.z.x0) or pt.x > float(ghost.z.x1):
			keep = false
	_check("byte 10 clear: the raw random point stays in the rect (no drop)", keep)
	var dropped := true
	for i in 200:
		var pt := so._zone_point(zomb.z, 512)
		var px := int(pt.x)
		var py := int(pt.y)
		if not (hit.solid(px, py) and not hit.solid(px, py - 1)):
			dropped = false
	_check("byte 10 set: the point lands on a floor row (solid with free air above)", dropped)
	var fl := true
	for i in 6:
		fl = fl and so.start_facing(i) == 1
	_check("00_00 start points are all flag 1 = facing right", fl)
	# ---- respawn spot: a player inside the ghost zone -> no spot within 64 px
	var z: Dictionary = ghost.z
	var centre := Vector2((float(z.x0) + float(z.x1)) * 0.5, (float(z.y0) + float(z.y1)) * 0.5)
	p.position = centre
	var near := 0
	for i in 400:
		if so._zone_respawn_spot(z).distance_to(centre) < StageObjects.ZONE_PLAYER_CLEAR:
			near += 1
	_check("respawn spot never within 64 px of a player inside the zone", near == 0, "near=%d" % near)
	p.position = Vector2(-5000, -5000)   # outside: any spot is fine
	var spot := so._zone_respawn_spot(z)
	_check("player outside: spot inside the rect", spot.x >= float(z.x0) and spot.x <= float(z.x1) and spot.y >= float(z.y0) and spot.y <= float(z.y1))
	# the spot is picked at the removal, used at the reset
	var m = ghost.members[0]
	m.removed = true
	so._physics_process(0.016)
	_check("removal picks the spot at once", ghost.spots.has(m) and ghost.waits.has(m))
	var picked: Vector2 = ghost.spots[m]
	for i in 400:
		so._physics_process(0.016)
	_check("reset after the wait at the picked spot", not ghost.spots.has(m) and not ghost.waits.has(m) and m.spawn_pos.is_equal_approx(picked), "%s vs %s" % [m.spawn_pos, picked])
	# ---- 00_01: alternating sides, slots 0 / 2 / 4 face left
	var b := _setup("00_01")
	var so1: StageObjects = b[2]
	_check("00_01 slot 0 / 2 / 4 face left (flag 0)", so1.start_facing(0) == -1 and so1.start_facing(2) == -1 and so1.start_facing(4) == -1)
	_check("00_01 slot 1 / 3 / 5 face right (flag 1)", so1.start_facing(1) == 1 and so1.start_facing(3) == 1 and so1.start_facing(5) == 1)
	for ghost1 in so1.zones:
		_check("00_01 sf_bor zones have byte 10 clear", int(ghost1.z.b10) == 0)
	# ---- overlay semantics
	var h := StageHit.new()
	h.w = 4
	h.h = 4
	h.data.resize(32)
	h.data[(1 * 4 + 1) * 2 + 1] = 3   # grid-solid cell (1, 1)
	h.set_type(1, 1, 0)
	_check("overlay 0 over a grid-solid cell: the grid shows", h.type_at(1, 1) == 3)
	h.set_type(2, 2, 3)
	_check("overlay 3 over an empty cell is solid", h.type_at(2, 2) == 3 and h.grid_type_at(2, 2) == 0)
	h.set_type(2, 2, 0)
	_check("overlay back to 0 restores the grid (empty)", h.type_at(2, 2) == 0)
	h.set_type(1, 1, 1)
	_check("overlay non-zero hides a grid-solid type", h.type_at(1, 1) == 1)
	# ---- 00_02: cell blocks over grid-solid tiles
	var c := _setup("00_02")
	var hit2: StageHit = c[0]
	var so2: StageObjects = c[2]
	var covered := 0
	var cell_hits := 0
	var cleared_empty := 0   # blocks whose first cell (grid 0) is free again after the break
	for n in so2.get_children():
		if n is GimmickCell and (n.type == 4 or n.type == 3):
			var x0 := int(n.position.x - n.size * 0.5 + 1.0)
			var y0 := int(n.position.y - n.size * 0.5 + 1.0)
			var solid_in_grid := 0
			for j in n.size / 16:
				for i in n.size / 16:
					if hit2.grid_type_at((x0 + i * 16) >> 4, (y0 + j * 16) >> 4) == 3:
						solid_in_grid += 1
			if solid_in_grid > 0:
				covered += 1
				for k in 120:   # state 0 -> 3 (textures, mesh, start delay <= 1 s)
					n.step(1.0 / 60.0)
				n.take_enemy_region(n.position + Vector2(-80, 0), Vector2(200, 0))   # Menace's region (types 3..5): the break clears the overlay
				for k in 600:   # the burst starts after the break (state machine), clearing the overlay
					n.step(1.0 / 60.0)
				var stuck_empty := 0
				var freed := 0
				for j in n.size / 16:
					for i in n.size / 16:
						var tx: int = (x0 + i * 16) >> 4
						var ty: int = (y0 + j * 16) >> 4
						if hit2.grid_type_at(tx, ty) == 0:
							if hit2.type_at(tx, ty) == 0:
								freed += 1
							else:
								stuck_empty += 1
				cleared_empty += 1 if freed > 0 and stuck_empty == 0 else 0
				var still := 0
				for j in n.size / 16:
					for i in n.size / 16:
						if hit2.type_at((x0 + i * 16) >> 4, (y0 + j * 16) >> 4) == 3 and hit2.grid_type_at((x0 + i * 16) >> 4, (y0 + j * 16) >> 4) == 3:
							still += 1
				if still == solid_in_grid:
					cell_hits += 1
	_check("00_02: cell blocks over grid-solid tiles exist (type 4 at (1896, 640), type 3 at (3080, 816))", covered >= 2, "covered=%d" % covered)
	_check("00_02: the break clears the block's empty-grid cells (not a vacuous test)", cleared_empty >= 1, str(cleared_empty))
	_check("00_02: after the break the grid-solid tiles stay solid", cell_hits == covered, "%d of %d" % [cell_hits, covered])
	print("DONE fails=", fails)
	quit(1 if fails else 0)
