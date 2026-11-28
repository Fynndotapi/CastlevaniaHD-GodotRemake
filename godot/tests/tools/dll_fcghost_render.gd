# Debug render (not headless): godot --path godot --script res://tests/tools/dll_fcghost_render.gd -- <out prefix>
# DLL_FCghost (docs/enemies/DLL_FCghost.md): a ghost facing left and one facing right: hidden, woken, the 1 s blink, flying toward the player (both sides), death
# (flame); nothing may be left 5 s after.
extends SceneTree
const DIR := "res://assets/enemies_dlc/02/dll_fcghost/fcghost"
var f := 0
var gs: Array = []
var t := Node2D.new()
var stage := Node2D.new()
var pre := "user://dllghost"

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
	stage.position = Vector2(-60 * 4, -20 * 4)
	root.add_child(stage)
	stage.add_child(t)
	t.position = Vector2(300, 300)
	for i in 2:
		var g := EnemyDllFcGhost.new()
		g.position = Vector2(100 + 120 * i, 100)
		g.facing = -1 if i == 0 else 1
		stage.add_child(g)
		g.setup(DIR, {"stats": StageObjects._dlc_stats("DLL_FCghost")}, t)
		gs.append(g)

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(_d: float) -> bool:
	f += 1
	match f:
		10: _snap("hidden")
		12: t.position = Vector2(190, 140)
		16: _snap("blink0")
		21: _snap("blink1")
		80: _snap("fly0")
		140: _snap("fly1")
		200:
			t.position = Vector2(130, 60)
			_snap("fly2")
		260: _snap("fly3")
		330:
			gs[0].kill()
			gs[1].kill()
		334: _snap("dead0")
		340: _snap("dead1")
		346: _snap("dead2")
		352: _snap("dead3")
		700:
			var left := stage.get_children().filter(func(c): return c is EnemyDllFcGhost and not c.removed)
			print("left: ", left.size())
			return true
	return false
