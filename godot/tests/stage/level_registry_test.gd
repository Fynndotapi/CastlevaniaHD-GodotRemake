# Headless test: godot --headless --path godot --script res://tests/stage/level_registry_test.gd
# Lobby level registry (stage/level_registry.gd, resources in stage/levels/): every resource loads, order is by number, chapters 1-11 unchanged.
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	var files := Array(DirAccess.get_files_at(LevelRegistry.DIR)).filter(func(f): return f.ends_with(".tres"))
	var all := LevelRegistry.all()
	_check("every .tres in stage/levels loads as a LevelDef", all.size() == files.size() and files.size() >= 11, "%d / %d" % [all.size(), files.size()])
	var nums := all.map(func(d): return d.number)
	var sorted := nums.duplicate()
	sorted.sort()
	_check("ordered by number, unique", nums == sorted and nums.size() == nums.duplicate().size() and sorted.size() == _uniq(sorted).size(), str(nums))
	var stages := ["00_00", "00_01", "00_02", "00_05", "00_07", "00_08", "00_04", "00_03", "00_09", "00_10", "00_11"]
	var ok := true
	for i in 11:
		ok = ok and LevelRegistry.stage_of(i + 1) == stages[i] and LevelRegistry.title_of(i + 1) != "" and LevelRegistry.has_records(i + 1)
	_check("chapters 1-11: stage ids, titles, records", ok)
	_check("chapter 1 title", LevelRegistry.title_of(1) == "Caught in the Cradle of Decay")
	_check("unknown number -> no stage", LevelRegistry.stage_of(12) == "" and LevelRegistry.get_def(12) == null)
	var s := SaveData.new()
	_check("fresh save lists chapter 1 (+ always-open levels)", LevelRegistry.open_numbers(s, false).slice(0, 1) == [1])
	if LevelRegistry.get_def(999) != null:
		var d := LevelRegistry.get_def(999)
		_check("level 999 is last, always listed, no records, stage test_mp", nums[nums.size() - 1] == 999 and d.unlock == LevelDef.Unlock.ALWAYS and not d.records and d.stage_id == TestLevel.ID)
		_check("level 999 listed on Normal and Hard, last", LevelRegistry.open_numbers(s, false).back() == 999 and LevelRegistry.open_numbers(s, true).back() == 999)
	print("DONE fails=", fails)
	quit(1 if fails else 0)

func _uniq(a: Array) -> Array:
	var out := []
	for x in a:
		if x not in out:
			out.append(x)
	return out
