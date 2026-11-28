# Debug render (not headless): godot --path godot --script res://tests/tools/imp_render.gd -- <out prefix>
# Imp (docs/enemies/imp.md): hidden imp appearing (smoke fade), chase / hover both facings, swoop dash, Sickle Moon cast (EnemySickleMoon), possession
# (latch, shake, hold above the player), death (knock, spin, colour fade, smoke) + 5 s; nothing may be left.
extends SceneTree
const STUB := """extends Node2D
var possessed_by: Node = null
var forced_dir := 0
var dead := false
func target_point() -> Vector2: return position + Vector2(0, -20.5)
func body_rect() -> Rect2: return Rect2(position + Vector2(-8, -41), Vector2(16, 41))
func _draw() -> void:
	draw_rect(Rect2(-8, -41, 16, 41), Color(0.2, 0.5, 1.0, 0.8))
"""
var f := 0
var stage := Node2D.new()
var pre := "user://imp"
var pl: Node2D
var m: EnemyImp
var h: EnemyImp
var shots: Array = []

func _make(pos: Vector2, param: int, facing := 1) -> EnemyImp:
	var e := EnemyImp.new()
	e.position = pos
	e.param = param
	e.facing = facing
	stage.add_child(e)
	e.setup("res://assets/enemies/imp", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/imp/enemy.json")), pl)
	e.spawn_shot = func(s: Node) -> void:
		shots.append(s)
		stage.add_child(s)
	return e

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
	stage.scale = Vector2(3.0, 3.0)
	stage.position = Vector2(-300, -450)
	root.add_child(stage)
	var fl := ColorRect.new()
	fl.color = Color(0.25, 0.2, 0.2)
	fl.position = Vector2(0, 302)
	fl.size = Vector2(1000, 100)
	fl.z_index = -10
	stage.add_child(fl)
	var gs := GDScript.new()
	gs.source_code = STUB
	gs.reload()
	pl = gs.new()
	pl.position = Vector2(400, 300)
	stage.add_child(pl)
	m = _make(Vector2(550, 230), 1, -1)
	h = _make(Vector2(250, 250), 0x10, 1)

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(_d: float) -> bool:
	f += 1
	match f:
		20: _snap("hidden")
		30: h.position = pl.position + Vector2(-100, -40)   # inside the 16 px range after the move
		32: h.range_px = 256.0
		40, 60, 90, 130: _snap("appear%d" % f)
		150: m.state = EnemyImp.S_SWOOP; m.sub = 0
		170, 185, 200, 215, 240: _snap("swoop%d" % f)
		260: m.state = EnemyImp.S_CAST; m.sub = 0
		275, 300, 330, 380: _snap("cast%d" % f)
		420: m.state = EnemyImp.S_POSSESS; m.sub = 0
		450, 500, 560, 620, 700, 780, 860: _snap("possess%d" % f)
		1000:
			m.receive_hit(9999.0)
			h.receive_hit(9999.0)
		1005, 1015, 1030, 1050, 1070: _snap("dead%d" % f)
		1400:
			var left := stage.get_children().filter(func(c): return not (c is ColorRect or c == pl or c is EnemyImp))
			print("left: ", left.size(), " ", left.map(func(c): return c.get_class()), " imps removed: ", m.removed, " ", h.removed)
			return true
	return false
