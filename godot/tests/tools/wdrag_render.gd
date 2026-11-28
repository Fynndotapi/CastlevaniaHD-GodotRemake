# Debug render (not headless): godot --path godot --script res://tests/tools/wdrag_render.gd -- <out prefix>
# White Dragon (docs/enemies/wdrag.md): idle sway, breath, lunge + strike, both facings, death + 5 s; nothing may be left.
extends SceneTree
var f := 0
var es: Array = []
var stage := Node2D.new()
var pre := "user://wdrag"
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
	stage.scale = Vector2(1.5, 1.5)
	stage.position = Vector2(-100, -60)
	root.add_child(stage)
	pl.position = Vector2(600, 260)
	stage.add_child(pl)
	for i in 2:
		var e := EnemyWhiteDragon.new()
		e.position = Vector2(300 if i == 0 else 900, 200)
		e.facing = 1 if i == 0 else -1
		var wall := 280.0 if i == 0 else 920.0
		e.is_solid = func(q: Vector2) -> bool: return q.x < wall if i == 0 else q.x > wall
		e.spawn_shot = func(s) -> void: stage.add_child(s)
		stage.add_child(e)
		e.setup("res://assets/enemies/wdrag", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/wdrag/enemy.json")), pl)
		es.append(e)

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(_d: float) -> bool:
	f += 1
	match f:
		60: _snap("idle")
		200, 260, 320, 380, 440, 500, 560, 620, 680, 740: _snap("act%d" % f)
		900:
			for e in es: e.kill()
		930: _snap("dead0")
		1000: _snap("dead1")
		1500:
			var left := stage.get_children().filter(func(c): return not (c is ColorRect or c == pl or c is EnemyWhiteDragon))
			print("left: ", left.size(), " ", left.map(func(c): return c.get_class()))
			return true
	return false
