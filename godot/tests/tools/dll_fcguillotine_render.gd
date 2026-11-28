# Debug render (not headless): godot --path godot --script res://tests/tools/dll_fcguillotine_render.gd -- <out prefix>
# DLL_FcGuillotine (docs/enemies/DLL_FcGuillotine.md): the three placed variants (params 0, 1, 130) falling and rising, death; nothing may be left 5 s after.
extends SceneTree
const DIR := "res://assets/enemies_dlc/02/dll_fcgilo/fcgilo"
var f := 0
var gs: Array = []
var stage := Node2D.new()
var pre := "user://dllgilo"

func _init() -> void:
	SePlayer.enabled = false
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: pre = a[0]
	var bg := ColorRect.new()
	bg.color = Color(0.5, 0.5, 0.5)
	bg.size = Vector2(4000, 4000)
	bg.position = Vector2(-2000, -2000)
	bg.z_index = -4000
	root.add_child(bg)
	stage.scale = Vector2(4, 4)
	stage.position = Vector2(-20 * 4, 0)
	root.add_child(stage)
	var ps := [0, 1, 130]
	for i in 3:
		var g := EnemyDllFcGuillotine.new()
		g.position = Vector2(60 + 70 * i, 10)
		g.param = ps[i]
		stage.add_child(g)
		g.setup(DIR, {"stats": StageObjects._dlc_stats("DLL_FcGuillotine")}, null)
		gs.append(g)

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(_d: float) -> bool:
	f += 1
	match f:
		2: _snap("t02")
		8: _snap("t08")
		14: _snap("t14")
		20: _snap("t20")
		50: _snap("t50")
		90: _snap("t90")
		120: _snap("t120")
		200:
			for g in gs: g.kill()
		204: _snap("dead")
		700:
			var left := stage.get_children().filter(func(c): return c is EnemyDllFcGuillotine and not c.removed)
			print("left: ", left.size())
			return true
	return false
