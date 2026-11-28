# Debug render (not headless): godot --path godot --script res://tests/tools/sedm_render.gd -- <out prefix>
# Sea Demon (docs/enemies/sedm.md): both facings through swim idle, hover, the dive attack (lunge / brake / wind-up / dash), the full ice shot cycle (aim, B1..B4 + fang),
# emerge (param 1) and death (two debris waves, end sprite) + 5 s; nothing may be left on the stage afterwards.
extends SceneTree
const STUB := """extends Node2D
func target_point() -> Vector2: return position + Vector2(0, -20.5)
func body_rect() -> Rect2: return Rect2(position + Vector2(-8, -41), Vector2(16, 41))
func _draw() -> void:
	draw_rect(Rect2(-8, -41, 16, 41), Color(0.2, 0.5, 1.0, 0.8))
"""
var f := 0
var es: Array = []
var pls: Array = []
var stage := Node2D.new()
var pre := "user://sedm"
const FLOOR_Y := 302.0

func _init() -> void:
	SePlayer.enabled = false
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: pre = a[0]
	var bg := ColorRect.new()
	bg.color = Color(0.1, 0.2, 0.3)
	bg.size = Vector2(4000, 4000)
	bg.position = Vector2(-2000, -2000)
	bg.z_index = -4000
	root.add_child(bg)
	stage.scale = Vector2(2.0, 2.0)
	stage.position = Vector2(0, 100)
	root.add_child(stage)
	var floor_r := ColorRect.new()
	floor_r.color = Color(0.25, 0.2, 0.2)
	floor_r.position = Vector2(0, FLOOR_Y)
	floor_r.size = Vector2(1400, 100)
	floor_r.z_index = -10
	stage.add_child(floor_r)
	var h := StageHit.new()
	h.w = 90
	h.h = 40
	h.data.resize(90 * 40 * 2)
	for x in 90:
		for y in 40:
			h.data[(y * 90 + x) * 2 + 1] = 3 if y >= 19 else 0
	var gs := GDScript.new()
	gs.source_code = STUB
	gs.reload()
	for i in 3:
		var pl: Node2D = gs.new()
		pl.position = Vector2(130 + 210 * i, FLOOR_Y)
		stage.add_child(pl)
		pls.append(pl)
		var e := EnemySeaDemon.new()
		e.position = Vector2(60 + 210 * i, 200)
		e.param = 1 if i == 2 else 0
		e.facing = 1 if i != 1 else -1
		e.hit = h
		e.is_solid = h.point
		stage.add_child(e)
		e.setup("res://assets/enemies/sedm00", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/sedm00/enemy.json")), pl)
		es.append(e)

func _snap(n: String) -> void:
	print(n, " ", es.map(func(e): return "%d %s v%s" % [e.state, e.position.round(), e.vel.round()]))
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(_d: float) -> bool:
	f += 1
	match f:
		5, 40: _snap("idle%d" % f)
		60:   # player close: wake, wait 1 s, hover
			pls[0].position = Vector2(130, FLOOR_Y - 100)
			pls[1].position = Vector2(340, FLOOR_Y - 100)
			pls[2].position = Vector2(550, FLOOR_Y - 100)
		100, 140, 180, 220, 260, 300: _snap("wake%d" % f)
		330:   # dive attack on 0, ice shot on 1
			es[0]._goto(EnemySeaDemon.S_LUNGE)
			es[1]._goto(EnemySeaDemon.S_AIM)
		340, 370, 400, 430, 460, 490, 520, 550, 580, 620, 660, 700: _snap("atk%d" % f)
		740: es[0]._goto(EnemySeaDemon.S_BRAKE)
		760: es[0].rng.seed = 1
		800, 840, 880, 920: _snap("dive%d" % f)
		1000:
			for e in es: e.receive_hit(9999.0)
		1004, 1012, 1020, 1030, 1050, 1080, 1120, 1160, 1220, 1300: _snap("dead%d" % f)
		1700:
			for e in es: print("removed ", e.removed)
		1800:
			var left := stage.get_children().filter(func(c): return not (c is ColorRect or c in pls or c is EnemySeaDemon))
			print("left: ", left.size(), " ", left.map(func(c): return c.get_class()))
			return true
	return false
