# Debug render (not headless): godot --path godot --script res://tests/tools/diffusion_floor_render.gd -- <out prefix>
# diffusionFloor: one strength-5 burst of each kind (0 maobj0, 1 bijou0, 2 / 3 laaob), shots 0.15 s and 0.5 s after.
extends SceneTree
class StubSo extends Node2D:
	var hit: StageHit = null
	var players: Array = []
var f := 0
var g: GimmickDiffusionFloor
var pre := "user://diffusion"

func _init() -> void:
	SePlayer.enabled = false
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: pre = args[0]
	var bg := ColorRect.new()
	bg.color = Color(0.15, 0.15, 0.2)
	bg.size = Vector2(2000, 2000)
	bg.z_index = -4000
	root.add_child(bg)
	var so := StubSo.new()
	so.scale = Vector2(3, 3)
	root.add_child(so)
	g = GimmickDiffusionFloor.add_to(so, {"params": [0, 0, 0, 10, 10, 1, 0, 0, 10, 10, 2, 0, 0, 10, 10, 3, 0, 0, 10, 10]})

func _physics_process(_d: float) -> bool:
	f += 1
	if f == 5:
		for k in 4:
			g.burst(Vector2(70 + k * 90, 120), k, 5)
	if f in [14, 35]:
		root.get_texture().get_image().save_png("%s_%d.png" % [pre, f])
	return f > 40
