# Debug render (not headless): godot --path godot --script res://tests/tools/sluice_render.gd -- <out_prefix>
# Loads stage00_00 (main.tscn), parks Soma beside the drain gate, pulls the lever and saves the view at a few moments of the drain
# (physics ticks after the pull: start anim, waterfall early / late, end anim).
extends SceneTree
const MOMENTS := {1: "rest", 12: "gate_closing", 25: "start", 120: "loop", 300: "loop_late", 380: "end"}
var ticks := 0
var pulled := -1
var main: Node

func _init() -> void:
	main = load("res://main/main.tscn").instantiate()
	root.add_child(main)

# Crop of the pool A / gate / pool B area (the camera shows more), upscaled.
func _save(pre: String, tag: String) -> void:
	var img := root.get_texture().get_image()
	var ct := root.get_canvas_transform()
	var sp: Vector2 = ct * Vector2(1090, 1390)
	var sz: Vector2 = ct.get_scale() * Vector2(340, 540)
	var crop := img.get_region(Rect2i(Vector2i(sp), Vector2i(sz)).intersection(Rect2i(Vector2i.ZERO, img.get_size())))
	if crop.get_width() > 0:
		crop.resize(crop.get_width() * 2, crop.get_height() * 2, Image.INTERPOLATE_NEAREST)
		crop.save_png("%s_%s.png" % [pre, tag])
	img.save_png("%s_%s_full.png" % [pre, tag])

func _physics_process(_d: float) -> bool:
	ticks += 1
	var p: Player = main.player
	if p == null or ticks < 5:
		return false
	if pulled < 0:
		p.position = Vector2(1460, 1568); p.fx = 1460.0; p.fy = 1568.0
		if ticks >= 260:
			for o in main.objs.get_children():
				if o is GimmickSluice: o.message(true)
			pulled = ticks
		return false
	var k := ticks - pulled
	if MOMENTS.has(k):
		var args := OS.get_cmdline_user_args()
		var pre: String = args[0] if args.size() > 0 else "user://sluice"
		_save(pre, MOMENTS[k])
	return k > 400
