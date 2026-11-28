# Headless scan: lists baked OPD frames whose PNG is fully transparent (missing sheet extension bug). godot --headless --path godot --script res://tests/tools/blank_frames_scan.gd
extends SceneTree
func _scan(dir: String, out: Array) -> void:
	var d := DirAccess.open(dir)
	if d == null: return
	if d.file_exists("object.json"):
		var data = JSON.parse_string(FileAccess.get_file_as_string(dir + "/object.json"))
		var blank := []
		for i in data.frames.size():
			if data.frames[i].png == null: continue
			var img := Image.load_from_file(ProjectSettings.globalize_path(dir + "/" + data.frames[i].png))
			if img == null: blank.append(str(i) + "?"); continue
			if img.get_used_rect().size == Vector2i.ZERO and data.frames[i].w > 0: blank.append(i)
		out.append([dir, data.frames.size(), blank])
	for s in d.get_directories():
		_scan(dir + "/" + s, out)
func _init() -> void:
	var out := []
	_scan("res://assets", out)
	var nb := 0
	for o in out:
		if o[2].size() > 0:
			nb += 1
			print(o[0], " frames=", o[1], " blank=", o[2])
	print("sheets=", out.size(), " with blank frames=", nb)
	quit()
