# Debug render (not headless): godot --path godot --script res://tests/tools/ectoplasm_render.gd -- <out prefix>
# Ectoplasm (docs/enemies/fu_he.md): wander with wisps, both set.dat facings (never mirrored), hit wobble, spiral + dash lunge, brake, death (sink, shrink,
# sparks, flame blobs, fade) + 5 s; nothing may be left.
extends SceneTree
const STUB := """extends Node2D
func target_point() -> Vector2: return position + Vector2(0, -20.5)
func _draw() -> void:
	draw_rect(Rect2(-8, -40, 16, 40), Color(0.2, 0.5, 1.0, 0.8))
"""
var f := 0
var es: Array = []
var stage := Node2D.new()
var pre := "user://ecto"
var pl: Node2D

func _init() -> void:
	SePlayer.enabled = false
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: pre = a[0]
	var bg := ColorRect.new()
	bg.color = Color(0.3, 0.3, 0.35)
	bg.size = Vector2(4000, 4000)
	bg.position = Vector2(-2000, -2000)
	bg.z_index = -4000
	root.add_child(bg)
	stage.scale = Vector2(2.0, 2.0)
	stage.position = Vector2(-100, -150)
	root.add_child(stage)
	var gs := GDScript.new()
	gs.source_code = STUB
	gs.reload()
	pl = gs.new()
	pl.position = Vector2(300, 300)
	stage.add_child(pl)
	for i in 2:
		var e := EnemyEctoplasm.new()
		e.position = Vector2(200 if i == 0 else 420, 250)
		e.facing = 1 if i == 0 else -1
		stage.add_child(e)
		e.setup("res://assets/enemies/fu_he", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/fu_he/enemy.json")), pl)
		es.append(e)

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(_d: float) -> bool:
	f += 1
	match f:
		60, 120: _snap("wander%d" % f)
		130: es[0].receive_hit(1.0)
		135, 150, 165: _snap("wobble%d" % f)
		190, 215, 240, 270, 300: _snap("lunge%d" % f)
		420: es[0].receive_hit(9999.0)
		425: es[1].receive_hit(9999.0)
		430, 450, 480, 520, 560: _snap("dead%d" % f)
		900:
			var left := stage.get_children().filter(func(c): return not (c is ColorRect or c == pl or c is EnemyEctoplasm))
			print("left: ", left.size(), " ", left.map(func(c): return c.get_class()))
			return true
	return false
