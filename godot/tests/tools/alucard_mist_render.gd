# Debug render (not headless): godot --path godot --script res://tests/tools/alucard_mist_render.gd -- <out_dir>
# Alucard's Mist on stage00 (main.tscn, Alucard picked): saves crops around him (scaled x3) at 7 frame offsets from the RB press, covering
# the transform-in, float and transform-out (the console prints phase and progress per shot; a window frame is not always 1/60 s).
# Compare with V's Xenia capture (soft white glow, background showing through).
extends SceneTree
var main: Node
var frames := 0
var p: Player
var press_at := 1000000   # set once the stage's Full Screen intro view has ended
var shots := [0, 6, 12, 19, 23, 32, 38]
var n := 0

func _init() -> void:
	GameInput.setup()
	SaveData.set_current(SaveData.new_game())
	SaveData.sel_char = 2
	SaveData.current().init_character(2, ItemCatalog.START_EQUIPMENT["Alucard"])
	main = load("res://main/main.tscn").instantiate()
	root.add_child(main)

func _process(_d: float) -> bool:
	frames += 1
	if frames == 2:
		p = main.player
		p.use_script = true
		p.mp = 100.0
	if press_at > 100000 and main.cam.intro_state == 6 and not main.cam.fit:   # the stage opens in Full Screen (intro ends by itself)
		press_at = frames + 10
	if frames == press_at:
		(p.skill.inner if p.skill is WeaponArts else p.skill).script_press = true
	var k := frames - press_at
	if k in shots:
		var img := root.get_texture().get_image()
		var sp: Vector2 = p.get_global_transform_with_canvas().origin
		var sc: Vector2 = p.get_global_transform_with_canvas().get_scale()
		var r := Rect2i(Vector2i(sp - Vector2(80, 110) * sc), Vector2i(Vector2(160, 140) * sc)).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
		if r.size.x < 8 or r.size.y < 8:   # empty crop guard: save the whole frame
			img.save_png("%s/mist_full_f%02d.png" % [OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "user://", k])
			r = Rect2i(Vector2i.ZERO, img.get_size())
		var crop := img.get_region(r)
		crop.resize(int(crop.get_width() * 3 / sc.x), int(crop.get_height() * 3 / sc.y), Image.INTERPOLATE_NEAREST)
		var args := OS.get_cmdline_user_args()
		var dir: String = args[0] if args.size() > 0 else "user://"
		var out := "%s/mist_%d_f%02d.png" % [dir, n, k]
		crop.save_png(out)
		print("saved ", out, " phase=", (p.skill.inner if p.skill is WeaponArts else p.skill).phase)
		n += 1
	if k > 40:
		quit(0)
	return false
