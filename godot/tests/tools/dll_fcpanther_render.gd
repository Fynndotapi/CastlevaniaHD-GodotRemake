# Debug render (not headless): godot --path godot --script res://tests/tools/dll_fcpanther_render.gd -- <out prefix>
# DLL_FCpanther (docs/enemies/DLL_FCpanther.md): two panthers (facing left / right) on a floor with a gap: wait, run (both facings), low leap at the ledge, the
# direction reversal after the first landing, Hard high leap, death (flame); nothing may be left 5 s after.
extends SceneTree
const DIR := "res://assets/enemies_dlc/02/dll_fcpanther/fcpanther"
var f := 0
var zs: Array = []
var t := Node2D.new()
var stage := Node2D.new()
var pre := "user://dllpanther"

func _init() -> void:
	SePlayer.enabled = false
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: pre = a[0]
	var hit := StageHit.load_bin("res://assets/stage00/stage00_00_hit.bin")
	for tx in range(190, 202):   # floor y 640 over x 3040..3231, gap, lower floor y 720
		hit.set_type(tx, 40, 3)
	for tx in range(206, 222):
		hit.set_type(tx, 45, 3)
	var bg := ColorRect.new()
	bg.color = Color(0.5, 0.5, 0.5)
	bg.size = Vector2(4000, 4000)
	bg.position = Vector2(-2000, -2000)
	bg.z_index = -4000
	root.add_child(bg)
	for r in [Rect2(3040, 640, 192, 16), Rect2(3296, 720, 256, 16)]:
		var c := ColorRect.new()
		c.color = Color(0.25, 0.2, 0.15)
		c.position = r.position
		c.size = r.size
		c.z_index = -3000
		stage.add_child(c)
	stage.scale = Vector2(4, 4)
	stage.position = Vector2(-3040 * 4, -560 * 4)
	root.add_child(stage)
	stage.add_child(t)
	t.position = Vector2(3100, 640)
	for i in 2:
		var z := EnemyDllFcPanther.new()
		z.position = Vector2(3080 + 100 * i, 620)
		z.facing = -1 if i == 0 else 1
		z.hit = hit
		z.is_solid = hit.point
		z.hard = i == 1
		z.room_at = func(p: Vector2) -> int: return hit.room_at(int(p.x) >> 4, int(p.y) >> 4)
		stage.add_child(z)
		z.setup(DIR, {"stats": StageObjects._dlc_stats("DLL_FCpanther")}, t, i == 1)
		zs.append(z)

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(_d: float) -> bool:
	f += 1
	if f in [8, 30, 50, 70, 90, 110, 130, 150, 170]:
		_snap("f%d" % f)
	match f:
		40: t.position = Vector2(zs[1].position.x + 20, zs[1].position.y - 60)
		200:
			zs[0].kill()
			zs[1].kill()
		204: _snap("dead0")
		210: _snap("dead1")
		216: _snap("dead2")
		222: _snap("dead3")
		600:
			var left := stage.get_children().filter(func(c): return c is EnemyDllFcPanther and not c.removed)
			print("left: ", left.size(), " children of stage: ", stage.get_child_count())
			return true
	return false
