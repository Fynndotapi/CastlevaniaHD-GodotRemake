# Headless test: godot --headless --path godot --script res://tests/characters/platform_drop_test.gd
# Drop through a thin (jump-through) platform with down + jump (docs/roadmap/M1/36-Platform-Drop.md, FACTS "Crouch + jump on a jump-through floor"). Prints PASS/FAIL per check.
extends SceneTree
const FLOOR := 480
const PLAT := FLOOR - 64   # top of the one-way platform, x 0..127
var p: Player
var fails := 0

func _init() -> void:
	var h := StageHit.new()
	h.w = 40; h.h = 40
	h.data.resize(h.w * h.h * 2)
	for tx in h.w:
		h.data[((FLOOR >> 4) * h.w + tx) * 2 + 1] = 3   # solid floor row
	for tx in 8:
		h.data[((PLAT >> 4) * h.w + tx) * 2 + 1] = 0x21   # one-way platform, x 0..127
	p = Player.new()
	p.hit = h
	p.use_script = true
	p.fx = 64.0; p.fy = PLAT; p.on_ground = true
	root.add_child(p)
	await physics_frame
	# 1. stands on the thin platform
	p.script_in = Vector3.ZERO
	for i in 5: await physics_frame
	_check("stands on the one-way platform", 1.0 if p.on_ground and int(p.position.y) == PLAT else 0.0, 1.0, 0.0)
	# 2. down alone: crouch on the platform, no drop
	p.script_in = Vector3(0, 0, 1)
	for i in 5: await physics_frame
	_check("down alone crouches, no drop", 1.0 if p.on_ground and int(p.position.y) == PLAT and p.crouching else 0.0, 1.0, 0.0)
	# 3. jump alone from the platform: normal jump (vy -290 then gravity), not a drop
	p.script_in = Vector3(0, 1, 0); await physics_frame
	_check("jump alone from the platform: rise state 0xb", 1.0 if p.air == Player.Air.RISE and p.vel.y < -250.0 else 0.0, 1.0, 0.0)
	await _rest()
	_check("jump lands back on the platform (from above)", int(p.position.y), PLAT, 0.0)
	# 4. down + jump on the platform: drop, falls (no upward jump) to the solid floor
	p.script_in = Vector3(0, 0, 1); await physics_frame
	p.script_in = Vector3(0, 1, 1); await physics_frame
	_check("drop: not on ground", 1.0 if not p.on_ground else 0.0, 1.0, 0.0)
	_check("drop: fall state 0xf, not a jump", 1.0 if p.air == Player.Air.FALL else 0.0, 1.0, 0.0)
	_check("drop: vy not upward", 1.0 if p.vel.y >= 0.0 else 0.0, 1.0, 0.0)
	_check("drop: no slide", 1.0 if p.slide_t < 0.0 else 0.0, 1.0, 0.0)
	_check("drop: remembers platform row (drop_y)", p.drop_y, PLAT, 0.0)
	p.script_in = Vector3.ZERO
	await _rest()
	_check("dropped to the solid floor below", p.position.y, FLOOR, 0.0)
	# 5. the platform is solid from above again after the drop: a jump up goes through it from below
	p.fx = 64.0; p.fy = FLOOR; p.on_ground = true
	p.script_in = Vector3.ZERO; await physics_frame
	p.script_in = Vector3(0, 1, 0)
	var top := p.position.y
	for i in 120:
		await physics_frame
		top = min(top, p.position.y)
		if i > 2 and p.on_ground: break
	p.script_in = Vector3.ZERO
	_check("jump from below passes through the platform (apex 72.5 px above floor)", FLOOR - top, 72.5, 4.0)
	print("DONE fails=", fails)
	quit(1 if fails else 0)

func _check(name: String, got: float, want: float, tol: float) -> void:
	var ok: bool = abs(got - want) <= tol
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, ": got ", snapped(got, 0.01), " want ", snapped(want, 0.01), " +-", tol)

func _rest() -> void:   # release and wait until landed
	p.script_in = Vector3.ZERO
	for i in 240:
		await physics_frame
		if p.on_ground and p.land == 0: break
	await physics_frame
