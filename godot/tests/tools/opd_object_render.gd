# Debug render (not headless): godot --path godot --script res://tests/tools/opd_object_render.gd -- <out prefix>
# opdObject: p_opdobj02_00 anims 0..3, p_opdobj03_00, p_opdobj04_00 / 04_01 (anims 0 / 1) on a grey ground, two phases (t = 0 and t = 0.5 s).
extends SceneTree
var f := 0
var pre := "user://opdobj"
var props: Array = []
func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: pre = args[0]
	var bg := ColorRect.new()
	bg.color = Color(0.22, 0.24, 0.3)
	bg.size = Vector2(2000, 2000)
	bg.z_index = -4000
	root.add_child(bg)
	var so := Node2D.new()
	root.add_child(so)
	var x := 90
	for spec in [[2, 0, 0], [2, 0, 1], [2, 0, 2], [2, 0, 3], [3, 0, 0], [4, 0, 0], [4, 1, 0], [4, 1, 1]]:
		props.append(GimmickOpdObject.add_to(so, {"x": x, "y": 300, "params": [spec[0], spec[1], spec[2], 1, 1184645120, 0, 0, 1065353216, 0]}))
		x += 150
	root.size = Vector2i(1280, 720)
func _shot(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])
func _physics_process(_d: float) -> bool:
	f += 1
	if f == 8: _shot("t0")
	elif f == 9:
		for p in props: p.step(0.5)
	elif f == 14: _shot("t05")
	return f > 16
