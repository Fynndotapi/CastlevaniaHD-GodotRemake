# Headless test: godot --headless --path godot --script res://tests/stage/stage_00_07_08_load_test.gd
# Chapters 5 and 6 (00_07 / 00_08, roadmap M4/04..05): map + collision, spawn on a floor, set.dat enemies and candles placed (only the unbuilt boss skipped), the real boss chest.
extends SceneTree
var fails := 0
const STAGES := {"00_07": [5, "death", 60], "00_08": [6, "x1dr00", 45]}   # chapter, boss class, minimum static enemies

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	GameInput.setup()
	for id in STAGES:
		_one(id, STAGES[id])
	print("DONE fails=", fails)
	quit(1 if fails else 0)

func _one(id: String, d: Array) -> void:
	var t := id + " "
	_check(t + "chapter mapping", LevelRegistry.stage_of(d[0]) == id)
	_check(t + "not an empty stage", not StageObjects.EMPTY_STAGES.has(id))
	var hit := StageHit.load_bin("res://assets/stage%s/stage%s_hit.bin" % [id, id])
	var p := Player.new()
	p.hit = hit
	root.add_child(p)
	p.set_physics_process(false)
	var so := StageObjects.new()
	root.add_child(so)
	so.setup(hit, id, [p])
	var sp := so.start_point(0)
	_check(t + "start point present", sp != Vector2.INF, str(sp))
	_check(t + "spawn on a floor", so.debug_chest_floor(int(sp.x), int(sp.y)) >= 0)
	_check(t + "enemies placed", so.static_enemies.size() >= d[2], str(so.static_enemies.size()))
	_check(t + "candles placed", so.candles.size() > 0, str(so.candles.size()))
	_check(t + "the real boss is placed from set.dat (nothing counted as unbuilt)", so.boss != null and so.boss.get_meta("set_name") == d[1] and so.skipped.is_empty(), str(so.skipped))
	_check(t + "debug end chest placed", so.debug_chest != null and so.debug_chest.type == GimmickChest.BOSS and not so.debug_chest.dormant)
	var c: GimmickChest = so.boss_chest
	_check(t + "real boss chest exists", c != null and c.type == GimmickChest.BOSS)
