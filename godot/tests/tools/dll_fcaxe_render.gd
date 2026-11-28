# Debug render (not headless): godot --path godot --script res://tests/tools/dll_fcaxe_render.gd -- <out prefix>
# DLL_FCaxe (docs/enemies/DLL_FCaxe.md): two axe armors (facing left / right) on a floor: patrol, thrown boomerang axes (out, back, caught), death (flame); nothing may be left 5 s after.
extends SceneTree
const DIR := "res://assets/enemies_dlc/02/dll_fcarmor/fcarmor"
var f := 0
var zs: Array = []
var t := Node2D.new()
var stage := Node2D.new()
var pre := "user://dllaxe"

func _init() -> void:
	SePlayer.enabled = false
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: pre = a[0]
	var hit := StageHit.load_bin("res://assets/stage00/stage00_00_hit.bin")
	for tx in range(190, 222):   # floor y 640 over x 3040..3231, gap, lower floor y 720
		hit.set_type(tx, 40, 3)
	for tx in range(206, 222):
		hit.set_type(tx, 45, 3)
	var bg := ColorRect.new()
	bg.color = Color(0.5, 0.5, 0.5)
	bg.size = Vector2(4000, 4000)
	bg.position = Vector2(-2000, -2000)
	bg.z_index = -4000
	root.add_child(bg)
	for r in [Rect2(3040, 640, 512, 16)]:
		var c := ColorRect.new()
		c.color = Color(0.25, 0.2, 0.15)
		c.position = r.position
		c.size = r.size
		c.z_index = -3000
		stage.add_child(c)
	stage.scale = Vector2(3, 3)
	stage.position = Vector2(-3040 * 3, -520 * 3)
	root.add_child(stage)
	stage.add_child(t)
	t.position = Vector2(3280, 640)
	for i in 2:
		var z := EnemyDllFcAxe.new()
		z.position = Vector2(3120 + 160 * i, 620)
		z.facing = -1 if i == 0 else 1
		z.hit = hit
		z.is_solid = hit.point
		z.spawn_shot = func(sh) -> void: stage.add_child(sh)
		z.room_at = func(p: Vector2) -> int: return hit.room_at(int(p.x) >> 4, int(p.y) >> 4)
		stage.add_child(z)
		z.setup(DIR, {"stats": StageObjects._dlc_stats("DLL_FCaxe")}, t, i == 1)
		zs.append(z)

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(_d: float) -> bool:
	f += 1
	if f in [8, 30, 60, 90, 120, 150, 180, 210, 240]:
		_snap("f%d" % f)
	match f:
		20:
			zs[0].throw_t = 99.0
			zs[1].throw_t = 99.0
		270:
			zs[0].kill()
			zs[1].kill()
		274: _snap("dead0")
		280: _snap("dead1")
		286: _snap("dead2")
		292: _snap("dead3")
		840:
			var left := stage.get_children().filter(func(c): return (c is EnemyDllFcAxe and not c.removed) or c is DllShotAxe)
			print("left: ", left.size(), left.map(func(c): return [c.get_class(), c.get("state"), c.get("life")]), " children of stage: ", stage.get_child_count())
			return true
	return false
