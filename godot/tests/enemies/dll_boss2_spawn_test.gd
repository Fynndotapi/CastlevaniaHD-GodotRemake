# Headless test: godot --headless --path godot --script res://tests/enemies/dll_boss2_spawn_test.gd   (docs/enemies/DLL_Region.md, DLL_PsBeel.md, DLL_FcDracula.md)
# 00_03 / 00_09 / 00_10 spawn Region / PsBeel / FcDracula through StageObjects (set.dat points, param, wired room_at / spawn_shot / players) and they run a few seconds without errors.
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _spawn(stage: String, cls) -> Node:
	var hit := StageHit.load_bin("res://assets/stage%s/stage%s_hit.bin" % [stage, stage])
	var p := Player.new()
	p.hit = hit
	root.add_child(p)
	p.set_physics_process(false)
	p.set_physics_process(false)
	p.set_process(false)
	p.set_process_input(false)
	var so := StageObjects.new()
	root.add_child(so)
	so.setup(hit, stage, [p])
	for e in so.static_enemies:
		if is_instance_of(e, cls):
			return e
	return null

func _init() -> void:
	SePlayer.enabled = false
	GameInput.setup()
	var r = _spawn("00_03", EnemyDllRegion)
	_check("00_03 spawns DLL_Region with param 0x25025 and a stats row", r != null and r.max_hp > 0.0 and r.param == 0x25025 and r.room_at.is_valid() and r.spawn_shot.is_valid(), "" if r == null else "hp %.0f param %x" % [r.max_hp, r.param])
	var b = _spawn("00_09", EnemyDllPsBeel)
	_check("00_09 spawns DLL_PsBeel with its param and a stats row", b != null and b.max_hp > 0.0 and b.param != 0 and b.room_at.is_valid() and b.spawn_shot.is_valid(), "" if b == null else "hp %.0f param %x" % [b.max_hp, b.param])
	var d = _spawn("00_10", EnemyDllFcDracula)
	_check("00_10 spawns DLL_FcDracula with a stats row", d != null and d.max_hp > 0.0 and d.room_at.is_valid() and d.spawn_shot.is_valid(), "" if d == null else "hp %.0f" % d.max_hp)
	for i in 300:
		for e in [r, b, d]:
			if e != null:
				e._physics_process(1.0 / 60.0)
	_check("all three ran 5 s (scan done, no errors)", r.state != EnemyDllRegion.S_DEATH and b.wps.size() == 9 and d.cols > 1)
	print("DONE fails=", fails)
	quit(1 if fails > 0 else 0)
