# Debug render (not headless): godot --path godot --script res://tests/tools/dracula_form2_render.gd -- <out prefix>
# Dracula form 2 (docs/enemies/x1dr01.md): idle, turn, leap (afterimage + dust), big leap + RAY drops, cast fireball -> flame chain, beam + hover, ghost heads, both facings,
# the death (anim 8, morph, glow) + 5 s after. States are forced from the script; floor y = 700, walls at x 0 and 800.
extends SceneTree
const STUB := """extends Node2D
var dead := false
func target_point() -> Vector2: return position + Vector2(0, -20.5)
func body_rect() -> Rect2: return Rect2(position + Vector2(-4, -39), Vector2(8, 39))
func _draw() -> void:
	draw_rect(Rect2(-4, -39, 8, 39), Color(0.2, 0.5, 1.0, 0.8))
"""
const DIR := "res://assets/enemies/boss_x1dr01"
var f := 0
var m: DraculaForm2
var pl: Node2D
var stage := Node2D.new()
var pre := "user://dracula2"
var sched := []

func _init() -> void:
	SePlayer.enabled = false
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: pre = a[0]
	var bg := ColorRect.new()
	bg.color = Color(0.3, 0.3, 0.35)
	bg.size = Vector2(6000, 4000)
	bg.position = Vector2(-1000, -1000)
	bg.z_index = -4000
	root.add_child(bg)
	stage.position = Vector2(100, -300)
	root.add_child(stage)
	var fl := ColorRect.new()
	fl.color = Color(0.15, 0.12, 0.1)
	fl.size = Vector2(1200, 80)
	fl.position = Vector2(0, 701)
	fl.z_index = -10
	stage.add_child(fl)
	var gs := GDScript.new()
	gs.source_code = STUB
	gs.reload()
	pl = gs.new()
	pl.position = Vector2(500, 700)
	stage.add_child(pl)
	_make(Vector2(320, 630), 1)
	var t := 20
	# [state, facing, player x, snapshot frame offsets]
	var plan := [
		[DraculaForm2.S_IDLE, 1, 600, [10, 40]],
		[DraculaForm2.S_IDLE, -1, 100, [10]],
		[DraculaForm2.S_TURN, 1, 100, [20, 60, 100, 150]],
		[DraculaForm2.S_LEAP, 1, 600, [20, 40, 60, 80, 100, 120, 160, 220]],
		[DraculaForm2.S_LEAP, -1, 100, [60, 100, 140]],
		[DraculaForm2.S_BIG, 1, 600, [20, 60, 90, 120, 140, 160, 190, 220, 260, 300]],
		[DraculaForm2.S_CAST, 1, 600, [30, 90, 130, 160, 200, 260, 330]],
		[DraculaForm2.S_CAST, -1, 100, [90, 130, 160, 200, 260, 330]],
		[DraculaForm2.S_BEAM, 1, 600, [40, 100, 160, 200, 250, 300, 360, 420, 500]],
		[DraculaForm2.S_BEAM, -1, 100, [200, 300, 420]],
		[DraculaForm2.S_GHOST, 1, 600, [60, 120, 200, 260, 320, 380]],
		[DraculaForm2.S_GHOST, -1, 100, [120, 260]],
	]
	for e in plan:
		sched.append([t, "force", e])
		for o in e[3]:
			sched.append([t + o, "snap", "%s_%d_%d" % [str(e[0]), e[1], o]])
		t += int(e[3][-1]) + 90
	sched.append([t, "kill", null])
	for o in [30, 100, 200, 300, 400, 500, 560, 620, 680, 740, 800, 860, 920, 1000, 1100, 1300]:
		sched.append([t + o, "snap", "death_%d" % o])
	sched.append([t + 1500, "quit", null])

func _make(pos: Vector2, face: int) -> void:
	if m != null:
		m.queue_free()
	m = DraculaForm2.new()
	m.position = pos
	m.facing = face
	stage.add_child(m)
	m.hit = TestHarness.flat_floor(704, 60)   # BT-6: the base terrain step needs the map
	m.is_solid = func(p: Vector2) -> bool: return p.y >= 704.0 or p.x < 0.0 or p.x > 800.0
	m.players = [pl]
	m.spawn_shot = func(n: Node) -> void: stage.add_child(n)
	m.setup(DIR, JSON.parse_string(FileAccess.get_file_as_string(DIR + "/enemy.json")), pl)
	m._ensure_init()
	m.active = true
	m.start_from(pos, face)   # Init: probes registered, P at floor - 70
	m.phase = 9   # keep the picker out of the way

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(_d: float) -> bool:
	f += 1
	for s in sched:
		if s[0] != f:
			continue
		match s[1]:
			"force":
				var e: Array = s[2]
				for c in stage.get_children():
					if c is DraculaRay or c is DraculaCastFireball or c is FinalGuardShot or c is EnemyGergothBeam or c is EnemyGhostChaser:
						c.queue_free()
				_make(Vector2(320, 630), e[1])
				pl.position = Vector2(e[2], 700)
				m._to(e[0])
				m.facing = e[1]
			"snap": _snap(s[2])
			"kill":
				_make(Vector2(320, 630), -1)
				m.hp = 0.0
				m.kill()
			"quit":
				quit()
	return false
