# Debug render (not headless): godot --path godot --script res://tests/tools/dll_fcbigbat_render.gd -- <out prefix>
# DLL_FCbigbat (docs/enemies/DLL_FCbigbat.md): variant 0 (left) and variant 1 (right) hanging, woken, flying, hovering, diving / shooting fireballs
# (Hard: three), a death (FCcommon anim 4); nothing may be left 5 s after (fireballs pop after 3 s).
extends SceneTree
const DIR := "res://assets/enemies_dlc/02/dll_fcbigbat/fcbigbat"
var f := 0
var bs: Array = []
var t := Node2D.new()
var stage := Node2D.new()
var pre := "user://dllbigbat"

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
	stage.scale = Vector2(2, 2)
	stage.position = Vector2(0, 0)
	root.add_child(stage)
	t.position = Vector2(5000, 5000)
	stage.add_child(t)
	for i in 2:
		var b := EnemyDllFcBigbat.new()
		b.position = Vector2(120 + 220 * i, 80)
		b.param = i
		stage.add_child(b)
		b.setup(DIR, {"stats": StageObjects._dlc_stats("DLL_FCbigbat")}, t, i == 1)
		bs.append(b)

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(_d: float) -> bool:
	f += 1
	match f:
		10: _snap("hang")
		12: t.position = Vector2(230, 200)
		30: _snap("fly")
		60: _snap("hover")
		110: _snap("act0")
		130: _snap("act1")
		160: _snap("act2")
		200: _snap("act3")
		260: _snap("act4")
		330: _snap("act5")
		400:
			for b in bs: b.kill()
		404: _snap("dead0")
		412: _snap("dead1")
		424: _snap("dead2")
		700: _snap("late")
		760:
			var left := stage.get_children().filter(func(c): return (c is EnemyDllFcBigbat and not c.removed) or (c is DllShotFireball and not c.dead))
			print("left: ", left.size())
			return true
	return false
