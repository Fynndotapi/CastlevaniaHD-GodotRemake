# Headless test: godot --headless --path godot --script res://tests/stage/stage_asset_case_test.gd
# stages/00_03.md fix 2: every enemy and zone name of every stage's set.dat (normal + Hard) resolves (StageObjects._enemy_dir) to an asset folder with
# the EXACT case of the folder on disk (Windows opens `YA_SK7` for `ya_sk7`, an exported build does not: Godot "case mismatch ... will not open when exported").
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	var exact := {}
	for d in DirAccess.get_directories_at(StageObjects.ENEMY_DIR):
		exact[StageObjects.ENEMY_DIR + d] = true
	var names := {}
	var stages := []
	for d in DirAccess.get_directories_at("res://assets"):
		if d.begins_with("stage00"):
			stages.append(d)
	for st in stages:
		for suffix in ["_set.json", "_set_hard.json"]:
			var f := "res://assets/%s/%s%s" % [st, st, suffix]
			if not FileAccess.file_exists(f):
				continue
			var j = JSON.parse_string(FileAccess.get_file_as_string(f))
			for en in j.get("enemies", []) + j.get("zones", []):
				names[en.name] = st
	var bad := []
	var checked := 0
	for n in names:
		if StageObjects.DLC_SPRITES.has(n):
			continue   # DLC folders: explicit lower-case paths
		var dir := StageObjects._enemy_dir(n)
		if not DirAccess.dir_exists_absolute(dir):
			continue   # class without an asset folder (counted in `skipped` by the loader)
		checked += 1
		if not exact.has(dir):
			bad.append("%s -> %s" % [n, dir])
	_check("every resolved enemy folder has the exact on-disk case (%d names checked)" % checked, bad.is_empty() and checked > 40, str(bad))
	_check("YA_SK7 -> ya_sk7", StageObjects._enemy_dir("YA_SK7") == StageObjects.ENEMY_DIR + "ya_sk7", StageObjects._enemy_dir("YA_SK7"))
	print("DONE fails=", fails)
	quit(1 if fails else 0)
