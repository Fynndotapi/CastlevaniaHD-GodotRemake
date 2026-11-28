# Debug render (not headless): godot --path godot --script res://tests/tools/draw_bridge_render.gd -- <out_prefix>
# Loads stage00_00 (main.tscn), parks Soma left of the bridge hinge (1383, 1192) and saves a crop of the raised, mid-fall and landed deck (chain visible).
extends SceneTree
var ticks := 0
var main: Node
var br: GimmickDrawBridge

func _init() -> void:
	main = load("res://main/main.tscn").instantiate()
	root.add_child(main)

func _save(tag: String) -> void:
	var args := OS.get_cmdline_user_args()
	var pre: String = args[0] if args.size() > 0 else "user://draw_bridge"
	var img := root.get_texture().get_image()
	var ct := root.get_canvas_transform()
	var sp: Vector2 = ct * Vector2(1383 - 190, 1192 - 190)
	var sz: Vector2 = ct.get_scale() * Vector2(260, 260)
	var crop := img.get_region(Rect2i(Vector2i(sp), Vector2i(sz)).intersection(Rect2i(Vector2i.ZERO, img.get_size())))
	if crop.get_width() > 0:
		crop.resize(crop.get_width() * 3, crop.get_height() * 3, Image.INTERPOLATE_NEAREST)
		crop.save_png("%s_%s.png" % [pre, tag])

func _physics_process(_d: float) -> bool:
	ticks += 1
	var p: Player = main.player
	if p == null or ticks < 5:
		return false
	if br == null:
		for o in main.objs.get_children():
			if o is GimmickDrawBridge:
				br = o
	if ticks < 400:
		p.position = Vector2(1480, 1184); p.fx = 1480.0; p.fy = 1184.0
	if ticks == 250:
		_save("raised")
		br.message()
	if ticks == 250 + 45:   # state 3 / 4: just before the fall
		_save("hang")
	if ticks == 250 + 70:   # state 5: falling
		_save("fall")
	if ticks == 250 + 130:
		_save("landed")
	return ticks > 420
