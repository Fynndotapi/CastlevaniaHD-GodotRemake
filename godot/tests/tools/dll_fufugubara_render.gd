# Debug render (not headless): godot --path godot --script res://tests/tools/dll_fufugubara_render.gd -- <out prefix>
# DLL_FuFugubara (docs/enemies/DLL_FuFugubara.md): two walkers (facing right / left) patrol toward the target between them, stand to shoot (no shot object yet), then die; nothing may be left 5 s after.
extends SceneTree
const DIR := "res://assets/enemies_dlc/03/dll_fuguba/fuguba"
var f := 0
var es: Array = []
var stage := Node2D.new()
var tgt := Node2D.new()
var pre := "user://dllfusimon"

func _init() -> void:
	SePlayer.enabled = false
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: pre = a[0]
	var bg := ColorRect.new()
	bg.color = Color(0.3, 0.35, 0.4)
	bg.size = Vector2(4000, 4000)
	bg.position = Vector2(-2000, -2000)
	bg.z_index = -4000
	root.add_child(bg)
	stage.scale = Vector2(3, 3)
	root.add_child(stage)
	var h := StageHit.new()
	h.w = 30
	h.h = 10
	h.data.resize(30 * 10 * 2)
	for x in 30:
		h.set_type(x, 8, 3)
		var r := ColorRect.new()
		r.color = Color(0.25, 0.2, 0.2)
		r.size = Vector2(16, 16)
		r.position = Vector2(x * 16, 128)
		stage.add_child(r)
	stage.add_child(tgt)
	tgt.position = Vector2(150, 128)
	for i in 2:
		var e := EnemyDllFuFugubara.new()
		e.position = Vector2(70 + 160 * i, 120)
		e.facing = 1 if i == 0 else -1
		e.hit = h
		e.room_at = func(_p: Vector2) -> int: return 1
		stage.add_child(e)
		e.setup(DIR, {"stats": StageObjects._dlc_stats("DLL_FuFugubara")}, tgt)
		es.append(e)

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(_d: float) -> bool:
	f += 1
	match f:
		60: _snap("walk")
		100: _snap("stand")
		140: _snap("stand2")
		200: _snap("later")
		400:
			for e in es:
				e.kill()
		403: _snap("dead0")
		420: _snap("dead1")
		700:
			var left := stage.get_children().filter(func(c): return c is EnemyDllFuFugubara and not c.removed)
			var fx := stage.get_children().filter(func(c): return c is AnimatedSprite2D and not c is EnemyBase)
			print("walkers left: ", left.size(), " effects left: ", fx.size())
			return true
	return false
