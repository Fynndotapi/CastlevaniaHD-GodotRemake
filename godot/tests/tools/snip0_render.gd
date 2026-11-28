# Debug render (not headless): godot --path godot --script res://tests/tools/snip0_render.gd -- <out prefix>
# Lerajie (docs/enemies/snip0.md): both facings through the shoot cycle (sight line, bullet), jump back, jump into a wall + wall shot, death from the
# wall and death on the ground (darkening, rifle drop, ash cells, smoke) + 5 s; nothing may be left on the stage afterwards.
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
var pre := "user://snip0"
const FLOOR_Y := 302.0
const WALL_R := 780.0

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
	stage.position = Vector2(0, -60)
	root.add_child(stage)
	var floor_r := ColorRect.new()
	floor_r.color = Color(0.25, 0.2, 0.2)
	floor_r.position = Vector2(0, FLOOR_Y)
	floor_r.size = Vector2(1000, 100)
	floor_r.z_index = -10
	stage.add_child(floor_r)
	var wall_r := ColorRect.new()
	wall_r.color = Color(0.25, 0.2, 0.2)
	wall_r.position = Vector2(WALL_R, 0)
	wall_r.size = Vector2(100, FLOOR_Y)
	wall_r.z_index = -10
	stage.add_child(wall_r)
	var wall_l := ColorRect.new()
	wall_l.color = Color(0.25, 0.2, 0.2)
	wall_l.position = Vector2(-100, 0)
	wall_l.size = Vector2(100, FLOOR_Y)
	wall_l.z_index = -10
	stage.add_child(wall_l)
	var gs := GDScript.new()
	gs.source_code = STUB
	gs.reload()
	for i in 2:
		var pl: Node2D = gs.new()
		pl.position = Vector2(5000, FLOOR_Y)
		stage.add_child(pl)
		pls.append(pl)
		var e := EnemyLerajie.new()
		e.position = Vector2(300 if i == 0 else 700, FLOOR_Y)
		e.facing = 1 if i == 0 else -1
		e.is_solid = func(q: Vector2) -> bool: return q.y >= FLOOR_Y or q.x >= WALL_R or q.x <= 0.0
		stage.add_child(e)
		e.setup("res://assets/enemies/snip0", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/snip0/enemy.json")), pl)
		es.append(e)

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

# Player dx px in front of each Lerajie (signed toward its facing), same height.
func _player(dx: float) -> void:
	for i in 2:
		var e = es[i]
		pls[i].position = Vector2(e.position.x + dx * float(e.facing), FLOOR_Y)

func _physics_process(_d: float) -> bool:
	f += 1
	match f:
		20: _snap("idle")
		30: _player(200.0)                                      # aware: faces, aims, fires
		60, 90, 120, 150, 180, 200: _snap("shoot%d" % f)
		330: _player(40.0)                                      # too close: jump back
		345, 360, 375, 390, 410: _snap("back%d" % f)
		480:
			_player(5000.0)
			es[0].position.x = WALL_R - 60.0; es[0].facing = 1; es[0]._enter(EnemyLerajie.S_JUMP_FWD)    # jump into the wall
			es[1].position.x = 60.0; es[1].facing = -1; es[1]._enter(EnemyLerajie.S_JUMP_FWD)
		490, 500, 510, 530, 560: _snap("wall%d" % f)
		620: _player(150.0)                                     # wall shot
		650, 690, 730, 780, 840: _snap("wallshot%d" % f)
		900:
			_player(5000.0)
			for e in es: e.receive_hit(9999.0)                  # death from the wall
		905, 915, 930, 960, 1000, 1040, 1080, 1120, 1160, 1200, 1260: _snap("walldeath%d" % f)
		1330:
			print("after wall death: ", es.map(func(e): return [e.state, e.sub, e.removed, e.visible]))
			for e in es:
				e.removed = false; e.visible = true; e.hp = e.max_hp; e._reset()
				e.position.x = 400.0
		1340: for e in es: e.receive_hit(9999.0)                # death on the ground
		1345, 1360, 1380, 1400, 1440, 1480, 1520, 1560, 1600, 1660: _snap("grounddeath%d" % f)
		1980:
			var left := stage.get_children().filter(func(c): return not (c is ColorRect or c in pls or c is EnemyLerajie))
			print("left: ", left.size(), " ", left.map(func(c): return c.get_class()))
			print("enemy children: ", es.map(func(e): return e.get_child_count()))
			return true
	return false
