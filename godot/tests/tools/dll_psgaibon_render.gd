# Debug render (not headless): godot --path godot --script res://tests/tools/dll_psgaibon_render.gd -- <out prefix>
# DLL_PSgaibon (docs/enemies/DLL_PSgaibon.md): two demons (facing right / left): idle, approach, shoot, enrage (palette ramp), death (fall + fade + puffs); nothing may be left 5 s after.
extends SceneTree
const DIR := "res://assets/enemies_dlc/01/dll_psgaibon/gyaibo"
var f := 0
var zs: Array = []
var t := Node2D.new()
var stage := Node2D.new()
var pre := "user://dllgaibon"

func _init() -> void:
	SePlayer.enabled = false
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: pre = a[0]
	var bg := ColorRect.new()
	bg.color = Color(0.45, 0.5, 0.55)
	bg.size = Vector2(4000, 4000)
	bg.position = Vector2(-2000, -2000)
	bg.z_index = -4000
	root.add_child(bg)
	stage.scale = Vector2(3, 3)
	stage.position = Vector2(0, 0)
	root.add_child(stage)
	stage.add_child(t)
	t.position = Vector2(300, 190)
	for i in 2:
		var z := EnemyDllPSgaibon.new()
		z.position = Vector2(120 + 360 * i, 60)
		z.facing = 1 if i == 0 else -1
		z.hard = i == 1
		z.room_at = func(_p: Vector2) -> int: return 1
		stage.add_child(z)
		z.setup(DIR, {"stats": StageObjects._dlc_stats("DLL_PSgaibon")}, t, i == 1)
		zs.append(z)

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(_d: float) -> bool:
	f += 1
	match f:
		5: _snap("idle")
		100: for e in zs: e.hit_flag = true
		160: _snap("approach")
		340: _snap("shoot")
		400: for e in zs:
			e.hp = e.max_hp * 0.4
			e.hit_flag = true
		430: _snap("enrage0")
		480: _snap("enrage1")
		700: for e in zs: e.kill()
		730: _snap("dead0")
		800: _snap("dead1")
		1500:
			var left := stage.get_children().filter(func(c): return c is EnemyBase and not c.removed)
			var fx := stage.get_children().filter(func(c): return c is AnimatedSprite2D and not c is EnemyBase)
			print("demons left: ", left.size(), " effects left: ", fx.size())
			return true
	return false
