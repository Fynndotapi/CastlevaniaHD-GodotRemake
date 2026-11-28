# Debug render (not headless): godot --path godot --script res://tests/tools/oferia_render.gd -- <out prefix>
# Frozen Shade (docs/enemies/oferia.md): float, turn, ice needles, breath, death mist + 5 s after, both facings; nothing may be left.
extends SceneTree
var f := 0
var es: Array = []
var stage := Node2D.new()
var pre := "user://oferia"
var pl := Node2D.new()

func _init() -> void:
	SePlayer.enabled = false
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: pre = a[0]
	var bg := ColorRect.new()
	bg.color = Color(0.4, 0.4, 0.4)
	bg.size = Vector2(4000, 4000)
	bg.position = Vector2(-2000, -2000)
	bg.z_index = -4000
	root.add_child(bg)
	stage.scale = Vector2(3, 3)
	stage.position = Vector2(-100 * 3, -20 * 3)
	root.add_child(stage)
	pl.position = Vector2(5000, 100)
	stage.add_child(pl)
	for i in 2:
		var e := EnemyFrozenShade.new()
		e.position = Vector2(200 + 250 * i, 150)
		e.facing = 1 if i == 0 else -1
		e.spawn_shot = func(s) -> void: stage.add_child(s)
		stage.add_child(e)
		e.setup("res://assets/enemies/oferia", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/oferia/enemy.json")), pl)
		es.append(e)

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(_d: float) -> bool:
	f += 1
	match f:
		120: _snap("float")
		121:
			for e in es:
				pl.position = e._point() - Vector2(e.facing * 80, 0)   # behind -> turn
		150: _snap("turn")
		200: pl.position = Vector2(5000, 100)
		201:
			for e in es:
				e.state = EnemyFrozenShade.S_NEEDLE; e.sub = 0
		420: _snap("needles")
		700:
			for e in es:
				e.state = EnemyFrozenShade.S_BREATH; e.sub = 0
		860: _snap("windup")
		1040: _snap("breath")
		1100: _snap("breath2")
		1500:
			for e in es: e.kill()
		1510: _snap("dead0")
		1540: _snap("dead1")
		1560: _snap("dead2")
		1580: _snap("dead3")
		1598: _snap("dead4")
		2100:
			var left := stage.get_children().filter(func(c): return not (c is ColorRect or c == pl or c is EnemyFrozenShade))
			print("left: ", left.size(), " ", left.map(func(c): return c.get_class()))
			return true
	return false
