# Debug render (not headless): godot --path godot --script res://tests/tools/cloud_render.gd -- <out prefix>
# cloud (docs/gimmicks/cloud.md fix 10): chapter 1 cloud object (p0 = 0, p1 = 50), frames at 0 / 1 / 3 s, camera zoom 1 and 0.5 (the on-screen size must not change).
extends SceneTree
var pre := "user://cloud"
var c: GimmickCloud
var cam: Camera2D
var f := 0
var shots := [[0.0, 1.0], [1.0, 1.0], [3.0, 1.0], [3.0, 0.5]]

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: pre = args[0]
	var bg := ColorRect.new()
	bg.color = Color(0.25, 0.4, 0.7)
	bg.size = Vector2(8000, 8000)
	bg.position = Vector2(-4000, -4000)
	bg.z_index = -4000
	root.add_child(bg)
	var so := Node2D.new()
	root.add_child(so)
	cam = Camera2D.new()
	root.add_child(cam)
	cam.enabled = true
	call_deferred("_cur")
	c = GimmickCloud.add_to(so, {"params": [0, 50]})
	c.rng.seed = 1
	c.set_physics_process(false)

func _process(_dt: float) -> bool:
	if f >= shots.size():
		quit()
		return true
	var z: float = shots[f][1]
	cam.zoom = Vector2(z, z)
	c.zoom = z
	var size := root.get_visible_rect().size / z
	c.view = Rect2(cam.get_screen_center_position() - size * 0.5, size)
	var target: float = shots[f][0]
	var t := 0.0
	if f > 0 and shots[f][0] > shots[f - 1][0]:
		t = shots[f][0] - shots[f - 1][0]
	var n := int(t * 60.0)
	for i in n:
		c.step(1.0 / 60.0)
	c.step(0.0)
	root.get_texture().get_image().save_png("%s_%d.png" % [pre, f])
	f += 1
	return false

func _cur() -> void:
	cam.make_current()
