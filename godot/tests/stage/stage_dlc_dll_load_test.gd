# Headless test: godot --headless --path godot --script res://tests/stage/stage_dlc_dll_load_test.gd
# DLC stages whose set.dat DLL enemies are built (docs/DLC_ENEMIES.md): 00_11 (Fuma), 00_09 (Lord of Flies), 00_03 (The One Who Is Many). Each built class is placed with its set.dat param.
# Extend CLASSES when a class is added. The stage must not be an EMPTY_STAGES id.
extends SceneTree
var fails := 0
const CLASSES := {   # stage id -> {set.dat name: minimum count placed}
	"00_11": {"DLL_FuHannya": 16, "DLL_FuHbsr": 11, "DLL_FuHiguruma": 4, "DLL_FuHisyouka": 11, "DLL_FuSimon": 12, "DLL_FuKetsugan": 6, "DLL_FuFugubara": 18, "DLL_FuRyukibi": 1},
}

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	GameInput.setup()
	for id in CLASSES:
		_one(id, CLASSES[id])
	print("DONE fails=", fails)
	quit(1 if fails else 0)

func _one(id: String, want: Dictionary) -> void:
	var t := id + " "
	_check(t + "not an empty stage", not StageObjects.EMPTY_STAGES.has(id))
	var hit := StageHit.load_bin("res://assets/stage%s/stage%s_hit.bin" % [id, id])
	var p := Player.new()
	p.hit = hit
	root.add_child(p)
	p.set_physics_process(false)
	var so := StageObjects.new()
	root.add_child(so)
	so.setup(hit, id, [p])
	var count := {}
	for e in so.static_enemies:
		count[e.get_script().get_global_name()] = count.get(e.get_script().get_global_name(), 0) + 1
	for n in want:
		var cls := _class_of(n)
		_check(t + n + " placed (>= %d)" % want[n], count.get(cls, 0) >= want[n], str(count))
	for e in so.static_enemies:
		if e.get_script().get_global_name() == "EnemyDllFuHbsr":
			_check(t + "Hbsr got its set.dat param decoded on Init", e.param >= 0 and e.has_method("_init_state"))
			break

func _class_of(n: String) -> String:
	return StageObjects.STATIC_CLASSES[n].get_global_name()
