# Headless test: godot --headless --path godot --script res://tests/stage/stage_00_02_load_test.gd
# Chapter 3 (00_02, roadmap M4/02): map + collision, spawn on a floor, set.dat enemies and gimmicks placed (Menace `last` is the real boss since 2026-11-03), the real boss chest.
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	GameInput.setup()
	_check("chapter 3 -> 00_02", LevelRegistry.stage_of(3) == "00_02")
	_check("BGM cue", StageBgm.cue("00_02") == "BGM_1_3")
	var hit := StageHit.load_bin("res://assets/stage00_02/stage00_02_hit.bin")
	_check("grid 248x140", hit.w == 248 and hit.h == 140, "%dx%d" % [hit.w, hit.h])
	var p := Player.new()
	p.hit = hit
	root.add_child(p)
	p.set_physics_process(false)
	var so := StageObjects.new()
	root.add_child(so)
	so.setup(hit, "00_02", [p])
	var sp := so.start_point(0)
	_check("start point present", sp != Vector2.INF, str(sp))
	var floor_ok := false
	for py in range(int(sp.y), int(sp.y) + 33):   # same search as main._stage_spawn
		if hit.type_at(int(sp.x) >> 4, (py - 1) >> 4) == 0 and hit.type_at(int(sp.x) >> 4, py >> 4) != 0:
			floor_ok = true
			sp.y = py
			break
	_check("spawn on a floor", floor_ok)
	_check("spawn body not inside solid", not hit.solid(int(sp.x), int(sp.y) - 1) and not hit.solid(int(sp.x), int(sp.y) - 40))
	_check("enemies placed", so.static_enemies.size() > 40, str(so.static_enemies.size()))
	_check("candles placed", so.candles.size() > 0)
	_check("boss (last, Menace) placed as the real boss, cyupa and zone imps spawn", so.boss is EnemyMenace and not so.skipped.has("last") and not so.skipped.has("cyupa") and not so.skipped.has("frdm") and so.skipped.is_empty() and not so.skipped.has("imp") and so.zones.size() == 2)
	var c: GimmickChest = so.boss_chest
	_check("real boss chest exists", c != null and c.type == GimmickChest.BOSS)
	print("DONE fails=", fails)
	quit(1 if fails else 0)
