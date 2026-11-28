# Debug render (not headless): godot --path godot --script res://tests/tools/bell_render.gd -- <out prefix>
# bell (docs/gimmicks/bell.md): rest, swing peak to the right (+5 deg), swing peak to the left (-5 deg), with the three collider polygons outlined.
extends SceneTree
var f := 0
var pre := "user://bell"

func _init() -> void:
	SePlayer.enabled = false
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: pre = args[0]
	var so := StageObjects.new()
	root.add_child(so)
	var bg := ColorRect.new()
	bg.color = Color(0.12, 0.1, 0.16)
	bg.size = Vector2(1280, 720)
	bg.z_index = -4000
	so.add_child(bg)
	var poses := [[false, 1, 0.0], [true, 1, 0.5], [true, -1, 0.5]]
	for k in poses.size():
		var b := GimmickBell.add_to(so, {"x": 200 + k * 250, "y": 200})
		b.process_mode = Node.PROCESS_MODE_DISABLED
		b.swinging = poses[k][0]
		b.dir = poses[k][1]
		b.t = poses[k][2]
		if b.spr:
			b.spr.rotation = sin(PI * b.t) * b.dir * deg_to_rad(5.0) if b.swinging else 0.0
		for pp in b._polys:
			var l := Line2D.new()
			l.points = pp
			l.add_point(pp[0])
			l.width = 1.0
			l.default_color = Color(1, 0.2, 0.2)
			l.z_index = 100
			so.add_child(l)

func _physics_process(_d: float) -> bool:
	f += 1
	if f == 12:
		root.get_texture().get_image().save_png("%s.png" % pre)
	return f > 16
