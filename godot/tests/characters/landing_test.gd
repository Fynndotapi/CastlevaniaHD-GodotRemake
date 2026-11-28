# Headless test: godot --headless --path godot --script res://tests/characters/landing_test.gd
# Landing states 0x11..0x14 (PLAYER_AUDIT.md rows 20, 21, 30, 35; roadmap M1/64). Prints PASS/FAIL per check.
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
	# vy at touch-down = sqrt(2 * 580 * drop)
	_check("20 px drop -> 0x11", await _drop(20), 0x11, 0)
	_check("60 px drop -> 0x12", await _drop(60), 0x12, 0)
	_check("light landing zeroes vx", p.land_vx, 0.0, 0.0)
	_check("200 px drop -> 0x13", await _drop(200), 0x13, 0)
	_check("hard landing low hurt box", p.body_rect().size.y, Player.LOW_BOX.size.y, 0.0)
	var x0 := p.position.x
	p.script_in = Vector3(1, 0, 0)
	var n := 1
	while p.land == 0x13 and n < 90:
		await physics_frame; n += 1
	_check("0x13 lock 21 ticks", n, 21, 1)
	_check("0x13: no walk during the lock", p.position.x - x0, 0.0, 1.0)
	p.script_in = Vector3.ZERO; await physics_frame
	# 0x13 allows a jump
	await _drop(200)
	p.script_in = Vector3(0, 1, 0); await physics_frame; await physics_frame
	_check("0x13 accepts jump", 0.0 if p.on_ground else 1.0, 1.0, 0.0)
	await _rest()
	# dive kick: long kick with vx 260 -> 0x14, skid 260^2 / (2 * 960) = 35.2 px, lock 36 ticks, no jump
	_check("long kick -> 0x14", await _kick(100), 0x14, 0)
	x0 = p.position.x
	p.script_in = Vector3(0, 1, 0)
	n = 1
	while p.land == 0x14 and n < 90:
		await physics_frame; n += 1
	_check("0x14 lock 36 ticks", n, 36, 1)
	_check("0x14 skid (brake 960)", p.position.x - x0, 260.0 * 260.0 / (2.0 * 960.0), 5.0)
	_check("0x14 refuses jump", 1.0 if p.on_ground else 0.0, 1.0, 0.0)
	p.script_in = Vector3.ZERO; await physics_frame
	_check("short kick (< 0.1 s) -> 0x11", await _kick(20), 0x11, 0)
	_check("kick 0.1..0.15 s -> 0x12", await _kick(55), 0x12, 0)
	# knockback hop (type 5, 128 px/s away): lands in 0x13 keeping vx, skid 128^2 / 960 = 17.1 px
	await _rest()
	p.facing = 1
	var kx := p.position.x
	p.knockback(5)
	for i in 120:
		await physics_frame
		if p.on_ground: break
	_check("knockback lands in 0x13", p.land, 0x13, 0)
	var lx := p.position.x
	for i in 60: await physics_frame
	_check("knockback landing skid (brake 480)", lx - p.position.x, 128.0 * 128.0 / 960.0, 2.0)
	_check("hop distance before the skid", kx - lx, 128.0 * 2.0 * 128.0 / Player.GRAVITY, 4.0)
	# state -> anim (Phase C): fall 0x22 = p_soma 9, hard landing 0x26 = 13, turn 0x11 = 3
	await _rest()
	p.land = 0
	p.fy = FLOOR - 200; p.on_ground = false; p.vel = Vector2.ZERO
	p._air(Player.Air.FALL)
	await physics_frame
	_check("fall anim p_soma 9", int(p.cur_anim.substr(1)), 9, 0)
	for i in 120:
		await physics_frame
		if p.on_ground: break
	_check("hard landing anim p_soma 13", int(p.cur_anim.substr(1)), 13, 0)
	await _rest()
	for i in 30: await physics_frame
	p.facing = 1
	p.script_in = Vector3(-1, 0, 0); await physics_frame
	p.script_in = Vector3.ZERO; await physics_frame
	_check("turn anim p_soma 3", int(p.cur_anim.substr(1)), 3, 0)
	for i in 30: await physics_frame
	_check("turn anim ends (26 ticks)", int(p.cur_anim.substr(1)), 0, 0)
	p.script_in = Vector3(1, 1, 0); await physics_frame; await physics_frame
	_check("walking jump anim p_soma 8", int(p.cur_anim.substr(1)), 8, 0)
	await _rest()
	p.script_in = Vector3(0, 1, 0); await physics_frame; await physics_frame
	_check("vertical jump anim p_soma 11", int(p.cur_anim.substr(1)), 11, 0)
	await _rest()
	print("DONE fails=", fails)
	quit(1 if fails else 0)

func _drop(h: int) -> int:   # fall from rest h px above the floor; returns the landing state
	p.script_in = Vector3.ZERO
	p.land = 0
	p.fy = FLOOR - h; p.on_ground = false; p.vel = Vector2.ZERO
	p._air(Player.Air.FALL)
	for i in 120:
		await physics_frame
		if p.on_ground: break
	return p.land

func _kick(h: int) -> int:   # dive kick (vy 450, vx 260) from h px above the floor
	p.script_in = Vector3.ZERO
	p.land = 0
	p.fy = FLOOR - h; p.on_ground = false
	p.vel = Vector2(0, Player.KICK_VY); p.kick_vx = Player.KICK_VX; p.gravity = 0.0
	p._air(Player.Air.KICK)
	for i in 120:
		await physics_frame
		if p.on_ground: break
	return p.land

func _rest() -> void:
	p.script_in = Vector3.ZERO
	for i in 240:
		await physics_frame
		if p.on_ground and p.land == 0: break
	await physics_frame

func _check(name: String, got: float, want: float, tol: float) -> void:
	var ok: bool = abs(got - want) <= tol
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, ": got ", snapped(got, 0.01), " want ", snapped(want, 0.01), " +-", tol)
