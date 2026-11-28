# Debug render (not headless): godot --path godot --script res://tests/tools/dll_fuhbsr_render.gd -- <out prefix>
# DLL_FuHbsr (docs/enemies/DLL_FuHbsr.md): 4 pillars (orientation 0 up / 1 down / 2 right / 3 left, flame anim 0 / 1 / 2 by mode) erupt, hold and hide; then they die; nothing may be left 5 s after.
extends SceneTree
const DIR := "res://assets/enemies_dlc/03/dll_hibashira/hibashira"
var f := 0
var es: Array = []
var stage := Node2D.new()
var pre := "user://dllhbsr"

func _init() -> void:
	SePlayer.enabled = false
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: pre = a[0]
	var bg := ColorRect.new()
	bg.color = Color(0.3, 0.3, 0.35)
	bg.size = Vector2(4000, 4000)
	bg.position = Vector2(-2000, -2000)
	bg.z_index = -4000
	root.add_child(bg)
	stage.scale = Vector2(3, 3)
	root.add_child(stage)
	var params := [0x0101, 0x0111, 0x0122, 0x0133]   # wait 0.1 s; mode 1 / 1 / 2 / 3; orientation 0 / 1 / 2 / 3
	for i in 4:
		var e := EnemyDllFuHbsr.new()
		e.position = Vector2(60 + 90 * i, 130)
		e.param = params[i]
		stage.add_child(e)
		e.setup(DIR, {"stats": StageObjects._dlc_stats("DLL_FuHbsr")}, null)
		es.append(e)

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(_d: float) -> bool:
	f += 1
	match f:
		12: _snap("rise0")
		22: _snap("rise1")
		35: _snap("full")
		70: _snap("hidden")
		400:
			for e in es:
				e.kill()
		405: _snap("dead")
		700:
			var left := stage.get_children().filter(func(c): return c is EnemyDllFuHbsr and not c.removed)
			print("pillars left: ", left.size(), " children: ", stage.get_child_count())
			return true
	return false
