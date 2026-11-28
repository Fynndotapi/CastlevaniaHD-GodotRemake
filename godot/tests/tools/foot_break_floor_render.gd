# Debug render (not headless): godot --path godot --script res://tests/tools/foot_break_floor_render.gd -- <out_prefix>
# Stage 00_07 objects on a grey ground, camera over the first footBreakFloor: the intact block, then 0.25 s / 0.7 s / 1.6 s after the break (pieces + landing smoke), x4 zoom.
extends SceneTree
var ticks := 0
var so: StageObjects
var fl: GimmickFootBreakFloor
var cam: Camera2D

func _init() -> void:
	StageObjects.EMPTY_STAGES = []
	root.size = Vector2i(1280, 720)
	var bg := ColorRect.new()
	bg.color = Color(0.25, 0.28, 0.3)
	bg.size = Vector2(6000, 6000)
	bg.position = Vector2(-1000, -1000)
	bg.z_index = -4000
	root.add_child(bg)
	so = StageObjects.new()
	root.add_child(so)
	var hit := StageHit.load_bin("res://assets/stage00_07/stage00_07_hit.bin")
	so.setup(hit, "00_07", [])
	for n in so.nodes_by_index.values():
		if n is GimmickFootBreakFloor:
			fl = n
			break
	cam = Camera2D.new()
	cam.zoom = Vector2(4, 4)
	cam.position = fl.position + Vector2(16, 40)
	root.add_child(cam)

func _save(tag: String) -> void:
	var args := OS.get_cmdline_user_args()
	var pre: String = args[0] if args.size() > 0 else "user://foot_break_floor"
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, tag])

func _process(_d: float) -> bool:
	ticks += 1
	if ticks == 5:
		_save("intact")
	if ticks == 6:
		fl.advance(10.0, 4)
	if ticks == 6 + 15:
		_save("break_0_25s")
	if ticks == 6 + 42:
		_save("break_0_7s")
	if ticks == 6 + 96:
		_save("break_1_6s")
	return ticks > 6 + 100
