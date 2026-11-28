# Debug render (not headless): godot --path godot --script res://tests/tools/turn_floor_render.gd -- <out prefix>
# turnFloor (docs/gimmicks/turnFloor.md): one plank per turn phase (anim ticks 0, 8, 16, 24, 32, 40, 49) side by side.
extends SceneTree
var f := 0
var pre := "user://turnfloor"

func _init() -> void:
	SePlayer.enabled = false
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: pre = args[0]
	var bg := ColorRect.new()
	bg.color = Color(0.25, 0.3, 0.4)
	bg.size = Vector2(1280, 720)
	bg.z_index = -100
	root.add_child(bg)
	var so := StageObjects.new()
	so.scale = Vector2(2, 2)
	root.add_child(so)
	var i := 0
	for t in [0, 8, 16, 24, 32, 40, 49]:
		var g := GimmickTurnFloor.add_to(so, {"x": 40 + i * 50, "y": 100, "params": [0]})
		g.state = 3
		g.turning = true
		g.clock = float(t) - 1.0
		g.step_state(1.0 / 60.0, false)
		i += 1

func _physics_process(_d: float) -> bool:
	f += 1
	if f == 20:
		root.get_texture().get_image().save_png(pre + ".png")
	return f > 25
