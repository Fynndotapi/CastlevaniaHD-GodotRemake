# Debug render (not headless): godot --path godot --script res://tests/tools/fleaman_render.gd -- <out prefix>
# Fleaman (docs/enemies/nirus.md): two copies (facing right / left): crouch frame, hop frames (rise, fall), the death effects and 5 s after; nothing may be left.
extends SceneTree
const FLOOR := 300.0
var f := 0
var es: Array = []
var stage := Node2D.new()
var pre := "user://fleaman"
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
	var c := ColorRect.new()
	c.color = Color(0.3, 0.3, 0.3)
	c.size = Vector2(4000, 40)
	c.position = Vector2(-2000, FLOOR)
	c.z_index = -3999
	stage.add_child(c)
	stage.scale = Vector2(4, 4)
	stage.position = Vector2(-120 * 4, -200 * 4)
	root.add_child(stage)
	pl.position = Vector2(5000, FLOOR)
	stage.add_child(pl)
	for i in 2:
		var e := EnemyFleaman.new()
		e.position = Vector2(180 + 100 * i, FLOOR)
		e.facing = 1 if i == 0 else -1
		e.param = 1
		e.is_solid = func(p: Vector2) -> bool: return p.y >= FLOOR + 1.0
		stage.add_child(e)
		e.setup("res://assets/enemies/nirus", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/nirus/enemy.json")), pl)
		es.append(e)

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(_d: float) -> bool:
	f += 1
	match f:
		20: _snap("crouch")
		21:
			for e in es: pl.position = e.position + Vector2(50, 0)
		32: _snap("rise")
		48: _snap("apex")
		60: _snap("fall")
		200:
			pl.position = Vector2(5000, 0)
			for e in es: e.kill()
		203: _snap("dead0")
		215: _snap("dead1")
		235: _snap("dead2")
		600:
			var left := stage.get_children().filter(func(c): return not (c is ColorRect or c == pl or c is EnemyFleaman))
			print("left: ", left.size(), " ", left.map(func(c): return c.get_class()))
			return true
	return false
