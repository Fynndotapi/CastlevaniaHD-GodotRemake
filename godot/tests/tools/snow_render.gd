# Debug render (not headless): godot --path godot --script res://tests/tools/snow_render.gd -- <out prefix>
# snow: an area (mode 1) after 3 s and 8 s; 1 px flakes, alpha up to 0.7 (docs/gimmicks/snow.md pass 2); the colour (white) is INFERRED.
extends SceneTree
var f := 0
var pre := "user://snow"
func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: pre = args[0]
	var bg := ColorRect.new()
	bg.color = Color(0.15, 0.15, 0.2)
	bg.size = Vector2(2000, 2000)
	bg.z_index = -4000
	root.add_child(bg)
	var so := Node2D.new()
	so.scale = Vector2(1, 1)
	root.add_child(so)
	GimmickSnow.add_to(so, {"x": 40, "y": 40, "params": [1, 70, 1200, 220]})
func _physics_process(_d: float) -> bool:
	f += 1
	if f in [20, 180, 480]:
		root.get_texture().get_image().save_png("%s_%d.png" % [pre, f])
	return f > 485
