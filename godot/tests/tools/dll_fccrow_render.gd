# Debug render (not headless): godot --path godot --script res://tests/tools/dll_fccrow_render.gd -- <out prefix>
# DLL_FCcrow (docs/enemies/DLL_FCcrow.md): two crows (facing right / left) perched, woken, swooping, hovering, charging, and a death; nothing may be left 5 s after.
extends SceneTree
const DIR := "res://assets/enemies_dlc/02/dll_fccrow/fccrow"
var f := 0
var bs: Array = []
var ts: Array = []
var stage := Node2D.new()
var pre := "user://dllcrow"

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
	stage.position = Vector2(-20 * 4, -20 * 4)
	root.add_child(stage)
	for i in 2:
		var t := Node2D.new()
		t.position = Vector2(5000, 5000)
		stage.add_child(t)
		ts.append(t)
		var b := EnemyDllFcCrow.new()
		b.position = Vector2(60 + 140 * i, 60)
		b.facing = 1 if i == 0 else -1
		stage.add_child(b)
		b.setup(DIR, {"stats": StageObjects._dlc_stats("DLL_FCcrow")}, t)
		bs.append(b)

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(_d: float) -> bool:
	f += 1
	match f:
		10: _snap("perch")
		12:
			for i in bs.size():
				ts[i].position = bs[i].position + Vector2(100 * (1 if i == 0 else -1), 30)
		20: _snap("hover")
		60: _snap("swoop")
		100: _snap("swoop2")
		150: _snap("later")
		200: _snap("later2")
		260: _snap("later3")
		300:
			for b in bs: b.kill()
		302: _snap("dead")
		306: _snap("dead2")
		700:
			var left := stage.get_children().filter(func(c): return c is EnemyDllFcCrow and not c.removed)
			print("left: ", left.size())
			return true
	return false
