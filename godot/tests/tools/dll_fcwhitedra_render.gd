# Debug render (not headless): godot --path godot --script res://tests/tools/dll_fcwhitedra_render.gd -- <out prefix>
# DLL_FCwhitedra (docs/enemies/DLL_FCwhitedra.md): two white dragons (set.dat facing left / right) on a floor: wall nudge, extend, open / closed, bob, breath, death (flames); nothing may be left 5 s after.
extends SceneTree
const DIR := "res://assets/enemies_dlc/02/dll_fcwhitedra/fcwhitedra"
var f := 0
var zs: Array = []
var t := Node2D.new()
var stage := Node2D.new()
var pre := "user://dllwhitedra"

func _init() -> void:
	SePlayer.enabled = false
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: pre = a[0]
	var hit := StageHit.load_bin("res://assets/stage00/stage00_00_hit.bin")
	for tx in range(200, 202):   # wall x 3200..3231, y 560..655
		for ty in range(34, 42):
			hit.set_type(tx, ty, 3)
	var bg := ColorRect.new()
	bg.color = Color(0.5, 0.5, 0.5)
	bg.size = Vector2(4000, 4000)
	bg.position = Vector2(-2000, -2000)
	bg.z_index = -4000
	root.add_child(bg)
	for r in [Rect2(3200, 560, 32, 96)]:
		var c := ColorRect.new()
		c.color = Color(0.25, 0.2, 0.15)
		c.position = r.position
		c.size = r.size
		c.z_index = -3000
		stage.add_child(c)
	stage.scale = Vector2(3, 3)
	stage.position = Vector2(-3020 * 3, -480 * 3)
	root.add_child(stage)
	stage.add_child(t)
	t.position = Vector2(3340, 590)
	for i in 2:
		var z := EnemyDllFcWhitedra.new()
		z.position = Vector2(3240, 600 + 0 * i) if i == 1 else Vector2(3190, 600)
		z.facing = 1 if i == 1 else -1
		z.hit = hit
		z.is_solid = hit.point
		z.room_at = func(p: Vector2) -> int: return hit.room_at(int(p.x) >> 4, int(p.y) >> 4)
		stage.add_child(z)
		z.setup(DIR, {"stats": StageObjects._dlc_stats("DLL_FCwhitedra")}, t, i == 1)
		zs.append(z)

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(_d: float) -> bool:
	f += 1
	if f in [8, 30, 60, 100, 140, 180, 220, 250, 300, 340, 380, 420]:
		_snap("f%d" % f)
	match f:
		20: t.position = Vector2(3340, 580)
		400: t.position = Vector2(3050, 640)
		440:
			zs[0].kill()
			zs[1].kill()
		454: _snap("dead0")
		460: _snap("dead1")
		466: _snap("dead2")
		472: _snap("dead3")
		700:
			var left := stage.get_children().filter(func(c): return c is EnemyDllFcWhitedra and not c.removed)
			print("left: ", left.size(), left.map(func(c): return [c.get_class(), c.get("state"), c.get("life")]), " children of stage: ", stage.get_child_count())
			return true
	return false
