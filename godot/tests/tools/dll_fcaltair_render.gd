# Debug render (not headless): godot --path godot --script res://tests/tools/dll_fcaltair_render.gd -- <out prefix>
# DLL_FCaltair (docs/enemies/DLL_FCaltair.md): an eagle facing left and one facing right (Normal) patrolling 130 px/s legs and hovers, death flame; nothing may be left 5 s after.
extends SceneTree
const DIR := "res://assets/enemies_dlc/02/dll_fcnomi/fcnomi"
var f := 0
var gs: Array = []
var t := Node2D.new()
var stage := Node2D.new()
var pre := "user://dllaltair"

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
		var g := EnemyDllFcAltair.new()
		g.position = Vector2(200 + 20 * i, 50 + 60 * i)
		g.facing = -1 if i == 0 else 1
		stage.add_child(g)
		g.setup(DIR, {"stats": StageObjects._dlc_stats("DLL_FCaltair")}, t)
		gs.append(g)

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(_d: float) -> bool:
	f += 1
	match f:
		5: _snap("start")
		15: _snap("fly0")
		25: _snap("fly1")
		35: _snap("fly2")
		45: _snap("fly3")
		50:
			gs[0].kill()
			gs[1].kill()
		54: _snap("dead0")
		60: _snap("dead1")
		66: _snap("dead2")
		72: _snap("dead3")
		700:
			var left := stage.get_children().filter(func(c): return c is EnemyDllFcAltair and not c.removed)
			print("left: ", left.size(), " children of the first: ", gs[0].get_child_count() if is_instance_valid(gs[0]) else 0)
			return true
	return false
