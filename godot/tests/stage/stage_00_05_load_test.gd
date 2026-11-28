# Headless test: godot --headless --path godot --script res://tests/stage/stage_00_05_load_test.gd
# Chapter 4 (00_05, roadmap M4/03): map + collision, spawn on a floor, set.dat enemies and gimmicks placed (the boss `brau` is built since 2026-11-04: EnemyBrauner), the real boss chest.
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	GameInput.setup()
	_check("chapter 4 -> 00_05", LevelRegistry.stage_of(4) == "00_05")
	_check("BGM cue", StageBgm.cue("00_05") == "BGM_2_3")
	var hit := StageHit.load_bin("res://assets/stage00_05/stage00_05_hit.bin")
	_check("grid 270x152", hit.w == 270 and hit.h == 152, "%dx%d" % [hit.w, hit.h])
	var p := Player.new()
	p.hit = hit
	root.add_child(p)
	p.set_physics_process(false)
	var so := StageObjects.new()
	root.add_child(so)
	so.setup(hit, "00_05", [p])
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
	_check("boss (brau) placed as EnemyBrauner (2026-11-04), dula00 / frank / troop / snip0 / majo spawn, ghost zone", so.boss is EnemyBrauner and so.skipped.is_empty() and so.zones.size() == 1, str(so.skipped))
	var c: GimmickChest = so.boss_chest
	_check("real boss chest exists", c != null and c.type == GimmickChest.BOSS)
	print("DONE fails=", fails)
	quit(1 if fails else 0)
