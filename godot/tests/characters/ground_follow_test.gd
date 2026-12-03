# Headless test: godot --headless --path godot/godot --script res://tests/characters/ground_follow_test.gd
# Ground follow and ledges of the exe mover 0x824571b0 (PLAYER_PHYSICS.md "Ground follow and ledges", roadmap M1/64 GF-1..7).
extends SceneTree
var th := TestHarness.new(self)
const FLOOR := 320   # floor top (tile row 20)
var p: Player

func _init() -> void:
	await _ledge_walked(0xe1, "8..11 px step-down (1:4 slope cell, surface rows 8..11)")
	await _ledge_fall()
	await _flat_no_snap()
	await _standing_still_snap()
	await _uphill_lift()
	await _leading_edge_wall()
	await _low_posture_shift()
	th.finish()

func _grid() -> StageHit:
	var h := StageHit.new()
	h.w = 50; h.h = 40; h.data.resize(h.w * h.h * 2)
	return h

func _spawn(h: StageHit, x: float, y: float) -> void:
	if p != null:
		p.queue_free()
		await physics_frame
	p = Player.new()
	p.hit = h; p.use_script = true
	root.add_child(p)
	await physics_frame
	p.fx = x; p.fy = y; p.position = Vector2(x, y)
	p.on_ground = true; p.air = Player.Air.NONE; p.vel = Vector2.ZERO

# floor top at FLOOR for columns < edge_tx, a cell of `lower_type` at `row` from there on (0xe1 = 1:4 slope cell, surface 8..11 px down; row 21 = 16 px down)
func _ledge_grid(edge_tx: int, lower_type: int, row: int) -> StageHit:
	var h := _grid()
	for tx in edge_tx:
		h.set_grid_type(tx, 20, 3)
	for tx in range(edge_tx, 50):
		h.set_grid_type(tx, row, lower_type)
		for below in range(row + 1, 40): h.set_grid_type(tx, below, 3)
	return h

func _walk(frames: int, dir: int, stop_when_air := false) -> void:
	p.script_in = Vector3(dir, 0, 0)
	for i in frames:
		await physics_frame
		if stop_when_air and not p.on_ground:
			break
	p.script_in = Vector3.ZERO

func _ledge_walked(t: int, label: String) -> void:
	await _spawn(_ledge_grid(13, t, 20), 190.0, FLOOR)
	var fell := false
	p.script_in = Vector3(1, 0, 0)
	for i in 60:
		await physics_frame
		fell = fell or not p.on_ground or p.air == Player.Air.FALL
	p.script_in = Vector3.ZERO
	th.check(label + " walked down without a fall", not fell and p.on_ground and int(p.position.x) > 230)
	th.check(label + " y %d on the lower floor" % int(p.position.y), int(p.position.y) >= FLOOR + 8 and int(p.position.y) <= FLOOR + 11)

func _ledge_fall() -> void:
	await _spawn(_ledge_grid(13, 3, 21), 190.0, FLOOR)   # edge at x 208, drop 16
	var ok := true
	var lost_x := -1
	p.script_in = Vector3(1, 0, 0)
	for i in 60:
		await physics_frame
		var x := int(p.position.x)
		if p.on_ground:
			ok = ok and x - 4 < 208   # ground until the left body edge is past the edge
		elif lost_x < 0:
			lost_x = x
		if lost_x >= 0: break
	p.script_in = Vector3.ZERO
	th.check("16 px ledge: on the ground until x - 4 is past the edge", ok)
	th.check("16 px ledge: falls once (x %d >= 212)" % lost_x, lost_x >= 212 and p.air == Player.Air.FALL)

func _flat_no_snap() -> void:
	await _spawn(_ledge_grid(50, 3, 20), 190.0, FLOOR)
	await _walk(30, 1)
	th.check_eq("flat floor: y stays", int(p.position.y), FLOOR)
	th.check("flat floor: moved and grounded", p.on_ground and p.position.x > 200.0)

func _slope(side: int) -> StageHit:
	var h := _grid()
	for tx in range(10, 20):
		var column := tx if side > 0 else 39 - tx
		h.set_grid_type(column, tx + 10, 0x41 if side > 0 else 0x45)
		for below in range(tx + 11, 40): h.set_grid_type(column, below, 3)
	return h

func _standing_still_snap() -> void:
	await _spawn(_slope(1), 164.0, 321.0)   # feet 3 px above the 1:1 surface (row 324 at x 164)
	for i in 3: await physics_frame
	th.check_eq("standing still on a slope: snapped to the surface", int(p.position.y), 324)
	th.check("standing still on a slope: grounded", p.on_ground)

func _uphill_lift() -> void:
	await _spawn(_slope(1), 190.0, 350.0)
	while not p._floor_below(int(p.fx), int(p.fy), true): p.fy += 1.0
	p.position.y = p.fy
	var y0 := p.position.y
	await _walk(12, -1)
	th.check("uphill: lifted along the slope", p.on_ground and p.air == Player.Air.NONE and p.position.y < y0 - 8.0)
	th.check("uphill: outside the floor", not p.hit.solid(int(p.position.x), int(p.position.y) - 1))

func _leading_edge_wall() -> void:
	var h := _ledge_grid(50, 3, 20)
	for tx in range(16, 18):
		h.set_grid_type(tx, 19, 3)   # 16 px high block from x 256
	await _spawn(h, 200.0, FLOOR)
	await _walk(120, 1)
	th.check_eq("16 px rise: stopped by the leading edge", int(p.position.x), 256 - 4 - 1)
	h.set_grid_type(16, 19, 0)
	h.set_grid_type(17, 19, 0)
	await _spawn(h, 200.0, FLOOR)
	await _walk(120, 1)
	th.check("without the block: walks on", p.position.x > 280.0)

func _low_posture_shift() -> void:
	var h := _ledge_grid(13, 3, 30)
	for tx in range(8, 20):
		h.set_grid_type(tx, 17, 3)   # ceiling bottom at 288: 32 px headroom, no room to stand (40) but clear of the low box
	await _spawn(h, 196.0, FLOOR)
	p.slide_t = 0.0
	p.slide_vx = 240.0
	var y_at_loss := -1
	for i in 40:
		await physics_frame
		if not p.on_ground:
			y_at_loss = int(p.position.y)
			break
	th.check("slide off a ledge under a low ceiling: y + 24 (got %d)" % (y_at_loss - FLOOR), y_at_loss >= FLOOR + 24 and y_at_loss <= FLOOR + 24 + 3)
