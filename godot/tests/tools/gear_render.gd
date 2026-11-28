# Debug render (not headless): godot --path godot --script res://tests/tools/gear_render.gd -- <out prefix>
# gear0 (docs/gimmicks/gearobj.md): every type 0..10 at angle 0 (row 1) and 90 deg (row 2); gearobj types 0..25 (rows 3-4, every 5th mirrored).
extends SceneTree
var f := 0
var so := StageObjects.new()
var pre := "user://gear"

func _init() -> void:
	SePlayer.enabled = false
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: pre = args[0]
	root.add_child(so)
	var bg := ColorRect.new()
	bg.color = Color(0.12, 0.1, 0.16)
	bg.size = Vector2(1280, 720)
	bg.z_index = -4000
	so.add_child(bg)
	for row in 2:
		for t in 11:
			var f32 := PackedByteArray(); f32.resize(4); f32.encode_float(0, 6.0)
			var g := GimmickGear.add_to(so, {"x": 70 + t * 110, "y": 90 + row * 150, "params": [t, f32.decode_u32(0)]}) as GimmickGear
			g.set_process(false)
			if row == 1:
				g.angle = PI / 2.0
				if g.spr: g.spr.rotation = g.angle
			g.z_index = 1
	for t in 26:
		var d := GimmickGearDeco.add_to(so, {"x": 40 + (t % 13) * 95, "y": 420 + (t / 13) * 130, "params": [t, 1 if t % 5 == 4 else 0]})
		d.z_index = 1

func _physics_process(_d: float) -> bool:
	f += 1
	if f == 12:
		root.get_texture().get_image().save_png("%s.png" % pre)
	return f > 16
