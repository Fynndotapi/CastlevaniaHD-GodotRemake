# Debug render (not headless): godot --path godot --script res://tests/tools/hammer_render.gd -- <out prefix>
# hammer draw from the 8 items of 0x823b9ce0 (docs/gimmicks/hammer.md pass 2): raised, swing, struck, two crank steps, reset.
extends SceneTree
var f := 0
var h: GimmickHammer
var pre := "user://hammer"

func _init() -> void:
	SePlayer.enabled = false
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: pre = args[0]
	var bg := ColorRect.new()
	bg.color = Color(0.2, 0.22, 0.3)
	bg.size = Vector2(2000, 1500)
	bg.position = Vector2(-500, -300)
	bg.z_index = -4000
	root.add_child(bg)
	var so := StageObjects.new()
	so.scale = Vector2(0.45, 0.45)
	so.position = Vector2(-500, -50)
	root.add_child(so)
	h = GimmickHammer.add_to(so, {"x": 1856, "y": 416, "params": [8]})
	h.set_physics_process(false)
	h.step(1.0 / 60.0)
	h.message(true)

func _physics_process(_d: float) -> bool:
	f += 1
	h.step(1.0 / 60.0)
	h.queue_redraw()
	if f in [10, 50, 100, 120, 180, 260]:
		root.get_texture().get_image().save_png("%s_%d.png" % [pre, f])
	if f == 150:
		h.hit_gear()
	return f > 262
