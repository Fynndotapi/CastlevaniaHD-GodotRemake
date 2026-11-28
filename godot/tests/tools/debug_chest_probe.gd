# Tool: godot --headless --path godot --script res://tests/tools/debug_chest_probe.gd -- [stage ids]
# Prints, per stage with a boss, the boss, the spawn and the debug end chest spot (+ rooms and path length) from StageObjects.
extends SceneTree
func _init() -> void:
	GameInput.setup()
	var ids: Array = OS.get_cmdline_user_args()
	if ids.is_empty():
		ids = ["00_00", "00_01", "00_02", "00_03", "00_04", "00_05", "00_07", "00_08", "00_09", "00_10", "00_11"]
	for id in ids:
		var hit := StageHit.load_bin("res://assets/%s/stage%s_hit.bin" % ["stage00" if id == "00_00" else "stage" + id, id])
		var p := Player.new()
		p.hit = hit
		root.add_child(p)
		p.set_physics_process(false)
		var so := StageObjects.new()
		root.add_child(so)
		so.setup(hit, id, [p])
		var b = so.boss
		var line := "%s boss=%s spawn=%s " % [id, "-" if b == null else str(b.get_meta("set_name", "?")) + str(b.position), so.start_point(0)]
		if so.debug_chest != null and b != null:
			var r := DebugEndChest.find(hit, [so.start_point(0)], b.position)
			line += "chest=%s reached=%s path=%d room(chest)=%d room(boss)=%d realchest=%s n=%s" % [so.debug_chest.position, r.reached, r.path.size(), hit.room_px(so.debug_chest.position + Vector2(0, -8)), hit.room_px(b.position), so.boss_chest.position, r.get("n", -1)]
		else:
			line += "NO debug chest"
		print(line)
	quit()
