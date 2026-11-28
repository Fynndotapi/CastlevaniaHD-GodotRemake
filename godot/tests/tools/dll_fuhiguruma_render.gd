# Debug render (not headless): godot --path godot --script res://tests/tools/dll_fuhiguruma_render.gd -- <out prefix>
# DLL_FuHiguruma (docs/enemies/DLL_FuHiguruma.md): two wheels (facing right / left) roll on a floor with a gap (they hop it), turn at the walls, then die; nothing may be left 5 s after.
extends SceneTree
const DIR := "res://assets/enemies_dlc/03/dll_higuru/higuru"
var f := 0
var es: Array = []
var stage := Node2D.new()
var pre := "user://dllhiguruma"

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
		if x < 11 or x > 14:
			h.set_type(x, 8, 3)   # floor row y 128 with a 4 tile (64 px) gap
	for y in 8:
		h.set_type(0, y, 3)
		h.set_type(29, y, 3)
		var wall_marker := ColorRect.new()
	for x in 30:
		if x < 11 or x > 14:
			var r := ColorRect.new()
			r.color = Color(0.25, 0.2, 0.2)
			r.size = Vector2(16, 16)
			r.position = Vector2(x * 16, 128)
			stage.add_child(r)
	for i in 2:
		var e := EnemyDllFuHiguruma.new()
		e.position = Vector2(60 + 40 * i, 120)
		e.facing = 1 if i == 0 else -1
		e.hit = h
		e.room_at = func(_p: Vector2) -> int: return 1
		stage.add_child(e)
		e.setup(DIR, {"stats": StageObjects._dlc_stats("DLL_FuHiguruma")}, null)
		es.append(e)

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(_d: float) -> bool:
	f += 1
	match f:
		30: _snap("roll")
		90: _snap("near_gap")
		105: _snap("hop")
		400:
			for e in es:
				e.kill()
		403: _snap("dead0")
		420: _snap("dead1")
		440: _snap("dead2")
		700:
			var left := stage.get_children().filter(func(c): return c is EnemyDllFuHiguruma and not c.removed)
			var fx := stage.get_children().filter(func(c): return c is AnimatedSprite2D and not c is EnemyBase)
			print("wheels left: ", left.size(), " effects left: ", fx.size())
			return true
	return false
