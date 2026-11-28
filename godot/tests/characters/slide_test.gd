# Headless test: godot --headless --path godot --script res://tests/characters/slide_test.gd
# Slide = state 0xa, down + jump on solid floor (docs/roadmap/M1/34-Soma-Slide.md, FACTS "Slide"). Prints PASS/FAIL per check.
extends SceneTree
const FLOOR := 480
var p: Player
var fails := 0

func _init() -> void:
	var h := StageHit.new()
	h.w = 40; h.h = 40
	h.data.resize(h.w * h.h * 2)
	for tx in h.w:
		h.data[((FLOOR >> 4) * h.w + tx) * 2 + 1] = 3   # solid floor row
	p = Player.new()
	p.hit = h
	p.use_script = true
	p.fx = 320.0; p.fy = FLOOR; p.on_ground = true
	root.add_child(p)
	await physics_frame
	# 1. entry: crouch, then down + jump on solid floor = slide (state 0xa), no jump
	p.script_in = Vector3(0, 0, 1); await physics_frame
	var x0 := p.fx
	p.script_in = Vector3(0, 1, 1); await physics_frame
	_check("slide state entered (0xa)", 1.0 if p.slide_t >= 0.0 else 0.0, 1.0, 0.0)
	_check("no jump on slide entry (still on floor)", 1.0 if p.on_ground and p.vel.y == 0.0 else 0.0, 1.0, 0.0)
	_check("slide entry speed 270 px/s", p.slide_vx, 270.0, 0.01)
	_check("first step 270 px/s", (p.fx - x0) * 60.0, 270.0, 0.01)
	# 2. deceleration -540 px/s^2: 12 frames after entry = 0.2 s -> 270 - 540*0.2 = 162 px/s
	p.script_in = Vector3.ZERO
	for i in 12: await physics_frame
	_check("slide speed after 0.2 s (-540 px/s^2)", p.slide_vx, 270.0 - 540.0 * 0.2, 0.5)
	# 3. run to the end: distance (67.5 px analytic + half a step of 270 px/s Euler) and time (0.6 s)
	var frames := 12
	while p.slide_t >= 0.0 and frames < 120:
		await physics_frame; frames += 1
	_check("slide distance", abs(p.fx - x0), 67.5 + 270.0 / 60.0 / 2.0, 0.5)
	_check("slide time (frames after entry at 60 Hz)", frames / 60.0, 0.6, 0.02)
	_check("slide speed 0 at the end", p.slide_vx, 0.0, 0.01)
	# 4. after the slide Soma stands still (no more drift)
	var x1 := p.fx
	for i in 10: await physics_frame
	_check("no drift after slide", abs(p.fx - x1), 0.0, 0.01)
	_check("stands up after the slide", 1.0 if not p.crouching and p.on_ground else 0.0, 1.0, 0.0)
	# 5. slide faces the facing direction (left)
	p.facing = -1
	var xl := p.fx
	p.script_in = Vector3(0, 0, 1); await physics_frame
	p.script_in = Vector3(0, 1, 1); await physics_frame
	p.script_in = Vector3.ZERO
	_check("slide left: speed -270 px/s", p.slide_vx, -270.0, 0.01)
	for i in 60:
		await physics_frame
		if p.slide_t < 0.0: break
	_check("slide left: distance backwards", xl - p.fx, 67.5 + 270.0 / 60.0 / 2.0, 0.5)
	_check("slide left: facing kept", p.facing, -1.0, 0.0)
	print("DONE fails=", fails)
	quit(1 if fails else 0)

func _check(name: String, got: float, want: float, tol: float) -> void:
	var ok: bool = abs(got - want) <= tol
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, ": got ", snapped(got, 0.01), " want ", snapped(want, 0.01), " +-", tol)
