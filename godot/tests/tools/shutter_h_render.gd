# Debug render (not headless): godot --path godot --script res://tests/tools/shutter_h_render.gd -- <out prefix>
# shutterH (docs/gimmicks/shutterH.md): closed, half open, open (three gates stacked); slab outlined in red, end hurt boxes in yellow.
extends SceneTree
var f := 0
var pre := "user://shutter_h"

class Outline extends Node2D:
	var s: GimmickShutterH
	func _draw() -> void:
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
	for i in 3:
		var s := GimmickShutterH.add_to(so, {"x": 100, "y": 100 + i * 100, "params": [320, 1065353216], "index": i})
		s.cur_x = 100.0 + 320.0 * i * 0.5
		s.position.x = s.cur_x
		var o := Outline.new()
		o.s = s
		o.z_index = 100
		so.add_child(o)

func _physics_process(_d: float) -> bool:
	f += 1
	if f == 20:
		root.get_texture().get_image().save_png(pre + ".png")
	return f > 25
