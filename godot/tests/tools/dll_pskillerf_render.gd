# Debug render (not headless): godot --path godot --script res://tests/tools/dll_pskillerf_render.gd -- <out prefix>
# DLL_PSkillerf (docs/enemies/DLL_PSkillerf.md): 2 fish (facing right / left) idle, swim, brake, turn, then die; nothing may be left 5 s after.
extends SceneTree
const DIR := "res://assets/enemies_dlc/04/dll_pskillerf/uo"
var f := 0
var fs: Array = []
var stage := Node2D.new()
var pre := "user://dllpskillerf"

func _init() -> void:
	SePlayer.enabled = false
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: pre = a[0]
	var bg := ColorRect.new()
	bg.color = Color(0.4, 0.5, 0.6)
	bg.size = Vector2(4000, 4000)
	bg.position = Vector2(-2000, -2000)
	bg.z_index = -4000
	root.add_child(bg)
	stage.scale = Vector2(4, 4)
	stage.position = Vector2(-10 * 4, -10 * 4)
	root.add_child(stage)
	var h := StageHit.new()
	h.w = 40
	h.h = 12
	h.data.resize(40 * 12 * 2)
	for y in 12:
		for x in 40:
			h.data[(y * 40 + x) * 2 + 1] = 2 if (x == 0 or x == 14) else 0
	for i in 2:
		var e := EnemyDllPSkillerf.new()
		e.position = Vector2(60 + 50 * i, 30 + 70 * i)
		e.facing = 1 if i == 0 else -1
		e.hit = h
		stage.add_child(e)
		e.setup(DIR, {"stats": StageObjects._dlc_stats("DLL_PSkillerf")}, null)
		fs.append(e)

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(_d: float) -> bool:
	f += 1
	match f:
		5: _snap("idle")
		150: _snap("swim0")
		200: _snap("swim1")
		300: _snap("brake")
		400: _snap("turn")
		600:
			for e in fs:
				e.kill()
		603: _snap("dead0")
		620: _snap("dead1")
		640: _snap("dead2")
		660: _snap("dead3")
		1200:
			var left := stage.get_children().filter(func(c): return c is EnemyDllPSkillerf and not c.removed)
			var fx := stage.get_children().filter(func(c): return c is AnimatedSprite2D and not c is EnemyBase)
			print("fish left: ", left.size(), " effects left: ", fx.size())
			return true
	return false
