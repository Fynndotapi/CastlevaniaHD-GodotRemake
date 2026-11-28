# Debug render (not headless): godot --path godot --script res://tests/tools/une_render.gd -- <out prefix>
# Une (docs/enemies/sf_une.md): hidden bud, sprout (A_UNE0), bite loop (A_UNE1), both set.dat facings (never mirrored), death (debris + puff + fade) + 5 s; nothing may be left.
extends SceneTree
const STUB := """extends Node2D
func target_point() -> Vector2: return position + Vector2(0, -20.5)
func _draw() -> void:
	draw_rect(Rect2(-8, -40, 16, 40), Color(0.2, 0.5, 1.0, 0.8))
"""
var f := 0
var es: Array = []
var stage := Node2D.new()
var pre := "user://une"
var pl: Node2D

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
	stage.scale = Vector2(3.0, 3.0)
	stage.position = Vector2(-300, -400)
	root.add_child(stage)
	var floor_r := ColorRect.new()
	floor_r.color = Color(0.25, 0.2, 0.2)
	floor_r.position = Vector2(0, 302)
	floor_r.size = Vector2(1000, 100)
	floor_r.z_index = -10
	stage.add_child(floor_r)
	var gs := GDScript.new()
	gs.source_code = STUB
	gs.reload()
	pl = gs.new()
	pl.position = Vector2(1500, 300)
	stage.add_child(pl)
	for i in 2:
		var e := EnemyUne.new()
		e.position = Vector2(300 if i == 0 else 500, 300)
		e.facing = 1 if i == 0 else -1
		e.is_solid = func(q: Vector2) -> bool: return q.y >= 302.0
		stage.add_child(e)
		e.setup("res://assets/enemies/sf_une", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/sf_une/enemy.json")), pl)
		es.append(e)

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(_d: float) -> bool:
	f += 1
	match f:
		30: _snap("hidden")
		40: pl.position = Vector2(400, 320)
		46, 52, 58, 64, 70: _snap("sprout%d" % f)
		120: _snap("bite0")
		126: _snap("bite1")
		200: es[0].receive_hit(9999.0)
		205: es[1].receive_hit(9999.0)
		208, 215, 222, 230, 240: _snap("dead%d" % f)
		560:
			var left := stage.get_children().filter(func(c): return not (c is ColorRect or c == pl or c is EnemyUne))
			print("left: ", left.size(), " ", left.map(func(c): return c.get_class()))
			return true
	return false
