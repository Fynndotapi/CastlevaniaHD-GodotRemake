# Headless test: godot --headless --path godot --script res://tests/characters/mp_test.gd
# MP regeneration 1.0/s + equipment (0.2*v, 1/3*v while walking), clamps, Astral Ring, dt clamp 2/59.94 (roadmap M1/14, M1/08).
extends SceneTree
var fails := 0

func _check(name: String, got: float, want: float, tol := 0.02) -> void:
	var ok := absf(got - want) <= tol
	print(("PASS " if ok else "FAIL ") + name + " got=" + str(got) + " want=" + str(want))
	if not ok:
		fails += 1

func _mk() -> Player:
	var h := StageHit.new()
	h.w = 40; h.h = 40
	h.data.resize(h.w * h.h * 2)
	for tx in h.w:
		h.data[((480 >> 4) * h.w + tx) * 2 + 1] = 3
	var p := Player.new()
	p.hit = h
	p.use_script = true
	p.fx = 320.0; p.fy = 480.0; p.on_ground = true
	root.add_child(p)
	return p

func _init() -> void:
	var p := _mk()
	await physics_frame
	p.mp = 50.0; p.max_mp = 100.0
	for i in 60: await physics_frame
	_check("regen 60 frames at 1/60 -> +1.0", p.mp, 51.0)
	p.mp_regen_equip = 2.0   # Chaos Ring: +0.4/s
	p.mp = 50.0
	for i in 60: await physics_frame
	_check("equipment v=2 -> +1.4/s", p.mp, 51.4)
	p.mp_regen_equip = 0.0; p.mp_regen_walk = 3.0   # walking bonus 3/3 = 1.0/s
	p.mp = 50.0
	for i in 60: await physics_frame
	_check("walk bonus not applied when standing", p.mp, 51.0)
	p.script_in = Vector3(1, 0, 0)
	p.mp = 50.0
	for i in 60: await physics_frame
	_check("walk bonus while walking -> +2.0/s", p.mp, 52.0, 0.06)
	p.script_in = Vector3.ZERO
	p.mp_regen_walk = 0.0
	p.mp = 99.99
	for i in 30: await physics_frame
	_check("clamped at max MP", p.mp, 100.0, 0.0001)
	p.spend_mp(150.0)
	_check("spend clamps at 0", p.mp, 0.0, 0.0001)
	p.mp = 10.0
	p.hp = 100.0; p.astral_ring = true
	_check("astral ring: MP is HP-1", p.mp_available(), 99.0, 0.0001)
	p.spend_mp(200.0)
	_check("astral ring: cost paid in HP, floor 1", p.hp, 1.0, 0.0001)
	p.astral_ring = false
	# dt clamp: one 0.2 s frame advances regen by at most 2/59.94 s
	p.mp = 10.0
	p._physics_process(0.2)
	_check("dt clamped to 2/59.94", p.mp - 10.0, 2.0 / 59.94, 0.0005)
	print("FAILS=", fails)
	quit(1 if fails > 0 else 0)
