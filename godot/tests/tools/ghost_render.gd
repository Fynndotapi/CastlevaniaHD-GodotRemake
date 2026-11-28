# Debug render (not headless): godot --path godot --script res://tests/tools/ghost_render.gd -- <out prefix>
# Ghost (docs/enemies/sf_bor.md): fade-in (alpha ramp), opaque drift, chase, the death effects and 5 s after; nothing may be left.
extends SceneTree
var f := 0
var es: Array = []
var stage := Node2D.new()
var pre := "user://ghost"
var pl := Node2D.new()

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
	stage.position = Vector2(-120 * 4, -50 * 4)
	root.add_child(stage)
	pl.position = Vector2(5000, 100)
	stage.add_child(pl)
	for i in 2:
		var e := EnemyGhost.new()
		e.position = Vector2(180 + 100 * i, 100)
		e.facing = 1 if i == 0 else -1
		stage.add_child(e)
		e.setup("res://assets/enemies/sf_bor", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/sf_bor/enemy.json")), pl)
		es.append(e)

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(_d: float) -> bool:
	f += 1
	match f:
		40: _snap("fade_a")
		120: _snap("fade_b")
		300: _snap("opaque")
		301:
			for e in es: pl.position = e.position + Vector2(40, 0)
		420: _snap("chase")
		500:
			pl.position = Vector2(5000, 0)
			for e in es: e.kill()
		503: _snap("dead0")
		515: _snap("dead1")
		535: _snap("dead2")
		900:
			var left := stage.get_children().filter(func(c): return not (c is ColorRect or c == pl or c is EnemyGhost))
			print("left: ", left.size(), " ", left.map(func(c): return c.get_class()))
			return true
	return false
