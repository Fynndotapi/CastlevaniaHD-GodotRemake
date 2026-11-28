# Headless test: godot --headless --path godot --script res://tests/save/last_character_test.gd
# The last picked character is written to the save (0x32c8) and pre-picked at the next boot (V 2026-10-26).
extends SceneTree
var fails := 0

func _eq(name: String, got, want) -> void:
	if got != want:
		fails += 1
		print("FAIL ", name, ": got ", got, " want ", want)

func _init() -> void:
	var tmp := "user://test_last_char.rchd"
	SaveData.path = tmp
	var s := SaveData.new_game()
	_eq("new game starts on Soma", s.block[SaveData.O_LAST_CHAR], 1)
	s.set_byte_at(SaveData.O_LAST_CHAR, 3)
	s.write_file(tmp)
	SaveData.sel_char = SaveData.SOMA
	SaveData.boot()
	_eq("boot pre-picks the saved character", SaveData.sel_char, 3)
	s.set_byte_at(SaveData.O_LAST_CHAR, 0)
	s.write_file(tmp)
	SaveData.sel_char = 2
	SaveData.boot()
	_eq("an unset byte keeps the current pick", SaveData.sel_char, 2)
	# an unreadable file (another format version, damaged) is kept aside, not overwritten by the new save (correctness audit 2026-11-28)
	var junk := FileAccess.open(tmp, FileAccess.WRITE)
	junk.store_buffer(PackedByteArray([0x52, 0x43, 0x48, 0x44, 0, 0, 0, 99, 0, 0, 0, 0]))   # "RCHD", version 99
	junk.close()
	SaveData.boot()
	var dir := ProjectSettings.globalize_path(tmp).get_base_dir()
	var kept: Array = Array(DirAccess.get_files_at(dir)).filter(func(n: String) -> bool: return n.begins_with("test_last_char.rchd.unreadable-"))
	_eq("unreadable save kept aside", kept.size(), 1)
	_eq("a fresh save written in its place", SaveData.load_file(tmp) != null, true)
	for n in kept:
		DirAccess.remove_absolute(dir.path_join(n))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))
	SaveData._booted = false
	print("last_character_test: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(fails)
