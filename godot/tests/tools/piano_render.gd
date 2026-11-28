# Debug render (not headless): godot --path godot --script res://tests/tools/piano_render.gd -- <out prefix>
# piano (docs/gimmicks/piano.md): idle keyboard, then key 9 (white) and key 4 (black) pressed; draw lanes are INFERRED (docs Open).
extends SceneTree
var f := 0
var g: GimmickPiano
var pre := "user://piano"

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
	so.scale = Vector2(1.0, 1.0)
	so.position = Vector2(-1800, -1450)
	root.add_child(so)
	so.process_mode = Node.PROCESS_MODE_DISABLED
	g = GimmickPiano.add_to(so, {"x": 0, "y": 0, "params": [0x000E0001]})

func _physics_process(_d: float) -> bool:
	f += 1
	if f == 5:
		g.press_step(0.1, {9: true, 4: true})
		g.press_step(0.1, {9: true, 4: true})
	if f == 10:
		g.queue_redraw()
	if f == 20:
		root.get_texture().get_image().save_png(pre + ".png")
	return f > 25
