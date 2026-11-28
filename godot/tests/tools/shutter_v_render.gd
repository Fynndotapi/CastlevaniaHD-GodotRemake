# Debug render (not headless): godot --path godot --script res://tests/tools/shutter_v_render.gd -- <out prefix>
# shutterV (docs/gimmicks/shutterV.md): types 0..3 closed (left) and open 60 px up (right); solid box red, end hurt boxes yellow, the type-3 strip in the BG.
extends SceneTree
var f := 0
var pre := "user://shutter_v"

class Outline extends Node2D:
	var s: GimmickShutter
	func _draw() -> void:
		if s.active():
			draw_rect(s.rect(), Color(1, 0, 0), false, 1.0)
		for e in s.ends:
			draw_rect(e.box(), Color(1, 1, 0), false, 1.0)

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
	so.process_mode = Node.PROCESS_MODE_DISABLED
	for t in 4:
		for k in 2:
			var s := GimmickShutter.add_to(so, {"x": 40 + t * 80 + k * 40, "y": 60, "params": [t, -60, 1065353216, 288]})
			if k == 1:
				s.y = s.y_open
				s.position.y = s.y
			var o := Outline.new()
			o.s = s
			o.z_index = 100
			so.add_child(o)

func _physics_process(_d: float) -> bool:
	f += 1
	if f == 20:
		root.get_texture().get_image().save_png(pre + ".png")
	return f > 25
