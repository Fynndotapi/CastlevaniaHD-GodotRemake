# Debug render (not headless): godot --path godot --script res://tests/tools/medusa_render.gd -- <out prefix>
# Medusa Head (docs/enemies/medusa.md): four heads (two plain, two stone variant: palette 1) on the 700 x 100 zone, started on both edges so both facings fly; the appear
# fade, the weave through the whole crossing, the fade-out past the far edge and the next cycle, then a kill of every head and 5 s after (nothing may be left).
extends SceneTree
var f := 0
var es: Array = []
var stage := Node2D.new()
var pre := "user://medusa"
const ZONE := Rect2(100, 120, 700, 100)

func _init() -> void:
	SePlayer.enabled = false
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: pre = a[0]
	var bg := ColorRect.new()
	bg.color = Color(0.25, 0.3, 0.4)
	bg.size = Vector2(4000, 4000)
	bg.position = Vector2(-2000, -2000)
	bg.z_index = -4000
	root.add_child(bg)
	stage.scale = Vector2(1.5, 1.5)
	stage.position = Vector2(-60, 0)
	root.add_child(stage)
	var zr := ColorRect.new()
	zr.color = Color(0.35, 0.4, 0.5)
	zr.position = ZONE.position
	zr.size = ZONE.size
	zr.z_index = -10
	stage.add_child(zr)
	for i in 4:
		var e := EnemyMedusaHead.new()
		stage.add_child(e)
		e.setup("res://assets/enemies/medusa", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/medusa/enemy.json")), null)
		e.param = 0 if i < 2 else 2
		e.zone = ZONE
		e.delay = 0.4 * i
		e.side_left = i % 2 == 0
		e.side_right = i % 2 == 1
		es.append(e)

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(_d: float) -> bool:
	f += 1
	match f:
		5, 40, 70, 100, 130, 160, 200, 260, 320, 400, 480, 560: _snap("fly%d" % f)
		620:
			for e in es: e.receive_hit(9999.0)
		622, 626, 632, 640, 650, 665, 680, 700: _snap("dead%d" % f)
		930:
			var left := stage.get_children().filter(func(c): return not (c is ColorRect or c is EnemyMedusaHead))
			print("left: ", left.size(), " ", left.map(func(c): return c.get_class()))
			return true
	return false
