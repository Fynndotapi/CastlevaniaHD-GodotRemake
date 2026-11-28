# Debug render (not headless): godot --path godot --script res://tests/tools/hud_marker_render.gd -- <out.png>
# Co-op off-screen markers (HUD.md "Off-screen markers") for five comrades placed outside the screen: Soma right, Alucard left (frame pivot),
# Richter near the top-left corner (frame pivot), Maria below (frame pivot), Charlotte above right; Maria and Charlotte face left.
# Each marker = black back quad, window0 frame, arrow toward the comrade, the comrade's own body sprite inside. Grey checker background.
extends SceneTree

class FakeP extends Node2D:
	var hp := 300.0
	var max_hp := 300.0
	var mp := 50.0
	var max_mp := 50.0
	var dead := false
	var down := false
	var variant := 0
	var bust_dir := ""
	var bust_frame := 0
	var spr := AnimatedSprite2D.new()
	var def: CharacterDef

	func setup(d: CharacterDef, face_left := false) -> void:
		def = d
		bust_dir = d.sprite_dir
		bust_frame = d.bust_frame
		spr.sprite_frames = OpdLoader.load_object(d.sprite_dir, d.use_pivot, d.sprite_origin)
		spr.material = OpdLoader.make_material(d.sprite_dir)
		spr.centered = false
		add_child(spr)
		spr.play("a000")
		spr.pause()
		var offs: Array = spr.sprite_frames.get_meta("offsets")["a000"]
		SpriteFlip.place(spr, offs[0], face_left)

	func _posture_box() -> Rect2:
		return def.body_box

class Bg extends Node2D:
	func _draw() -> void:
		for y in 45:
			for x in 80:
				draw_rect(Rect2(x * 16, y * 16, 16, 16), Color(0.45, 0.45, 0.5) if (x + y) % 2 == 0 else Color(0.55, 0.55, 0.6))

var frames := 0
var out := "user://hud_marker_render.png"

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	root.add_child(Bg.new())
	SaveData.current().set_byte_at(SaveData.O_MEMBER_WINDOWS, 1)
	var local := FakeP.new()
	local.setup(load("res://characters/soma/soma.tres"))
	local.position = Vector2(640, 420)
	var ps: Array = [local]
	# world px = screen px (no camera, 1280 x 720 view): anchor = feet - 24
	var spots := [["soma", Vector2(1700, 300), false], ["alucard", Vector2(-400, 450), false], ["richter", Vector2(-200, -40), false],
		["maria", Vector2(400, 1100), true], ["charlotte", Vector2(1000, -300), true]]
	for sp in spots:
		var p := FakeP.new()
		p.setup(load("res://characters/%s/%s.tres" % [sp[0], sp[0]]), sp[2])
		p.position = sp[1]
		ps.append(p)
	for p in ps:
		root.add_child(p)
	root.add_child(Hud.create(ps))
	process_frame.connect(_tick)

func _tick() -> void:
	frames += 1
	if frames == 30:
		root.get_texture().get_image().save_png(out)
		print("saved ", out)
		quit()
