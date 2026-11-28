# Debug render (not headless): godot --path godot --script res://tests/tools/viscera_render.gd -- <out prefix>
# viscera (docs/gimmicks/viscera.md): the tunnel disc at (1952, 1152), frames at 0 / 1 / 2 / 3 / 4 s (wobble + scroll visible).
extends SceneTree
var f := 0
var so := Node2D.new()
var g: GimmickViscera
var pre := "user://viscera"

func _init() -> void:
	SePlayer.enabled = false
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: pre = args[0]
	var bg := ColorRect.new()
	bg.color = Color(0.1, 0.1, 0.12)
	bg.size = Vector2(4000, 4000)
	bg.position = Vector2(-500, -500)
	bg.z_index = -4000
	root.add_child(bg)
	so.scale = Vector2(0.3, 0.3)
	so.position = Vector2(400, 300) - Vector2(1952, 1152) * 0.3
	root.add_child(so)
	g = GimmickViscera.add_to(so, {"x": 1952, "y": 1152, "params": [8, 1, 1200, 32, 2, 12, -1, 0x333333ff, 0x41200000, 0x40e00000]})

func _physics_process(_d: float) -> bool:
	f += 1
	if f in [5, 65, 125, 185, 245]:
		root.get_texture().get_image().save_png("%s_%d.png" % [pre, f])
	return f > 250
