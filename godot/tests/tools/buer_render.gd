# Debug render (not headless): godot --path godot --script res://tests/tools/buer_render.gd -- <out prefix>
# Buer (docs/enemies/buer.md): both facings through the wait and the slow roll, the player-triggered accelerate / fast roll (spark part, floor sparks) / brake, a wall
# reversal with ten sparks, and death + 5 s; nothing may be left on the stage afterwards.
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
var pre := "user://buer"
const FLOOR_Y := 302.0
var wall_x := 1e9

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
	stage.scale = Vector2(2.0, 2.0)
	stage.position = Vector2(0, -160)
	root.add_child(stage)
	var floor_r := ColorRect.new()
	floor_r.color = Color(0.25, 0.2, 0.2)
	floor_r.position = Vector2(0, FLOOR_Y)
	floor_r.size = Vector2(1000, 100)
	floor_r.z_index = -10
	stage.add_child(floor_r)
	var wall_r := ColorRect.new()
	wall_r.color = Color(0.3, 0.25, 0.25)
	wall_r.position = Vector2(560, FLOOR_Y - 120)
	wall_r.size = Vector2(60, 120)
	wall_r.z_index = -10
	stage.add_child(wall_r)
	var gs := GDScript.new()
	gs.source_code = STUB
	gs.reload()
	for i in 2:
		var pl: Node2D = gs.new()
		pl.position = Vector2(1500, FLOOR_Y)
		stage.add_child(pl)
		pls.append(pl)
		var e := EnemyBuer.new()
		e.position = Vector2(150 if i == 0 else 500, FLOOR_Y - EnemyBuer.FEET)
		e.facing = 1 if i == 0 else -1
		e.is_solid = func(q: Vector2) -> bool: return q.y >= FLOOR_Y or (q.x >= 560.0 and q.x < 620.0 and q.y >= FLOOR_Y - 120.0)
		e.staged = true
		stage.add_child(e)
		e.setup("res://assets/enemies/buer", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/buer/enemy.json")), pl)
		es.append(e)

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(_d: float) -> bool:
	f += 1
	match f:
		2:
			for e in es: e.wait = 0.05
		20, 60: _snap("roll%d" % f)                                  # slow roll both facings (flames trail, wheel turns)
		70:
			for i in 2:   # the player ahead of each ball, 100 px
				pls[i].position = Vector2(es[i].position.x + 100.0 * es[i].dir, FLOOR_Y)
		74, 80, 86, 92, 100, 130, 200, 260: _snap("fast%d" % f)      # accelerate, spark part, floor sparks
		120:
			for i in 2: pls[i].position = Vector2(1500, FLOOR_Y)
		300, 340: _snap("fastB%d" % f)
		420, 440, 470: _snap("brake%d" % f)
	if f == 690:   # ball 0 close to the wall, rolling at it
		var e0: EnemyBuer = es[0]
		e0.position.x = 525.0
		e0.dir = 1.0
		e0.vel.x = 30.0
		e0.state = EnemyBuer.S_ROLL
		e0.roll_on = true
		e0.speed = 30.0
	match f:
		694, 700, 706, 712, 720, 740: _snap("wall%d" % f)
		760:
			for e in es: e.receive_hit(1.0)
			_snap("hit")
		800: for e in es: e.receive_hit(9999.0)
		802, 806, 812, 820, 830, 850, 880, 900, 940, 1000, 1100: _snap("dead%d" % f)
		1500:
			for e in es: print("removed ", e.removed)
		1600:
			var left := stage.get_children().filter(func(c): return not (c is ColorRect or c in pls or c is EnemyBuer))
			print("left: ", left.size(), " ", left.map(func(c): return c.get_class()))
			return true
	return false
