# Debug render (not headless): godot --path godot --script res://tests/tools/dll_fczombi_render.gd -- <out prefix>
# DLL_FCzombi (docs/enemies/DLL_FCzombi.md): two zombies (facing left / right) on a floor with a wall: hidden, woken (player in the wake box), the 1 s rise
# (blinking, y scale), the walk, the wall turn, and a death (flame); nothing may be left 5 s after.
extends SceneTree
const DIR := "res://assets/enemies_dlc/02/dll_fczombi/fczombi"
var f := 0
var zs: Array = []
var t := Node2D.new()
var stage := Node2D.new()
var pre := "user://dllzombi"

func _init() -> void:
	SePlayer.enabled = false
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: pre = a[0]
	var hit := StageHit.load_bin("res://assets/stage00/stage00_00_hit.bin")
	for tx in range(196, 216):
		hit.set_type(tx, 40, 3)
	for ty in range(30, 40):
		hit.set_type(213, ty, 3)
	var bg := ColorRect.new()
	bg.color = Color(0.5, 0.5, 0.5)
	bg.size = Vector2(4000, 4000)
	bg.position = Vector2(-2000, -2000)
	bg.z_index = -4000
	root.add_child(bg)
	var floor_r := ColorRect.new()
	floor_r.color = Color(0.25, 0.2, 0.15)
	floor_r.position = Vector2(3136, 640)
	floor_r.size = Vector2(320, 16)
	floor_r.z_index = -3000
	var wall_r := ColorRect.new()
	wall_r.color = Color(0.25, 0.2, 0.15)
	wall_r.position = Vector2(3408, 480)
	wall_r.size = Vector2(16, 160)
	wall_r.z_index = -3000
	stage.scale = Vector2(4, 4)
	stage.position = Vector2(-3180 * 4, -560 * 4)
	root.add_child(stage)
	stage.add_child(floor_r)
	stage.add_child(wall_r)
	stage.add_child(t)
	t.position = Vector2(9000, 9000)
	for i in 2:
		var z := EnemyDllFcZombi.new()
		z.position = Vector2(3230 + 120 * i, 620)
		z.facing = -1 if i == 0 else 1
		z.hit = hit
		z.room_at = func(p: Vector2) -> int: return hit.room_at(int(p.x) >> 4, int(p.y) >> 4)
		stage.add_child(z)
		z.setup(DIR, {"stats": StageObjects._dlc_stats("DLL_FCzombi")}, t)
		zs.append(z)

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(_d: float) -> bool:
	f += 1
	match f:
		10: _snap("hidden")
		12: t.position = Vector2(3290, 640)
		20: _snap("rise0")
		35: _snap("rise1")
		50: _snap("rise2")
		80: _snap("rise3")
		100: _snap("walk0")
		120: _snap("walk1")
		200: _snap("walk2")
		300: _snap("walk3")
		330:
			zs[0].kill()
			zs[1].kill()
		334: _snap("dead0")
		340: _snap("dead1")
		346: _snap("dead2")
		352: _snap("dead3")
		700:
			var left := stage.get_children().filter(func(c): return c is EnemyDllFcZombi and not c.removed)
			print("left: ", left.size())
			return true
	return false
