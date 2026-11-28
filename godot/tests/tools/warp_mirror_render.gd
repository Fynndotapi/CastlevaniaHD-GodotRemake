# Debug render (not headless): godot --path godot --script res://tests/tools/warp_mirror_render.gd -- <out_prefix>
# Loads stage00_00, parks Soma in the mirror at (2880, 2116) and saves a crop of both mirrors (the reflection in the paired mirror), mid-walk and after the move.
extends SceneTree
var ticks := 0
var main: Node
var wm: GimmickWarpMirror
var go := -1

func _init() -> void:
	main = load("res://main/main.tscn").instantiate()
	root.add_child(main)

func _save(tag: String) -> void:
	var args := OS.get_cmdline_user_args()
	var pre: String = args[0] if args.size() > 0 else "user://warp_mirror"
	var img := root.get_texture().get_image()
	var ct := root.get_canvas_transform()
	var sp: Vector2 = ct * Vector2(2650, 2010)
	var sz: Vector2 = ct.get_scale() * Vector2(320, 140)
	var crop := img.get_region(Rect2i(Vector2i(sp), Vector2i(sz)).intersection(Rect2i(Vector2i.ZERO, img.get_size())))
	if crop.get_width() > 0:
		crop.resize(crop.get_width() * 3, crop.get_height() * 3, Image.INTERPOLATE_NEAREST)
		crop.save_png("%s_%s.png" % [pre, tag])
	img.save_png("%s_%s_full.png" % [pre, tag])

func _physics_process(_d: float) -> bool:
	ticks += 1
	var p: Player = main.player
	if p == null or ticks < 5:
		return false
	if wm == null:
		for o in main.objs.get_children():
			if o is GimmickWarpMirror:
				wm = o
	if go < 0:
		p.position = Vector2(2850, 2112); p.fx = 2850.0; p.fy = 2112.0
		if ticks == 260:
			_save("idle")
			wm.use_pressed = func() -> bool: return true
			go = ticks
		return false
	var k := ticks - go
	if k == 1:
		wm.use_pressed = Callable()
	if k == 12:
		_save("walk")
	if k == 60:
		_save("after")
	return k > 70
