# Debug render (not headless): godot --path godot --script res://tests/tools/syoku_render.gd -- <out prefix>
# Man-eating Plant (docs/enemies/syoku.md): two copies (facing left / right of their player): the head anims 1 (wait), 0 (seed balls), 2 (Demonseed)
# with the shots in flight, the open state with its boxes, then the death of both at fixed times (tint, shake, head pinch, stems from the top, bulb
# fade) and 5 s after (nothing may be left but the floor).
extends SceneTree
var f := 0
var ps: Array = []
var ms: Array = []
var stage := Node2D.new()
var pre := "user://syoku"
const FLOOR := 300.0
var _t_dead := -1
var _snaps := {}   # death time -> frame offset
var _left := -1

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
	root.add_child(stage)
	var fl := ColorRect.new()
	fl.color = Color(0.25, 0.25, 0.3)
	fl.position = Vector2(-200, FLOOR)
	fl.size = Vector2(1400, 200)
	stage.add_child(fl)
	var cam := Camera2D.new()
	cam.position = Vector2(300, 230)
	cam.zoom = Vector2(2.0, 2.0)
	stage.add_child(cam)
	var json = JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/fu_he/enemy.json"))
	json.stats = StageObjects._param_stats("syoku")
	for i in 2:
		var t := Node2D.new()   # a target 150 px in front
		t.position = Vector2(50 if i == 0 else 550, FLOOR)
		t.set_script(_target_script())
		stage.add_child(t)
		ps.append(t)
		var m := EnemyManEatingPlant.new()
		m.position = Vector2(150 + 300 * i, FLOOR)
		m.facing = -1 if i == 0 else 1
		m.is_solid = func(q: Vector2) -> bool: return q.y >= FLOOR
		m.spawn_shot = func(s) -> void: stage.add_child(s)
		stage.add_child(m)
		m.setup("res://assets/enemies/fu_he", json, t)
		ms.append(m)

func _target_script() -> GDScript:
	var g := GDScript.new()
	g.source_code = "extends Node2D\nfunc target_point() -> Vector2: return position + Vector2(0, -30)\nfunc body_rect() -> Rect2: return Rect2(position + Vector2(-4, -39), Vector2(8, 39))\n"
	g.reload()
	return g

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(_d: float) -> bool:
	f += 1
	if f == 30: _snap("wait")
	if f == 150 or f == 200 or f == 250 or f == 330: _snap("fight%d" % f)
	if f == 340:
		for i in 2:
			ms[i].receive_hit(99999.0)
		_t_dead = f
	if _t_dead > 0:
		var k := f - _t_dead
		for sec in [0.5, 1.2, 1.55, 1.75, 1.95, 2.15, 2.45, 2.75, 2.9, 3.0, 3.08]:
			if k == int(sec * 60.0):
				_snap("death%03d" % int(sec * 100.0))
		if k == int(3.1 * 60.0) + 300:   # 5 s after the removal
			_snap("after5s")
			var left := 0
			var shots := 0
			for c in stage.get_children():
				if c is FxBurst or c is FxSprite or c is FxBlob or (c is EnemyManEatingPlant and not c.removed):
					left += 1
				if c is EnemySeedBall or c is EnemyDemonseed:
					shots += 1   # shots of a dead owner fly on and free themselves (10 s cull)
			print("LEFT effects + plants: ", left, " (shots still flying: ", shots, ")")
			quit(0)
	return false
