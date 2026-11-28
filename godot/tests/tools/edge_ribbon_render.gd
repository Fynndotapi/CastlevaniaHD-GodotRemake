# Debug render (not headless): godot --path godot --script res://tests/tools/edge_ribbon_render.gd -- <out prefix>
# Yorick's skull kicked in mode 1 (grey trail) and mode 2 (purple / magenta trail): the edge ribbon 0x82234d08 (EdgeRibbon), then 0.5 s after (nothing left).
extends SceneTree

var pre := "user://edge_ribbon"

func _snap(n: String) -> void:
	await process_frame
	await process_frame
	get_root().get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		pre = args[0]
	get_root().size = Vector2i(640, 360)
	var stage := Node2D.new()
	get_root().add_child(stage)
	var bg := ColorRect.new()
	bg.color = Color(0.1, 0.1, 0.15)
	bg.size = Vector2(640, 360)
	bg.z_index = -4000
	stage.add_child(bg)
	var cam := Camera2D.new()
	cam.position = Vector2(320, 180)
	stage.add_child(cam)
	var ks: Array = []
	for m in [1, 2]:
		var k := EnemyYorickSkull.new()
		k.position = Vector2(100, 120 + (m - 1) * 120)
		k.is_solid = func(p: Vector2) -> bool: return p.y > 300.0
		stage.add_child(k)
		k.state = 1
		k.launch(Vector2(250, -170), m)
		ks.append(k)
	for i in 30:
		await physics_frame
	await _snap("flight")
	for k in ks:
		k.queue_free()
	for i in 40:
		await physics_frame
	await _snap("after")
	var left := stage.get_children().filter(func(c): return c is EdgeRibbon)
	print("ribbons left: ", left.size())
	quit()
