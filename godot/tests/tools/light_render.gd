# Debug render (not headless): godot --path godot --script res://tests/tools/light_render.gd -- <out prefix>
# light (docs/gimmicks/light.md): the lamp at tilt -30 / 0 / +30 deg (quad helper 0x823961a0 read), with the two beam end points marked.
extends SceneTree
var f := 0
var so := Node2D.new()
var g: GimmickLight
var pre := "user://light"

class Mark extends Node2D:
	var pts: Array = []
	func _draw() -> void:
		for p in pts:
			draw_circle(p, 3.0, Color(1, 0.2, 0.2))

func _init() -> void:
	SePlayer.enabled = false
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: pre = args[0]
	var bg := ColorRect.new()
	bg.color = Color(0.15, 0.15, 0.2)
	bg.size = Vector2(4000, 4000)
	bg.position = Vector2(-500, -500)
	bg.z_index = -4000
	root.add_child(bg)
	so.scale = Vector2(3.0, 3.0)
	so.position = Vector2(-4700, -5400)
	root.add_child(so)
	g = GimmickLight.add_to(so, {"x": 1647, "y": 1968, "params": [1, 1106247680, 0]})
	var m := Mark.new()
	m.pts = [g.beam_point(false), g.beam_point(true), g.lamp()]
	m.z_index = 100
	so.add_child(m)

func _physics_process(_d: float) -> bool:
	f += 1
	if f == 14:
		g.message(true)
	if f in [10, 22, 90]:
		root.get_texture().get_image().save_png("%s_%d.png" % [pre, f])
	return f > 95
