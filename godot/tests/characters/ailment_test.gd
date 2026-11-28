# Headless test: godot --headless --path godot --script res://tests/characters/ailment_test.gd
# Enemy ailments (hit handler 0x82247194..0x822473d0, Tick 0x822417e0; ENEMY_AI.md "Ailments", COMBAT.md item 6).
extends SceneTree
var fails := 0

func _mk(res: int) -> EnemyBase:
	var e := EnemyBase.new()
	e.max_hp = 100.0; e.hp = 100.0
	e.atk = 20.0; e.def = 10.0; e.base_atk = 20.0; e.base_def = 10.0
	e.resist = [0, 0, 0, 0, 0, 0, 0, 0, res, res, res]
	root.add_child(e)
	return e

func _init() -> void:
	var e := _mk(-100)
	e.receive_hit(1.0, 0x4000)
	_check("poison starts 30 s", e.poison_t, 30.0, 0.001)
	var hp0 := e.hp
	for i in 121:   # ~2.02 s at 60 Hz
		await physics_frame
	_check("poison -1 HP per second", hp0 - e.hp, 2.0, 0.0)
	e.receive_hit(1.0, 0x2000)
	_check("curse halves ATK", e.atk, 10.0, 0.001)
	_check("curse halves DEF", e.def, 5.0, 0.001)
	e.receive_hit(1.0, 0x2000)
	_check("curse does not stack", e.atk, 10.0, 0.001)
	e.curse_t = 0.01
	await physics_frame
	await physics_frame
	_check("curse end restores ATK", e.atk, 20.0, 0.001)
	e.receive_hit(1.0, 0x8000)
	_check("stone sets petrified", 1.0 if e.petrified else 0.0, 1.0, 0.0)
	_check("stone DEF 0", e.def, 0.0, 0.0)
	var b := _mk(0)
	b.receive_hit(1.0, 0x4000 | 0x2000 | 0x8000)
	_check("resist 0 never lands", b.poison_t + b.curse_t + (1.0 if b.petrified else 0.0), 0.0, 0.0)
	var k := _mk(-100)
	k.hp = 1.5
	k.receive_hit(0.1, 0x4000)
	for i in 70:
		await physics_frame
	_check("poison kills", k.hp, 0.0, 0.0)
	# damage number motion 0x825a7c80 (also shown for poison ticks)
	_check("number rise at t=0.25", DamageNumber.rise(0.25), 4.0, 0.001)
	_check("number rise at t=1", DamageNumber.rise(1.0), 17.2, 0.001)
	_check("number alpha at 0.9", DamageNumber.alpha(0.9), 0.5, 0.001)
	print("ALL PASS" if fails == 0 else "%d FAIL" % fails)
	quit(fails)

func _check(name: String, got: float, want: float, tol: float) -> void:
	var ok: bool = abs(got - want) <= tol
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, ": got ", snapped(got, 0.01), " want ", snapped(want, 0.01), " +-", tol)
