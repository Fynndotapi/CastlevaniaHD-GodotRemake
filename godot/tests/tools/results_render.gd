# Debug render (not headless): godot --path godot --script res://tests/tools/results_render.gd -- <out_prefix>
# Draws the Results page with sample values (solo, then the online variant with a team ranking) and saves the viewport to PNGs.
extends SceneTree
var frames := 0
var r: ResultsScreen = null

func _make(online: bool) -> ResultsScreen:
	var x := ResultsScreen.new()
	x.values = [1234, 560, 300, 4500, 1000, 7594]
	x.clear_time = 75.239
	if online:
		x.online = true
		x.members = [{"name": "Soma", "total": 7594}, {"name": "Alucard", "total": 7594}, {"name": "Jonathan", "total": 3000}]
	return x

func _process(_d: float) -> bool:
	frames += 1
	var args := OS.get_cmdline_user_args()
	var pre: String = args[0] if args.size() > 0 else "user://results"
	if frames == 1:
		r = _make(false)
		root.add_child(r)
	elif frames == 30:
		root.get_texture().get_image().save_png(pre + "_solo.png")
		r.queue_free()
		r = _make(true)
		root.add_child(r)
	elif frames == 60:
		root.get_texture().get_image().save_png(pre + "_online.png")
		quit()
	return false
