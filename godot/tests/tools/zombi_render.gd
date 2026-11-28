# Debug render (not headless): godot --path godot --script res://tests/tools/zombi_render.gd -- <out prefix>
# Zombie (docs/enemies/zombi.md): both facings through the rise (anim 0), the walk (anim 1), the sink (anim 2), and the death scatter (frame 16)
# + 5 s; nothing may be left on the stage afterwards.
extends SceneTree
const STUB := """extends Node2D
func target_point() -> Vector2: return position + Vector2(0, -20.5)
func _draw() -> void:
	draw_rect(Rect2(-8, -40, 16, 40), Color(0.2, 0.5, 1.0, 0.8))
"""
var f := 0
var es: Array = []
var pls: Array = []
var stage := Node2D.new()
var pre := "user://zombi"
const FLOOR_Y := 320.0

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
	stage.position = Vector2(0, -120)
	root.add_child(stage)
	var floor_r := ColorRect.new()
	floor_r.color = Color(0.25, 0.2, 0.2)
	floor_r.position = Vector2(0, FLOOR_Y)
	floor_r.size = Vector2(1000, 100)
	floor_r.z_index = -10
	stage.add_child(floor_r)
	var h := StageHit.new()
	h.w = 64
	h.h = 40
	h.data.resize(64 * 40 * 2)
	for x in 64:
		for y in 40:
			h.data[(y * 64 + x) * 2 + 1] = 3 if y >= 20 else 0
	var gs := GDScript.new()
	gs.source_code = STUB
	gs.reload()
	for i in 2:
		var pl: Node2D = gs.new()
		pl.position = Vector2(400 if i == 0 else 800, FLOOR_Y - 40)
		stage.add_child(pl)
		pls.append(pl)
		var e := EnemyZombie.new()
		e.position = Vector2(200 if i == 0 else 600, FLOOR_Y - 1)
		e.hit = h
		e.is_solid = h.point
		stage.add_child(e)
		e.setup("res://assets/enemies/zombi", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/zombi/enemy.json")), pl)
		es.append(e)

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(_d: float) -> bool:
	f += 1
	match f:
		2:
			es[0].facing = 1
			es[1].facing = -1
			for e in es: e.timer = 0.0   # rise now
		4, 8, 12, 16, 20, 24, 28, 32: _snap("rise%d" % f)
		40, 50, 60, 70, 80, 90, 100: _snap("walk%d" % f)
		120:
			for e in es: e.walk_t = 9.9   # sink
		124, 128, 132, 136, 140: _snap("sink%d" % f)
		160:
			for e in es: e.receive_hit(9999.0)
		162, 166, 172, 180, 190, 210, 240, 280, 340, 440, 540: _snap("dead%d" % f)
		700:
			for e in es: print("removed ", e.removed)
		800:
			var left := stage.get_children().filter(func(c): return not (c is ColorRect or c in pls or c is EnemyZombie))
			print("left: ", left.size(), " ", left.map(func(c): return c.get_class()))
			return true
	return false
