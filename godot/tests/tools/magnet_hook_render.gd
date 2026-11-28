# Debug render (not headless): godot --path godot --script res://tests/tools/magnet_hook_render.gd -- <out prefix>
# magnetHook (docs/gimmicks/magnetHook.md): an anchor cluster (3 points, the stage-00 object at (2926, 740)) on a dark background, layer 2.
extends SceneTree
var f := 0
var pre := "user://magnet_hook"

func _init() -> void:
	SePlayer.enabled = false
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: pre = args[0]
	var so := Node2D.new()
	root.add_child(so)
	var bg := ColorRect.new()
	bg.color = Color(0.12, 0.1, 0.16)
	bg.size = Vector2(1280, 720)
	bg.z_index = -3000
	so.add_child(bg)
	var h := GimmickMagnetHook.add_to(so, {"x": 2926, "y": 740, "params": [60, 40, 60, 90, 60, 140, 130, 90]})

func _physics_process(_d: float) -> bool:
	f += 1
	if f in [10, 30]:
		root.get_texture().get_image().save_png("%s_%d.png" % [pre, f])
	return f > 32
