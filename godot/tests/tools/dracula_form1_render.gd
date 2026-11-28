# Debug render (not headless): godot --path godot --script res://tests/tools/dracula_form1_render.gd -- <out prefix>
# Dracula form 1 (docs/enemies/x1dr00.md): intro (talk, wine glass + shards, warp out), warp in, Hellfire, Dark Inferno (+ the HP <= 50 % pillar row), fire pillars (both
# types), both facings, the death (anim 4, morph, glow) + 5 s after. The states are forced from the script; the floor is y = 700.
extends SceneTree
const STUB := """extends Node2D
var dead := false
func target_point() -> Vector2: return position + Vector2(0, -20.5)
func body_rect() -> Rect2: return Rect2(position + Vector2(-4, -39), Vector2(8, 39))
func _draw() -> void:
	draw_rect(Rect2(-4, -39, 8, 39), Color(0.2, 0.5, 1.0, 0.8))
"""
const DIR := "res://assets/enemies/boss_x1dr00"
var f := 0
var m: DraculaForm1
var pl: Node2D
var stage := Node2D.new()
var pre := "user://dracula1"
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
	stage.position = Vector2(-100, -300)
	root.add_child(stage)
	var fl := ColorRect.new()
	fl.color = Color(0.15, 0.12, 0.1)
	fl.size = Vector2(1200, 80)
	fl.position = Vector2(0, 701)
	fl.z_index = -10
	stage.add_child(fl)
	var ce := ColorRect.new()
	ce.color = Color(0.15, 0.12, 0.1)
	ce.size = Vector2(1200, 80)
	ce.position = Vector2(0, 340)
	ce.z_index = -10
	stage.add_child(ce)
	var gs := GDScript.new()
	gs.source_code = STUB
	gs.reload()
	pl = gs.new()
	pl.position = Vector2(380, 700)
	stage.add_child(pl)
	_make(Vector2(600, 640), -1)
	var t := 20
	# [state, sub, facing, player x, hp fraction, snapshot frame offsets]
	var plan := [
		[DraculaForm1.S_INTRO, 1, -1, 520, 1.0, [5, 30]],
		[DraculaForm1.S_INTRO, 1, 1, 700, 1.0, [30, 100, 200]],
		[DraculaForm1.S_INTRO, 3, -1, 520, 1.0, [20, 120, 190, 200, 230, 280, 340, 420, 520]],
		[DraculaForm1.S_WARP_OUT, 0, -1, 380, 1.0, [5, 15, 30, 45, 60, 80]],
		[DraculaForm1.S_WARP_IN, 0, 1, 820, 1.0, [5, 15, 30, 45, 60]],
		[DraculaForm1.S_WAIT, 0, 1, 380, 1.0, [10]],
		[DraculaForm1.S_WAIT, 0, -1, 820, 1.0, [10]],
		[DraculaForm1.S_HELL, 0, -1, 380, 1.0, [20, 60, 90, 110, 130, 160, 200, 250]],
		[DraculaForm1.S_HELL, 0, 1, 820, 1.0, [60, 110, 160, 200, 250]],
		[DraculaForm1.S_DARK, 0, -1, 380, 1.0, [20, 60, 100, 140, 180, 240, 300, 400]],
		[DraculaForm1.S_DARK, 0, 1, 820, 0.4, [60, 100, 140, 200, 240, 300, 400, 500]],
		[DraculaForm1.S_PILLAR, 0, -1, 380, 1.0, [30, 60, 90, 130, 170, 230, 330, 450]],
		[DraculaForm1.S_PILLAR, 0, 1, 820, 1.0, [60, 90, 130, 170, 230, 330, 450]],
	]
	for e in plan:
		sched.append([t, "force", e])
		for o in e[5]:
			sched.append([t + o, "snap", "%s_%d_%d_%d" % [str(e[0]), e[1], e[2], o]])
		t += int(e[5][-1]) + 60
	sched.append([t, "kill", null])
	for o in [30, 100, 160, 220, 280, 340, 400, 460, 520, 580, 640, 700, 760, 820, 900, 1000, 1100, 1300]:
		sched.append([t + o, "snap", "death_%d" % o])
	sched.append([t + 1500, "kill_r", null])   # the morph facing right (flipped parts, screen-ordered grid columns: RE pass 8)
	for o in [100, 220, 340, 460]:
		sched.append([t + 1500 + o, "snap", "deathR_%d" % o])
	sched.append([t + 2100, "quit", null])

func _make(pos: Vector2, face: int) -> void:
	if m != null:
		m.queue_free()
	m = DraculaForm1.new()
	m.position = pos
	m.facing = face
	stage.add_child(m)
	m.is_solid = func(p: Vector2) -> bool: return p.y >= 700.0 or (p.y >= 340.0 and p.y < 420.0)
	m.players = [pl]
	m.spawn_shot = func(n: Node) -> void: stage.add_child(n)
	m.setup(DIR, JSON.parse_string(FileAccess.get_file_as_string(DIR + "/enemy.json")), pl)
	m._ensure_init()
	m.active = true
	m.warp_pts = [pos + Vector2(-216, 0), pos + Vector2(-108, 0), pos, pos + Vector2(108, 0), pos + Vector2(216, 0)]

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
					if c is DraculaHellfire or c is DraculaHellfire.DraculaFireball or c is DraculaPillarCtl or c is DraculaPillarCtl.DraculaPillar or c is DraculaDarkInferno:
						c.queue_free()
				_make(Vector2(600, 627), e[2])
				pl.position = Vector2(e[3], 700)
				m.hp = m.max_hp * float(e[4])
				m._set_alpha(255.0 if e[0] != DraculaForm1.S_WARP_IN else 0.0)
				m._to(e[0])
				m.sub = e[1]
				m.facing = e[2]
			"snap": _snap(s[2])
			"kill":
				_make(Vector2(600, 627), -1)
				m.hp = 0.0
				m.kill()
			"kill_r":
				_make(Vector2(600, 627), 1)
				m.hp = 0.0
				m.kill()
			"quit":
				quit()
	return false
