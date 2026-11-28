# Headless test: godot --headless --path godot --script res://tests/enemies/dll_boss_spawn_test.gd   (docs/enemies/DLL_FCfranc.md, DLL_FCmedusa.md, DLL_FCdeath.md)
# 00_10 spawns the three DLC bosses through StageObjects (set.dat points, wired room_at / spawn_shot / players) and they run a few seconds without errors.
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	SePlayer.enabled = false
	GameInput.setup()
	var hit := StageHit.load_bin("res://assets/stage00_10/stage00_10_hit.bin")
	var p := Player.new()
	p.hit = hit
	root.add_child(p)
	p.set_physics_process(false)
	p.set_process(false)
	p.set_process_input(false)
	var so := StageObjects.new()
	root.add_child(so)
	so.setup(hit, "00_10", [p])
	var found := {}
	for e in so.static_enemies:
		if e is EnemyDllFcFranc: found["franc"] = e
		if e is EnemyDllFcMedusa: found["medusa"] = e
		if e is EnemyDllFcDeath: found["death"] = e
	_check("00_10 spawned Franc, Medusa and Death", found.size() == 3, str(found.keys()))
	for k in found:
		var e = found[k]
		_check(k + " has a stats row (HP > 0) and wired room_at", e.max_hp > 0.0 and e.room_at.is_valid(), "hp %.0f" % e.max_hp)
		_check(k + " spawn_shot wired where the class shoots", k == "franc" or e.spawn_shot.is_valid())
	for i in 300:
		for k in found:
			found[k]._physics_process(1.0 / 60.0)
	_check("Death scanned its room", found.death.state >= EnemyDllFcDeath.S_WAIT, "state %d" % found.death.state)
	_check("Franc at its place waits", found.franc.state == EnemyDllFcFranc.S_WAIT, "state %d" % found.franc.state)
	_check("Medusa dormant", found.medusa.state == EnemyDllFcMedusa.S_DORMANT, "state %d" % found.medusa.state)
	print("DONE fails=", fails)
	quit(1 if fails > 0 else 0)
