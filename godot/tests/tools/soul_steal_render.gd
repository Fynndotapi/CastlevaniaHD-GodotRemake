# Debug render (not headless): godot --path godot --script res://tests/tools/soul_steal_render.gd -- <out_dir>
# Alucard casts Soul Steal on stage00 (main.tscn) next to a dummy target; saves crops (scaled x3) around the cast point a few ticks after the cast
# (field + ripple, then the sparkles: star 32 x 0.8..1.0, additive halo rings, "+" trail behind the players). Whole frame saved if a crop is empty.
extends SceneTree

class Dummy extends Node2D:
	var hp := 100000.0
	var removed := false
	func target_point() -> Vector2:
		return position + Vector2(0, -24)
	func hurt_boxes() -> Array:
		return [Rect2(position + Vector2(-10, -50), Vector2(20, 50))]
	func receive_hit(power: float, _flags := 0) -> float:
		return power

var main: Node
var frames := 0
var p: Player
var cast_at := 1000000
var shots := [8, 20, 35, 50, 70, 100, 140]
var n := 0
var centre := Vector2.ZERO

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
	if cast_at > 100000 and main.cam.intro_state == 6 and not main.cam.fit:   # leave the Full Screen intro view first (it ends by itself)
		cast_at = frames + 10
	if frames == cast_at:
		var sp := p.soul as AlucardSpells
		SaveData.current().set_count(1855, 5)
		sp.spells = [1855, 0, 0, 0]
		var d := Dummy.new()
		d.position = p.position + Vector2(70.0 * p.facing, 0)
		p.get_parent().add_child(d)
		sp.enemies = [d]
		p.mp = 100.0
		print("cast ", sp.request(CharacterSpells.SLOT_B))
		centre = p.position + Vector2(0, -60)
	var k := frames - cast_at
	if k in shots:
		var img := root.get_texture().get_image()
		var xf := p.get_global_transform_with_canvas()
		var sc := xf.get_scale()
		var c: Vector2 = xf.origin + Vector2(0, -40) * sc
		var r := Rect2i(Vector2i(c - Vector2(110, 90) * sc), Vector2i(Vector2(260, 160) * sc)).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
		var args := OS.get_cmdline_user_args()
		var dir: String = args[0] if args.size() > 0 else "user://"
		if r.size.x < 8 or r.size.y < 8:
			img.save_png("%s/soul_steal_full_t%03d.png" % [dir, k])
			print("EMPTY CROP at k=", k)
		else:
			var crop := img.get_region(r)
			crop.resize(int(crop.get_width() * 3 / sc.x), int(crop.get_height() * 3 / sc.y), Image.INTERPOLATE_NEAREST)
			var out := "%s/soul_steal_%d_t%03d.png" % [dir, n, k]
			crop.save_png(out)
			print("saved ", out)
		n += 1
	if k > 150:
		quit(0)
	return false
