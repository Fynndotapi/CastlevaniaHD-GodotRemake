# Debug render (not headless): godot --path godot --script res://tests/tools/elevator_render.gd -- <out_prefix>
# Loads stage00_00 (main.tscn), parks Soma beside the top elevator switch and saves the view (car at the top, then mid ride).
extends SceneTree
var ticks := 0
var main: Node

func _init() -> void:
	main = load("res://main/main.tscn").instantiate()
	root.add_child(main)

func _save(tag: String) -> void:
	var args := OS.get_cmdline_user_args()
	var pre: String = args[0] if args.size() > 0 else "user://elevator"
	var img := root.get_texture().get_image()
	var car := Vector2(2616, 224)
	for o in main.objs.get_children():
		if o is GimmickElevator:
			car = o.position
	var sp: Vector2 = root.get_canvas_transform() * Vector2(car.x - 100, car.y - 260)   # crop around the car (the camera shows the whole stage)
	var sz: Vector2 = root.get_canvas_transform().get_scale() * Vector2(200, 340)
	var crop := img.get_region(Rect2i(Vector2i(sp), Vector2i(sz)).intersection(Rect2i(Vector2i.ZERO, img.get_size())))
	crop.resize(crop.get_width() * 3, crop.get_height() * 3, Image.INTERPOLATE_NEAREST)
	crop.save_png("%s_%s.png" % [pre, tag])

func _physics_process(_d: float) -> bool:
	ticks += 1
	var p: Player = main.player
	if p == null or ticks < 5:
		return false
	if ticks < 200:
		p.position = Vector2(2520, 224); p.fx = 2520.0; p.fy = 224.0
	if ticks == 199:
		print("player ", p.position, " cam ", main.cam.position if main.cam else null)
		_save("top")
	if ticks == 200:
		for o in main.objs.get_children():
			if o is GimmickElevator:
				print("elevator pos ", o.position, " z ", o.z_index)
				o.message(true)
	if ticks == 222:
		_save("doors")
	if ticks == 340:
		_save("ride")
	if ticks >= 200:
		for o in main.objs.get_children():
			if o is GimmickElevator and o.state == 5 and ticks > 400:
				p.position = Vector2(2520, o.position.y); p.fx = 2520.0; p.fy = o.position.y
				if not has_meta("bot"):
					set_meta("bot", true)
					_save("bottom")
	return ticks > 700
