# Debug render (not headless): godot --path godot --script res://tests/tools/foot_switch_render.gd -- <out prefix>
# footSwitch (docs/gimmicks/footSwitch.md): up (offset -4), half way down, down, half way up on a floor strip.
extends SceneTree
var f := 0
var pre := "user://foot_switch"

func _init() -> void:
	SePlayer.enabled = false
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: pre = args[0]
	var so := Node2D.new()
	root.add_child(so)
	var bg := ColorRect.new()
	bg.color = Color(0.12, 0.1, 0.16)
	bg.size = Vector2(1280, 720)
	bg.z_index = -4000
	so.add_child(bg)
	var floor_r := ColorRect.new()
	floor_r.color = Color(0.3, 0.25, 0.2)
	floor_r.position = Vector2(0, 150)
	floor_r.size = Vector2(1280, 60)
	floor_r.z_index = -3999
	so.add_child(floor_r)
	var poses := [[1, 0.0], [2, 0.05], [3, 0.0], [4, 0.05]]
	for k in poses.size():
		var sw := FootSwitch.new()
		sw.position = Vector2(150 + k * 250, 150)
		so.add_child(sw)
		sw.build()
		sw.state = poses[k][0]
		sw.t = poses[k][1]
		sw.process_mode = Node.PROCESS_MODE_DISABLED
		sw._draw_plate()

func _physics_process(_d: float) -> bool:
	f += 1
	if f == 12:
		root.get_texture().get_image().save_png("%s.png" % pre)
	return f > 16
