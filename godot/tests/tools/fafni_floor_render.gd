# Debug render (not headless): godot --path godot --script res://tests/tools/fafni_floor_render.gd -- <out prefix>
# fafniFloor (docs/gimmicks/fafniFloor.md): the intact floor, then cracked (pieces fall + brown dust, fix 5) at 20 / 40 frames, and a stomped floor (static pose).
extends SceneTree
var f := 0
var pre := "user://fafni_floor"
var fl: GimmickFafniFloor
var fl2: GimmickFafniFloor
var cam: Camera2D

func _init() -> void:
	SePlayer.enabled = false
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: pre = args[0]
	var hit := StageHit.load_bin("res://assets/stage00/stage00_00_hit.bin")
	var so := StageObjects.new()
	root.add_child(so)
	so.setup(hit, "00_00", [])
	fl = so.nodes_by_index.get(74)
	fl2 = so.nodes_by_index.get(75)
	cam = Camera2D.new()
	cam.position = fl.position + Vector2(250, 120)
	root.add_child(cam)
	cam.call_deferred("make_current")

func _save(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(_d: float) -> bool:
	f += 1
	if f == 5:
		_save("intact")
		fl.message(0, fl.position + Vector2(250, 0))
	if f == 25 or f == 45:
		_save("cracked_%d" % f)
	if f == 46:
		fl2.message(1, fl2.position + Vector2(250, 0))
		cam.position = fl2.position + Vector2(250, 120)
	if f == 50:
		_save("stomped")
	return f > 52
