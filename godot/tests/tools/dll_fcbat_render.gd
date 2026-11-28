# Debug render (not headless): godot --path godot --script res://tests/tools/dll_fcbat_render.gd -- <out prefix>
# DLL_FCbat (docs/enemies/DLL_FCbat.md): 4 copies (variant 0 / 1, facing right / left) hanging, woken (target in the wake box), swooping,
# flying, leaving their room (blink), and a death; nothing may be left 5 s after.
extends SceneTree
const DIR := "res://assets/enemies_dlc/02/dll_fcbat/fcbat"
var f := 0
var bs: Array = []
var ts: Array = []
var stage := Node2D.new()
var pre := "user://dllbat"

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
	stage.position = Vector2(-20 * 4, -40 * 4)
	root.add_child(stage)
	for i in 4:
		var t := Node2D.new()
		t.position = Vector2(5000, 5000)
		stage.add_child(t)
		ts.append(t)
		var b := EnemyDllFcBat.new()
		b.position = Vector2(60 + 70 * i, 60)
		b.facing = 1 if i % 2 == 0 else -1
		b.param = i / 2
		b.room_at = func(p: Vector2) -> int: return 1 if p.x < 420.0 else 2
		stage.add_child(b)
		b.setup(DIR, {}, t)
		bs.append(b)

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(_d: float) -> bool:
	f += 1
	match f:
		10: _snap("hang")
		12:
			for i in bs.size():
				ts[i].position = bs[i].position + Vector2(40 * (1 if i % 2 == 0 else -1), 60)
		20: _snap("swoop0")
		30: _snap("swoop1")
		40: _snap("fly0")
		46: _snap("fly1")
		52: _snap("fly2")
		58: _snap("fly3")
		64:
			bs[0].kill()
			bs[3].kill()
		66: _snap("dead")
		70: _snap("dead2")
		74: _snap("dead3")
		78: _snap("dead4")
		200: _snap("late")
		700:
			var left := stage.get_children().filter(func(c): return c is EnemyDllFcBat and not c.removed)
			print("left: ", left.size())
			return true
	return false
