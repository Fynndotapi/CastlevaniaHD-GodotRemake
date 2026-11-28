# Debug render (not headless): godot --path godot --script res://tests/tools/dll_fuketsugan_render.gd -- <out prefix>
# DLL_FuKetsugan (docs/enemies/DLL_FuKetsugan.md): two heads hover over a target, chase to 80 px above it, extend the tail after 3 s, then die; nothing may be left 5 s after.
extends SceneTree
const DIR := "res://assets/enemies_dlc/03/dll_ketsugan/ketsugan"
var f := 0
var es: Array = []
var stage := Node2D.new()
var tgt := Node2D.new()
var pre := "user://dllfuketsugan"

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
	var r := ColorRect.new()
	r.color = Color(0.25, 0.2, 0.2)
	r.size = Vector2(480, 16)
	r.position = Vector2(0, 150)
	stage.add_child(r)
	var p := ColorRect.new()   # the target marker, 8 x 39 like the player rect
	p.color = Color(0.9, 0.7, 0.3, 0.8)
	p.size = Vector2(8, 39)
	p.position = Vector2(-4, -39)
	tgt.add_child(p)
	stage.add_child(tgt)
	tgt.position = Vector2(150, 150)
	for i in 2:
		var e := EnemyDllFuKetsugan.new()
		e.position = Vector2(70 + 170 * i, 30 + 10 * i)
		e.facing = 1
		e.room_at = func(_p: Vector2) -> int: return 1
		stage.add_child(e)
		e.setup(DIR, {"stats": StageObjects._dlc_stats("DLL_FuKetsugan")}, tgt)
		es.append(e)

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(_d: float) -> bool:
	f += 1
	if f % 20 == 0 and f < 400: print(f, " ", es.map(func(e): return [e.state, snappedf(e.chase_t, 0.1), e.position.snapped(Vector2(1,1)), e.spr.animation]))
	match f:
		30: _snap("idle")
		120: _snap("chase")
		200: _snap("over")
		203, 208, 213, 220:
			_snap("tail%d" % f)
		500:
			for e in es:
				e.kill()
		503: _snap("dead0")
		520: _snap("dead1")
		900:
			var left := stage.get_children().filter(func(c): return c is EnemyDllFuKetsugan and not c.removed)
			var fx := stage.get_children().filter(func(c): return c is AnimatedSprite2D and not c is EnemyBase)
			print("heads left: ", left.size(), " effects left: ", fx.size(), " states: ", es.map(func(e): return e.state))
			return true
	return false
