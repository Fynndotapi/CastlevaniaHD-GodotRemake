# Debug (not a test): godot --headless --path godot --script res://tests/tools/stage_enemies_probe.gd -- <stage id, e.g. 00_01 (the id after "stage")> [seconds, default 8]
# Loads a stage WITH its set.dat content (removes it from StageObjects.EMPTY_STAGES), runs it, and prints which enemy classes were placed, which were skipped (no class yet) and the zone pool.
extends SceneTree
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var sid := a[0] if a.size() > 0 else "00_01"
	var secs := float(a[1]) if a.size() > 1 else 8.0
	StageObjects.EMPTY_STAGES = []
	var hit := StageHit.load_bin(StageLoader.stage_dir(sid) + "_hit.bin")
	var p := Node2D.new()
	var stand_in := GDScript.new()   # gimmicks read the player's body_rect(): a bare Node2D raised SCRIPT ERRORs
	stand_in.source_code = "extends Node2D\nfunc body_rect() -> Rect2:\n\treturn Rect2(position + Vector2(-4, -39), Vector2(8, 39))\n"
	stand_in.reload()
	p.set_script(stand_in)
	p.position = Vector2(400, 400)
	root.add_child(p)
	var so := StageObjects.new()
	root.add_child(so)
	so.setup(hit, sid, [p])
	var count := {}
	for e in so.static_enemies:
		var n: String = e.asset_dir.get_file()
		count[n] = count.get(n, 0) + 1
	print("stage ", sid, " static enemies: ", count, " skipped: ", so.skipped, " candles: ", so.candles.size())
	for i in int(secs * 60.0):
		await physics_frame
	print("DONE enemy_count=", so.enemy_count)
	quit()
