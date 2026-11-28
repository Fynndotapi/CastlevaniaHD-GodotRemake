# Debug render (not headless): godot --path godot --script res://tests/tools/break_wall_render.gd -- <out prefix>
# attackBreakWall (docs/gimmicks/attackBreakWall.md): the wall standing (FRONT), a dust hit, the break with the grid debris falling.
extends SceneTree
var f := 0
var so := StageObjects.new()
var w: GimmickBreakWall
var pre := "user://break_wall"

func _init() -> void:
	SePlayer.enabled = false
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: pre = args[0]
	var h := StageHit.new()
	h.w = 80
	h.h = 45
	h.data.resize(80 * 45 * 2)
	so.hit = h
	root.add_child(so)
	var bg := ColorRect.new()
	bg.color = Color(0.12, 0.1, 0.16)
	bg.size = Vector2(1280, 720)
	bg.z_index = -3000
	so.add_child(bg)
	w = GimmickBreakWall.add_to(so, {"x": 100, "y": 100, "params": [0, 3, 0]})
	so.position = Vector2(20, 20)

func _physics_process(_d: float) -> bool:
	f += 1
	if f == 10:
		root.get_texture().get_image().save_png("%s_standing.png" % pre)
	if f == 12:
		w.take_hit(0.0)
	if f == 20:
		root.get_texture().get_image().save_png("%s_hit.png" % pre)
		w.cool = 0.0
		w.take_hit(0.0)
		w.cool = 0.0
		w.take_hit(0.0)
	if f in [24, 40, 70]:
		root.get_texture().get_image().save_png("%s_break_%d.png" % [pre, f])
	return f > 85
