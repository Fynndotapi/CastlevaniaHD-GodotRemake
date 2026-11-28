# Debug render (not headless): godot --path godot --script res://tests/tools/result_splash_render.gd -- <out_prefix>
# Saves the splash at Success state 1 (ghosts), Success hold, Failed fade / hold / melt.
extends SceneTree
var frames := 0
var shots: Array = []
var cur: ResultSplash = null
func _init() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.2, 0.25, 0.35)
	bg.size = Vector2(1280, 720)
	root.add_child(bg)
	root.size = Vector2i(1280, 720)
	shots = [[1, 1.8 + 0.45, "success_appear"], [1, 1.8 + 0.7 + 1.0, "success_hold"], [-1, 0.75, "failed_fade"], [-1, 1.5 + 1.0, "failed_hold"], [-1, 3.5 + 1.0, "failed_melt"], [3, 0.3, "draw_appear"]]
func _process(_d: float) -> bool:
	frames += 1
	var i := frames / 6
	if frames % 6 == 1 and i < shots.size():
		if cur: cur.queue_free()
		cur = ResultSplash.create(shots[i][0])
		root.add_child(cur)
		cur.set_process(false)
		var left: float = shots[i][1] - (1.8 if shots[i][0] == 1 and false else 0.0)
		if shots[i][0] == 3: left = shots[i][1]
		while left > 0.0:
			cur.advance(minf(0.01, left)); left -= 0.01
	if frames % 6 == 5 and i < shots.size():
		var args := OS.get_cmdline_user_args()
		var pre: String = args[0] if args.size() > 0 else "user://splash"
		root.get_texture().get_image().save_png("%s_%s.png" % [pre, shots[i][2]])
	if i >= shots.size():
		quit()
	return false
