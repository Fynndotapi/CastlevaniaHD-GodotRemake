# Headless test: godot --headless --path godot --script res://tests/characters/ledge_edge_sink_test.gd
# Bug report (Discord #bug-reports, 2026-12-01, "floor glitch"): a dive kick into the corner beside a ledge left Soma with his feet below the ledge
# top and every jump blocked. The floor probe sampled 1 px inside the body edges while the wall / ceiling probe uses the edges: a body edge resting
# exactly on the ledge's last column fell past it, then that column read as a ceiling. Checks: falling with an edge column over the ledge lands on it,
# and from any column next to the ledge the player can still jump.
extends SceneTree
const FLOOR := 480          # lower floor top
const LEDGE_TOP := 448      # ledge rows 28..29, columns 0..19 (last solid px column 319)
const LEDGE_END := 319
var p: Player
var fails := 0

func _init() -> void:
	var h := StageHit.new()
	h.w = 40; h.h = 40
	h.data.resize(h.w * h.h * 2)
	for tx in h.w:
		h.data[((FLOOR >> 4) * h.w + tx) * 2 + 1] = 3
	for ty in [LEDGE_TOP >> 4, (LEDGE_TOP >> 4) + 1]:
		for tx in (LEDGE_END + 1) >> 4:
			h.data[(ty * h.w + tx) * 2 + 1] = 3
	p = Player.new()
	p.hit = h
	p.use_script = true
	root.add_child(p)
	await physics_frame
	var half := int(p.col_box().end.x)
	for dx: int in [0, 1, -1, -2]:   # body left edge on the ledge's last column (dx 0), one past it, and further over the ledge
		var x: int = LEDGE_END + half + dx
		await _drop_at(x, 400.0)
		var on_ledge := absf(p.position.y - LEDGE_TOP) < 0.5
		var on_floor := absf(p.position.y - FLOOR) < 0.5
		_check("x %d (edge %+d): lands on the ledge or the floor" % [x, dx], 1.0 if on_ledge or on_floor else 0.0, 1.0)
		if on_floor:
			_check("x %d: on the low floor the body is clear of the ledge" % x, 1.0 if not p._blocked(int(p.position.x), int(p.position.y)) else 0.0, 1.0)
		var y0 := p.position.y
		p.script_in = Vector3(0, 1, 0)
		for i in 10: await physics_frame
		p.script_in = Vector3.ZERO
		_check("x %d: jump rises" % x, 1.0 if p.position.y < y0 - 10.0 else 0.0, 1.0)
		for i in 120:
			await physics_frame
			if p.on_ground and p.land == 0: break
	print("DONE fails=", fails)
	quit(1 if fails else 0)

func _drop_at(x: float, y: float) -> void:
	p.script_in = Vector3.ZERO
	p.position = Vector2(x, y)
	p.fx = x; p.fy = y; p.on_ground = false; p.vel = Vector2.ZERO
	p.air = Player.Air.FALL; p.air_jump_used = true
	for i in 120:
		await physics_frame
		if p.on_ground: break
	for i in 60:
		await physics_frame
		if p.land == 0: break

func _check(name: String, got: float, want: float) -> void:
	var ok: bool = got == want
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name)
