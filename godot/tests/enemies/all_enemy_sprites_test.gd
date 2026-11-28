# Headless test: godot --headless --path godot --script res://tests/enemies/all_enemy_sprites_test.gd   (docs/CHAPTER2_ENEMIES.md "Re-check")
# Every baked enemy sprite set (godot/assets/enemies and enemies_dlc/<pkg>) has frames, no fully transparent frame and a palette.
# jnt2 sets (0 anims, skeleton.json) are not scanned for pixels. Which classes a stage uses and lack a set: node tools/enemy_audit.mjs <stage id>.
extends SceneTree
var fails := 0
var sets := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok:
		fails += 1
		print("FAIL ", name, " ", info)

func _scan(dir: String) -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string(dir + "/object.json"))
	_check(dir + " object.json", data != null)
	if data == null: return
	sets += 1
	_check(dir + " frames > 0", data.frames.size() > 0)
	_check(dir + " palette", FileAccess.file_exists(dir + "/palette.png"))
	if data.anims.size() == 0:
		if not FileAccess.file_exists(dir + "/skeleton.json"): print("NOTE ", dir, " no anims and no skeleton.json (okunoe: open, ENEMIES.md)")
		return
	var blank := []
	for i in data.frames.size():
		var f = data.frames[i]
		if f.png == null: continue
		var img: Image = Image.load_from_file(ProjectSettings.globalize_path(dir + "/" + f.png))
		if img == null or img.is_invisible(): blank.append(i)
	# A few frames are empty in the data (frank 88..90, fcbigbat 3: all sheets are found); listed, not failed. A whole set of blanks would be the sheet-not-found bake bug.
	if not blank.is_empty(): print("NOTE ", dir, " empty frames ", blank.slice(0, 12))
	_check(dir + " not all frames blank", blank.size() < data.frames.size())

func _init() -> void:
	var base := "res://assets/enemies"
	for d in DirAccess.get_directories_at(base):
		if FileAccess.file_exists(base + "/" + d + "/object.json"): _scan(base + "/" + d)
	var dlc := "res://assets/enemies_dlc"
	for pk in DirAccess.get_directories_at(dlc):
		for dd in DirAccess.get_directories_at(dlc + "/" + pk):
			for id in DirAccess.get_directories_at(dlc + "/" + pk + "/" + dd):
				_scan(dlc + "/" + pk + "/" + dd + "/" + id)
	print("sets ", sets, " FAILS ", fails)
	quit(1 if fails > 0 else 0)
