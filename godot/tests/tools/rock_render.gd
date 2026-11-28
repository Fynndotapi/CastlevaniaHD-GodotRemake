# Debug render (not headless): godot --path godot --script res://tests/tools/rock_render.gd -- <out prefix>
# Rock boulder (docs/gimmicks/Rock.md): appear, fall, roll right and left, break + pieces, 5 s after (pieces gone).
extends SceneTree
var f := 0
var so := StageObjects.new()
var br: RockBoulder
var bl: RockBoulder
var pre := "user://rock"

func _init() -> void:
	SePlayer.enabled = false
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: pre = args[0]
	var h := StageHit.new()
	h.w = 60
	h.h = 30
	h.data.resize(60 * 30 * 2)
	for y in 30:
		for x in 60:
			h.data[(y * 60 + x) * 2 + 1] = 3 if (y >= 20 or x == 0 or x == 59) else 0
	so.hit = h
	so.scale = Vector2(1.0, 1.0)
	root.add_child(so)
	var fl := ColorRect.new()
	fl.color = Color(0.3, 0.25, 0.2)
	fl.size = Vector2(960, 160)
	fl.position = Vector2(0, 320)
	fl.z_index = -5
	so.add_child(fl)
	br = RockBoulder.spawn(so, Vector2(120, 100), 1)
	bl = RockBoulder.spawn(so, Vector2(840, 100), -1)
	br.set_physics_process(false)
	bl.set_physics_process(false)

func _physics_process(_d: float) -> bool:
	f += 1
	for b in [br, bl]:
		if is_instance_valid(b) and not b.dead:
			b.step(1.0 / 60.0)
	if f in [6, 40, 120, 200, 260, 280, 330, 700]:
		root.get_texture().get_image().save_png("%s_%d.png" % [pre, f])
	return f > 705
