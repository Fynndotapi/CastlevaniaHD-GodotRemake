# Headless test: godot --headless --path godot --script res://tests/stage/stage_00_02_load_test.gd
# Chapter 3 (00_02, roadmap M4/02): map + collision, spawn on a floor, set.dat enemies and gimmicks placed (Menace `last` is the real boss since 2026-11-03), the real boss chest.
extends SceneTree
var th := TestHarness.new(self)

func _init() -> void:
	await th.setup()
	th.check("chapter 3 -> 00_02", LevelRegistry.stage_of(3) == "00_02")
	th.check("BGM cue", StageBgm.cue("00_02") == "BGM_1_3")
	var hit := StageHit.load_bin("res://assets/stage00_02/stage00_02_hit.bin")
	th.check("grid 248x140", hit.w == 248 and hit.h == 140, "%dx%d" % [hit.w, hit.h])
	var p := Player.new()
	p.hit = hit
	root.add_child(p)
	p.set_physics_process(false)
	var so := StageObjects.new()
	root.add_child(so)
	so.setup(hit, "00_02", [p])
	var sp := so.start_point(0)
	th.check("start point present", sp != Vector2.INF, str(sp))
	var floor_ok := false
	for py in range(int(sp.y), int(sp.y) + 33):   # same search as main._stage_spawn
		if hit.type_at(int(sp.x) >> 4, (py - 1) >> 4) == 0 and hit.type_at(int(sp.x) >> 4, py >> 4) != 0:
			floor_ok = true
			sp.y = py
			break
	th.check("spawn on a floor", floor_ok)
	th.check("spawn body not inside solid", not hit.solid(int(sp.x), int(sp.y) - 1) and not hit.solid(int(sp.x), int(sp.y) - 40))
	th.check("enemies placed", so.static_enemies.size() > 40, str(so.static_enemies.size()))
	th.check("candles placed", so.candles.size() > 0)
	th.check("boss (last, Menace) placed as the real boss, cyupa and zone imps spawn", so.boss is EnemyMenace and not so.skipped.has("last") and not so.skipped.has("cyupa") and not so.skipped.has("frdm") and so.skipped.is_empty() and not so.skipped.has("imp") and so.zones.size() == 2)
	var c: GimmickChest = so.boss_chest
	th.check("real boss chest exists", c != null and c.type == GimmickChest.BOSS)
	th.finish()
