# Tool (not a test): godot --headless --path godot --script res://tests/tools/boss_arena_dump.gd -- 00_07 [x0 y0 x1 y1 in tiles]
# Prints the hit grid around a stage's boss (# solid, . empty, other = type digit), the spawn, doors, boss chest: used to choose the debug end chest spot.
extends SceneTree
func _init() -> void:
	GameInput.setup()
	var args := OS.get_cmdline_user_args()
	var id: String = args[0]
	var hit := StageHit.load_bin("res://assets/%s/stage%s_hit.bin" % ["stage00" if id == "00_00" else "stage" + id, id])
	var d := StageObjects.load_data(id)
	var bx := 0; var by := 0
	for en in d.enemies:
		if en.name in ["fafni","puppet","last","asyu","brau","death","x1dr00","DLL_Region","DLL_PsBeel","DLL_FcDracula"]:
			bx = int(en.x) >> 4; by = int(en.y) >> 4
	var x0 := bx - 36; var x1 := bx + 36; var y0 := by - 8; var y1 := by + 16
	if args.size() >= 5:
		x0 = int(args[1]); y0 = int(args[2]); x1 = int(args[3]); y1 = int(args[4])
	var marks := {}
	for o in d.objects:
		if o.name == "bossDoor": marks[Vector2i(int(o.x) >> 4, int(o.y) >> 4)] = "D"
		if o.name == "treasureBox": marks[Vector2i(int(o.x) >> 4, int(o.y) >> 4)] = str(o.fields.type)
	for s in d.spawns: marks[Vector2i(int(s.x) >> 4, int(s.y) >> 4)] = "S"
	marks[Vector2i(bx, by)] = "B"
	print("stage ", id, " size ", hit.w, "x", hit.h, " boss tile ", bx, ",", by, " window ", x0, ",", y0, "-", x1, ",", y1)
	for y in range(max(0, y0), min(hit.h, y1)):
		var line := "%3d " % y
		for x in range(max(0, x0), min(hit.w, x1)):
			if marks.has(Vector2i(x, y)): line += marks[Vector2i(x, y)]
			else:
				var t := hit.type_at(x, y)
				line += "." if t == 0 else ("#" if t == 1 else str(t))
		print(line)
	quit()
