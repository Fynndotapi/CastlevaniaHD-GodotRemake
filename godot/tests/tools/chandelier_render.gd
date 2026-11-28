# Debug render (not headless): godot --path godot --script res://tests/tools/chandelier_render.gd -- <out prefix>
# chandelier (docs/gimmicks/chandelier.md): level, left-heavy (+4 deg), right-heavy (-4 deg); the one-way top edge drawn as a red line.
extends SceneTree
var f := 0
var cs: Array = []
var pre := "user://chandelier"

class Line extends Node2D:
	var c: GimmickChandelier
	func _draw() -> void:
		var q := c.quad()
		draw_line(q[0], q[1], Color(1, 0, 0), 1.0)

func _init() -> void:
	SePlayer.enabled = false
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: pre = args[0]
	var bg := ColorRect.new()
	bg.color = Color(0.2, 0.22, 0.3)
	bg.size = Vector2(1280, 720)
	bg.z_index = -4000
	root.add_child(bg)
	var so := StageObjects.new()
	root.add_child(so)
	for i in 3:
		var c := GimmickChandelier.add_to(so, {"x": 200 + i * 400, "y": 200, "params": [0]})
		c.set_physics_process(false)
		c.angle = [0.0, deg_to_rad(4.0), deg_to_rad(-4.0)][i]
		c.rotation = -c.angle
		var l := Line.new()
		l.c = c
		l.z_index = 100
		so.add_child(l)
		cs.append(c)

func _physics_process(_d: float) -> bool:
	f += 1
	if f == 20:
		root.get_texture().get_image().save_png(pre + ".png")
	return f > 25
