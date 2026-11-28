# Debug render (not headless): godot --path godot --script res://tests/tools/pendulum_render.gd -- <out prefix>
# furiko (docs/gimmicks/furiko.md): each type 0..4 at -amp / 0 / +amp (columns), the bob box outlined.
extends SceneTree
var f := 0
var pre := "user://pendulum"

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
	var f32 := func(v: float) -> int:
		var bb := PackedByteArray(); bb.resize(4); bb.encode_float(0, v)
		return bb.decode_u32(0)
	for t in 5:
		for k in 3:
			var g := GimmickPendulum.add_to(so, {"x": 100 + t * 250, "y": 20 + k * 0, "params": [t, 0, f32.call(30.0), f32.call(4.0), f32.call(0.0)]})
			g.pivot = Vector2(100 + t * 250 + (k - 1) * 70, 20)
			g.process_mode = Node.PROCESS_MODE_DISABLED
			g.phase = [PI * 1.5, 0.0, PI * 0.5][k]
			g._place()
			var l := Line2D.new()
			l.points = PackedVector2Array([g.rect().position, g.rect().position + Vector2(g.rect().size.x, 0), g.rect().end, g.rect().position + Vector2(0, g.rect().size.y), g.rect().position])
			l.width = 1.0
			l.default_color = Color(1, 0.2, 0.2)
			l.z_index = 100
			so.add_child(l)

func _physics_process(_d: float) -> bool:
	f += 1
	if f == 12:
		root.get_texture().get_image().save_png("%s.png" % pre)
	return f > 16
