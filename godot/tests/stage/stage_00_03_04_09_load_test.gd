# Headless test: godot --headless --path godot --script res://tests/stage/stage_00_03_04_09_load_test.gd
# DLC chapters 7 / 8 / 9 (00_04 / 00_03 / 00_09, roadmap M4/06..07): left EMPTY_STAGES 2026-11-06; map + collision, spawn on a floor,
# the built set.dat enemies and candles placed, unbuilt classes skipped (not crashing), the stand-in boss chest.
extends SceneTree
var th := TestHarness.new(self)
const STAGES := {"00_04": [7, 60], "00_03": [8, 40], "00_09": [9, 30]}   # chapter, minimum static enemies placed

func _init() -> void:
	await th.setup()
	for id in STAGES:
		_one(id, STAGES[id])
	th.finish()

func _one(id: String, d: Array) -> void:
	var t := id + " "
	th.check(t + "chapter mapping", LevelRegistry.stage_of(d[0]) == id)
	th.check(t + "not an empty stage", not StageObjects.EMPTY_STAGES.has(id))
	var hit := StageHit.load_bin("res://assets/stage%s/stage%s_hit.bin" % [id, id])
	var p := Player.new()
	p.hit = hit
	root.add_child(p)
	p.set_physics_process(false)
	var so := StageObjects.new()
	root.add_child(so)
	so.setup(hit, id, [p])
	var sp := so.start_point(0)
	th.check(t + "start point present", sp != Vector2.INF, str(sp))
	th.check(t + "spawn on a floor", so.debug_chest_floor(int(sp.x), int(sp.y)) >= 0)
	th.check(t + "enemies placed", so.static_enemies.size() >= d[1], str(so.static_enemies.size()))
	th.check(t + "candles placed", so.candles.size() > 0, str(so.candles.size()))
	print("INFO ", t, "skipped (no class yet): ", so.skipped)
	th.check(t + "boss chest exists", so.boss_chest != null and so.boss_chest.type == GimmickChest.BOSS)
