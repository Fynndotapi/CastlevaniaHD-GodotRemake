# Headless test: godot --headless --path godot --script res://tests/characters/soma_water_test.gd
# Soma in water (live Xenia log, docs/gimmicks/sluice.md "Soma in water"): walk 45, fall cap 240, jump rise ~140, air jump repeatable, no dive kick.
extends SceneTree
const FLOOR := 480
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _mk(wet: bool) -> Player:
	var h := StageHit.new()
	h.w = 60; h.h = 60
	h.data.resize(h.w * h.h * 2)
	for tx in h.w:
		h.data[((FLOOR >> 4) * h.w + tx) * 2 + 1] = 3
	var p := Player.new()
	p.hit = h
	p.use_script = true
	p.fx = 320.0; p.fy = FLOOR; p.on_ground = true
	p.in_water_at = func(_q: Vector2) -> bool: return wet
	root.add_child(p)
	return p

func _init() -> void:
	var p := _mk(true)
	await physics_frame
	p.script_in = Vector3(1, 0, 0)
	for i in 3: await physics_frame
	var x0 := p.position.x
	for i in 60: await physics_frame
	_check("walk 45 px/s in water", absf((p.position.x - x0) - 45.0) < 3.0, str(p.position.x - x0))
	p.script_in = Vector3.ZERO
	for i in 10: await physics_frame
	# held jump rises ~140 px
	var y0 := p.position.y
	var top := y0
	p.script_in = Vector3(0, 1, 0)
	for i in 160:
		await physics_frame
		top = minf(top, p.position.y)
	_check("held jump rises ~140 px", absf((y0 - top) - 143.0) < 12.0, str(y0 - top))
	p.script_in = Vector3.ZERO
	for i in 200: await physics_frame
	# repeated air jumps
	p.script_in = Vector3(0, 1, 0); await physics_frame
	p.script_in = Vector3.ZERO
	for i in 10: await physics_frame
	var jumps := 0
	for k in 4:
		p.script_in = Vector3(0, 1, 0); await physics_frame
		var vy := p.vel.y
		p.script_in = Vector3.ZERO
		for i in 6: await physics_frame
		if vy < -150.0: jumps += 1
	_check("air jump repeatable in water", jumps >= 3, str(jumps))
	# jump out of the water: one double jump in the air before landing in water again (V 2026-10-24; +0x256 is 0 in water)
	var wet := [true]
	var o := _mk(false)
	o.in_water_at = func(_q: Vector2) -> bool: return wet[0]
	for i in 30: await physics_frame
	o.script_in = Vector3(0, 1, 0); await physics_frame
	o.script_in = Vector3.ZERO
	for i in 4: await physics_frame
	o.script_in = Vector3(0, 1, 0); await physics_frame   # an air jump in water
	o.script_in = Vector3.ZERO
	for i in 3: await physics_frame   # still under the surface for a moment
	wet[0] = false   # now above the surface
	for i in 4: await physics_frame
	_check("left the water with the double jump still free", not o.air_jump_used and not o.on_ground)
	o.script_in = Vector3(0, 1, 0); await physics_frame
	var vy1 := o.vel.y
	o.script_in = Vector3.ZERO
	for i in 4: await physics_frame
	o.script_in = Vector3(0, 1, 0); await physics_frame
	var vy2 := o.vel.y
	o.script_in = Vector3.ZERO
	_check("one double jump out of the water", vy1 < -150.0, "%.0f" % vy1)
	_check("not a second one before water again", vy2 > -150.0, "%.0f" % vy2)
	var d := _mk(true)
	await physics_frame
	d.fy = FLOOR - 200.0; d.on_ground = false
	d.vel.y = 0.0
	for i in 120:
		await physics_frame
	_check("fall speed capped at 240", d.vel.y <= 240.5 or d.on_ground, str(d.vel.y))
	var land := _mk(false)
	await physics_frame
	land.script_in = Vector3(1, 0, 0)
	var lx := land.position.x
	for i in 60: await physics_frame
	_check("walk 90 px/s out of water", absf((land.position.x - lx) - 90.0) < 4.0, str(land.position.x - lx))
	print("DONE fails=", fails)
	quit(1 if fails else 0)
