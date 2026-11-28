# Debug render (not headless): godot --path godot --script res://tests/tools/charlotte_dissolve_numbers_render.gd -- <out prefix>
# GC-D2 / GC-L1: the Ghost Chaser ribbon at spawn flight and during its dissolve (0.2 s decay, pull to the centre); DN-2: the four damage-number palette rows.
extends SceneTree
var f := 0
var pre := "user://gcdn"
var stage := Node2D.new()
var gc: CharlotteGhostChaser = null
var live: Array = []

func _init() -> void:
	SePlayer.enabled = false
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: pre = a[0]
	var bg := ColorRect.new()
	bg.color = Color(0.25, 0.25, 0.3)
	bg.size = Vector2(4000, 4000)
	bg.position = Vector2(-2000, -2000)
	bg.z_index = -4000
	root.add_child(bg)
	stage.scale = Vector2(3, 3)
	stage.position = Vector2(0, -60)
	root.add_child(stage)
	gc = CharlotteGhostChaser.make(1, 10.0, Vector2(40, 100), Callable())
	stage.add_child(gc)
	var x := 40.0
	for sh in [DamageNumber.ROW_PLAYER, DamageNumber.ROW_ENEMY, DamageNumber.ROW_HEAL, DamageNumber.ROW_MP]:
		var n := DamageNumber.spawn(stage, Vector2(x, 30), 1234, sh)
		n.set_process(false)
		x += 50.0

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(_d: float) -> bool:
	f += 1
	if is_instance_valid(gc):
		gc.step(1.0 / 60.0)   # the spell manager drives it in the game
	if f == 52 and is_instance_valid(gc):
		_snap("flight")
	if f == 53 and is_instance_valid(gc):
		gc._dissolve()
	if f in [54, 56, 59, 63] and is_instance_valid(gc):
		_snap("dissolve_%d" % f)
	if f == 70:
		quit()
	return false
