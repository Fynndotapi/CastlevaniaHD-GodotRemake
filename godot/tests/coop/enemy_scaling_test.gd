# Headless test: godot --headless --path godot --script res://tests/coop/enemy_scaling_test.gd   (roadmap M5/16, COOP.md "Enemy stat scaling with player count", SC-1..4)
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _near(a: float, b: float) -> bool:
	return absf(a - b) < 0.001

func _mk(n: int) -> Array:
	var hit := StageHit.load_bin("res://assets/stage00/stage00_00_hit.bin")
	var ps: Array = []
	for i in n:
		var p := Player.new()
		p.hit = hit
		root.add_child(p)
		p.set_physics_process(false)
		ps.append(p)
	var so := StageObjects.new()
	root.add_child(so)
	so.setup(hit, "00_00", ps)
	for p in ps:
		var pd := PlayerDamage.new()
		p.add_child(pd)
		pd.setup(p, so)
		pd.set_physics_process(false)
		p.damage = pd
	var hud := Hud.create(ps)
	root.add_child(hud)
	var s := StageSession.new()
	root.add_child(s)
	s.setup(ps, so, hud)
	return [ps, so, s]

func _init() -> void:
	GameInput.setup()
	# formula (SC-4): solo = unscaled
	var solo := CvDamage.enemy_stats(100, 100, 20, false, 1)
	_check("solo unscaled", _near(solo.max_hp, 100.0) and _near(solo.atk, 100.0) and _near(solo.def, 20.0))
	var n3 := CvDamage.enemy_stats(100, 100, 20, false, 3)
	_check("3 members normal HP x1.3 / ATK x1.3, DEF unscaled", _near(n3.max_hp, 130.0) and _near(n3.atk, 130.0) and _near(n3.def, 20.0), str(n3))
	var b3 := CvDamage.enemy_stats(100, 100, 20, true, 3)
	_check("3 members boss HP x1.8 / ATK x1.45", _near(b3.max_hp, 180.0) and _near(b3.atk, 145.0), str(b3))
	var b6 := CvDamage.enemy_stats(100, 100, 20, true, 6)
	_check("6 members boss ATK capped x1.6", _near(b6.atk, 160.0) and _near(b6.max_hp, 300.0), str(b6))
	var n6 := CvDamage.enemy_stats(100, 100, 20, false, 6)
	_check("6 members normal ATK capped x1.4", _near(n6.atk, 140.0) and _near(n6.max_hp, 175.0), str(n6))
	var h := CvDamage.enemy_stats(100, 5, 0, false, 3, [1.0, 1.0, 1.0], true)
	_check("Hard ATK floor 15 before scaling", _near(h.atk, 19.5), str(h))
	# session (SC-1): member count, offline 1
	var a := _mk(1)
	_check("offline: scaling 1", a[2].scaling_players() == 1 and a[1].static_enemies[0].n_players == 1)
	var b := _mk(3)
	var s: StageSession = b[2]
	var so: StageObjects = b[1]
	_check("coop: scaling = member count (3)", s.scaling_players() == 3 and so.static_enemies[0].n_players == 3)
	s.members_fn = func() -> int: return 5   # members include dead players / skeletons and are not the local player list
	_check("members_fn count wins", s.scaling_players() == 5)
	# SC-2: no rescale; a respawn after a member left uses the smaller count
	var e: EnemyBase = so.static_enemies[0]
	var hp_before := e.max_hp
	s.members_fn = func() -> int: return 2
	_check("existing enemy is not rescaled", _near(e.max_hp, hp_before) and e.n_players == 3)
	_check("a respawn after a member left reads 2", s.scaling_players() == 2)
	print("enemy_scaling_test: ", "OK" if fails == 0 else "%d FAIL" % fails)
	quit(1 if fails else 0)
