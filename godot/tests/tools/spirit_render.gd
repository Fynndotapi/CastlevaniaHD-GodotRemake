# Debug render (not headless): godot --path godot --script res://tests/tools/spirit_render.gd -- <out_dir>
# Alucard casts Summon Spirit on stage00 (main.tscn); saves crops (scaled x3) around the spirit at several ticks after the cast.
# Compare with V's Xenia capture docs/ref/v_2026-10-25/summon_spirit_xenia.png (bright white comet, long fading trail).
extends SceneTree
var main: Node
var frames := 0
var p: Player
var cast_at := 1000000   # set when the stage intro / Full Screen view has ended
var shots := [20, 45, 70, 95, 120]
var n := 0
var spirit: Node2D = null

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
	if cast_at > 100000 and main.cam.intro_state == 6 and not main.cam.fit:   # the stage opens in Full Screen (intro state machine, ~1.6 s): cast once the camera follows the player
		cast_at = frames + 10
	if frames == cast_at:
		p.soul.request(SomaSouls.SLOT_B)
		spirit = p.soul.shots[0] if not p.soul.shots.is_empty() else null
	var k := frames - cast_at
	if k in shots and is_instance_valid(spirit):
		var img := root.get_texture().get_image()
		var sp: Vector2 = spirit.get_global_transform_with_canvas().origin
		var sc: Vector2 = spirit.get_global_transform_with_canvas().get_scale()
		var r := Rect2i(Vector2i(sp - Vector2(110, 50) * sc), Vector2i(Vector2(150, 100) * sc)).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
		var crop := img.get_region(r)
		crop.resize(int(crop.get_width() * 3 / sc.x), int(crop.get_height() * 3 / sc.y), Image.INTERPOLATE_NEAREST)
		var args := OS.get_cmdline_user_args()
		var dir: String = args[0] if args.size() > 0 else "user://"
		var out := "%s/spirit_%d_t%03d.png" % [dir, n, k]
		crop.save_png(out)
		print("saved ", out, " vel=", spirit.vel, " pos=", spirit.position)
		n += 1
	if k > 130:
		quit(0)
	return false
