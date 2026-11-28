# Headless test: godot --headless --path godot --script res://tests/characters/air_states_test.gd
# Jump-family fixes from PLAYER_AUDIT.md (roadmap M1/64): state 0x10 after a cut, 0xd damping, kick bounce hold, jump edge.
extends SceneTree
const FLOOR := 480
var p: Player
var fails := 0

func _init() -> void:
	var h := StageHit.new()
	h.w = 60; h.h = 40
	h.data.resize(h.w * h.h * 2)
	for tx in h.w:
		h.data[((FLOOR >> 4) * h.w + tx) * 2 + 1] = 3
	p = Player.new()
	p.hit = h
	p.use_script = true
	p.fx = 320.0; p.fy = FLOOR; p.on_ground = true
	root.add_child(p)
	await physics_frame
	# 0x10: a cut jump falls with g 627.2 and always lands light (0x11), even from high up
	p.fy = FLOOR - 200; p.on_ground = false; p.vel = Vector2(0, -10)
	p._air(Player.Air.CUT); p.gravity = Player.CUT_GRAVITY
	for i in 3: await physics_frame
	_check("0xe -> 0x10", 1.0 if p.air == Player.Air.CUT_FALL else 0.0, 1.0, 0.0)
	_check("0x10 gravity", p.gravity, 627.2, 0.001)
	var vy0 := p.vel.y
	await physics_frame
	_check("0x10 falls at 627.2", (p.vel.y - vy0) * 60.0, 627.2, 0.5)
	await _rest()
	_check("0x10 lands light even at vy >= 400", p.land, 0x11, 0)
	# 0xd: a tapped double jump is released -> damped: gain ~11 px instead of ~46 (audit row 15)
	p.land = 0
	p.fy = FLOOR - 200; p.on_ground = false; p.vel = Vector2.ZERO; p.air_jump_used = false
	p._air(Player.Air.FALL)
	await physics_frame
	var y0 := p.position.y
	p.script_in = Vector3(0, 1, 0); await physics_frame
	p.script_in = Vector3.ZERO; await physics_frame
	_check("released double jump -> 0xd", 1.0 if p.air == Player.Air.DAMP else 0.0, 1.0, 0.0)
	var top := p.position.y
	for i in 60:
		await physics_frame
		top = minf(top, p.position.y)
	# analytic: v' = -12 v + 580 from -203 to -32 = 9.8 px, then 32^2 / 1160 = 0.9 px, plus 1 held frame (3.4)
	_check("tapped double jump gain", y0 - top, 9.8 + 0.9 + 203.0 / 60.0, 2.0)
	await _rest()
	# kick bounce: released at once, the -300 rise is not cut (held for 0.5 s): apex ~300^2 / 1160 = 77.6 px
	p.fy = FLOOR - 150; p.on_ground = false; p.land = 0
	p.vel = Vector2(0, Player.KICK_VY); p.kick_vx = 0.0; p.gravity = 0.0
	p._air(Player.Air.KICK)
	await physics_frame
	p.kick_hit(); await physics_frame
	y0 = p.position.y
	top = y0
	for i in 60:
		await physics_frame
		top = minf(top, p.position.y)
	_check("kick bounce not cut", y0 - top, 300.0 * 300.0 / 1160.0, 4.0)
	await _rest()
	# jump edge: A held through a flinch lock does not jump when the lock ends (audit row 9)
	for i in 60: await physics_frame
	p.land = 0
	p.hurt_t = 0.1
	p.script_in = Vector3(0, 1, 0)
	for i in 20:
		await physics_frame
		p.hurt_t = maxf(p.hurt_t - Player.DT, 0.0)
	_check("held A after a lock: no jump", 1.0 if p.on_ground else 0.0, 1.0, 0.0)
	p.script_in = Vector3.ZERO; await physics_frame
	p.script_in = Vector3(0, 1, 0); await physics_frame; await physics_frame
	_check("fresh press jumps", 0.0 if p.on_ground else 1.0, 1.0, 0.0)
	await _rest()
	for i in 40: await physics_frame
	# back-dash -> jump: keeps the backward vx, braked at 1080 toward facing, no turn while braking
	p.facing = 1
	p.script_dash = true; await physics_frame
	p.script_dash = false
	var dx0 := p.position.x
	p.script_in = Vector3(-1, 1, 0); await physics_frame
	_check("dash jump airborne", 0.0 if p.on_ground else 1.0, 1.0, 0.0)
	var n := 0
	while p.air_ax != 0.0 and n < 60:
		await physics_frame; n += 1
	_check("dash jump keeps facing while braking", p.facing, 1.0, 0.0)
	_check("dash jump brake time (vx ~243 / 1080)", n / 60.0, 243.0 / 1080.0, 0.04)
	_check("dash jump backward drift", dx0 - p.position.x, 243.0 * 243.0 / 2160.0, 4.0)   # 270 - 2 dash frames of 810
	await _rest()
	print("DONE fails=", fails)
	quit(1 if fails else 0)

func _rest() -> void:
	p.script_in = Vector3.ZERO
	for i in 240:
		await physics_frame
		if p.on_ground: break

func _check(name: String, got: float, want: float, tol: float) -> void:
	var ok: bool = abs(got - want) <= tol
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, ": got ", snapped(got, 0.01), " want ", snapped(want, 0.01), " +-", tol)
