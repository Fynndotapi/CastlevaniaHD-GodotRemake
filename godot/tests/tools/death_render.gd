# Debug render (not headless): godot --path godot --script res://tests/tools/death_render.gd -- <out prefix>
# Death (docs/enemies/death.md): fly, turn, every attack state (4 danmaku, 5 finger snap + ground scythes, 6 ghost trio, 7 vertical slash, 8 charge + slam crescent,
# 9 arc sweep), the ghost phase (11 / 12), both facings, and the death (thrown scythe, cross-fade, 80-row dissolve, wisps) + 5 s after. Each state is forced from the script;
# the arena (100..1100 x 150..700) is drawn as a frame.
extends SceneTree
const STUB := """extends Node2D
var dead := false
func target_point() -> Vector2: return position + Vector2(0, -20.5)
func body_rect() -> Rect2: return Rect2(position + Vector2(-4, -39), Vector2(8, 39))
func _draw() -> void:
	draw_rect(Rect2(-4, -39, 8, 39), Color(0.2, 0.5, 1.0, 0.8))
"""
const DIR := "res://assets/enemies/boss_sgami00"
var f := 0
var m: EnemyDeath
var pl: Node2D
var stage := Node2D.new()
var pre := "user://death"
var sched := []   # [frame, kind, args]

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
	stage.position = Vector2(-40, -110)
	root.add_child(stage)
	var fr := ReferenceRect.new()
	fr.position = Vector2(100, 150)
	fr.size = Vector2(1000, 550)
	fr.border_color = Color(1, 1, 0)
	fr.editor_only = false
	stage.add_child(fr)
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
	pl.position = Vector2(380, 700)
	stage.add_child(pl)
	_make(Vector2(600, 420), 1)
	var t := 20
	# [state, sub, facing, player x, boss pos, snapshot offsets]
	var plan := [
		[EnemyDeath.S_FLY, 0, 1, 380, Vector2(600, 420), [10, 40]],
		[EnemyDeath.S_FLY, 0, -1, 820, Vector2(600, 420), [10, 40]],
		[EnemyDeath.S_TURN, 0, 1, 380, Vector2(600, 420), [10, 25, 40]],
		[EnemyDeath.S_DANMAKU, 1, -1, 380, Vector2(600, 420), [40, 70, 100, 150, 220, 300]],
		[EnemyDeath.S_DANMAKU, 1, 1, 820, Vector2(600, 420), [150, 300]],
		[EnemyDeath.S_PATIN, 0, -1, 380, Vector2(600, 420), [30, 90, 150, 200, 260, 320, 420, 520, 620]],
		[EnemyDeath.S_BOUREI, 0, 1, 820, Vector2(600, 420), [30, 80, 140, 230, 330, 450, 600]],
		[EnemyDeath.S_TATEGIRI, 1, -1, 380, Vector2(600, 420), [10, 25, 40, 60, 75, 85, 110]],
		[EnemyDeath.S_TATEGIRI, 1, 1, 820, Vector2(600, 420), [25, 75, 85]],
		[EnemyDeath.S_OOGAMA, 0, -1, 380, Vector2(700, 600), [20, 60, 90, 130, 170, 210, 240, 270, 300, 330]],
		[EnemyDeath.S_OOGAMA, 0, 1, 820, Vector2(500, 600), [130, 210, 240, 300]],
		[EnemyDeath.S_SWEEP, 0, 1, 380, Vector2(300, 420), [30, 70, 100, 150, 200, 250, 330]],
		[EnemyDeath.S_GHOST, 0, -1, 380, Vector2(600, 420), [30, 80, 150]],
		[EnemyDeath.S_STREAM, 1, 1, 820, Vector2(600, 420), [30, 90, 150, 220]],
	]
	for e in plan:
		sched.append([t, "force", e])
		for o in e[5]:
			sched.append([t + o, "snap", "%s_%d_%d" % [str(e[0]), e[2], o]])
		var last: int = e[5][-1]
		t += last + 60
	sched.append([t, "kill", null])
	for o in [30, 80, 140, 200, 260, 330, 400, 470, 540, 620, 680, 740, 800, 860, 900]:
		sched.append([t + o, "snap", "death_%d" % o])
	sched.append([t + 1100, "quit", null])

func _make(pos: Vector2, face: int) -> void:
	if m != null:
		m.queue_free()
	m = EnemyDeath.new()
	m.position = pos
	m.facing = face
	stage.add_child(m)
	m.is_solid = func(p: Vector2) -> bool: return p.y >= 700.0
	m.players = [pl]
	m.stage_size = Vector2(1200, 800)
	m.spawn_shot = func(n: Node) -> void: stage.add_child(n)
	m.setup(DIR, JSON.parse_string(FileAccess.get_file_as_string(DIR + "/enemy.json")), pl)
	m._ensure_init()
	m.set_arena(Rect2(100, 150, 1000, 550))
	m.bounded = true
	m.phase = 99   # keep the picker out of the way
	m._pick_target()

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
					if c is DeathScythe or c is DeathGroundScythe or c is DeathGhost or c is DeathCrescent:
						c.queue_free()
				_make(e[4], e[2])
				pl.position = Vector2(e[3], 700)
				m._pick_target()
				m.vel = Vector2.ZERO
				m._to(e[0])
				m.sub = e[1]
				m.facing = e[2]
			"snap": _snap(s[2])
			"kill":
				_make(Vector2(600, 420), -1)
				m.hp = 0.0
				m.kill()
			"quit":
				quit()
	return false
