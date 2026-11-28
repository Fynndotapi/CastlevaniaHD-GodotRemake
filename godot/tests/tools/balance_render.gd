# Debug render (not headless): godot --path godot --script res://tests/tools/balance_render.gd -- <out prefix>
# balance (docs/gimmicks/balance.md "Draw read"): chapter 1 scale (p0 96, p1 136) level, then pressed 40 px (left pan lower, moving hooks).
extends SceneTree
var f := 0
var b: GimmickBalance
var pre := "user://balance"

func _init() -> void:
	SePlayer.enabled = false
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: pre = args[0]
	var bg := ColorRect.new()
	bg.color = Color(0.2, 0.22, 0.3)
	bg.size = Vector2(4000, 4000)
	bg.position = Vector2(-500, -500)
	bg.z_index = -4000
	root.add_child(bg)
	var so := StageObjects.new()
	so.position = Vector2(-1000 + 640, -400)
	root.add_child(so)
	so.process_mode = Node.PROCESS_MODE_DISABLED
	b = GimmickBalance.add_to(so, {"x": 1000, "y": 500, "params": [96, 136]})
	b.draw_node.process_mode = Node.PROCESS_MODE_ALWAYS

func _physics_process(_d: float) -> bool:
	f += 1
	if f == 10:
		root.get_texture().get_image().save_png(pre + "_level.png")
		b.offset = 40.0
		b.moving = true
	if f == 20:
		root.get_texture().get_image().save_png(pre + "_pressed.png")
	return f > 25
