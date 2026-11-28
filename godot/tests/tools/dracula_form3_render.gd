# Debug render (not headless): godot --path godot --script res://tests/tools/dracula_form3_render.gd -- <out prefix>
# Dracula form 3 (docs/enemies/DRA3.md): start fade, idle, claw thrusts, web, strafes, charm, Megiddo, S8, fireballs (+ flame chains), hunting pillars, immunity afterimage, and the
# death + 5 s after. States are forced from the script; floor y = 700. Pass 4 (2026-11-10): web triangle + copies, charm ring of 16 hearts (and its release), S8 ray fan, Megiddo dome,
# Hard S7 six pillars, Hard S9 row + Thor's Hammer bolts, S4 / S5 wing gusts.
extends SceneTree
const STUB := """extends Node2D
var dead := false
var def = {"slide_se2": true, "char_id": 7}
func target_point() -> Vector2: return position + Vector2(0, -20.5)
func body_rect() -> Rect2: return Rect2(position + Vector2(-4, -39), Vector2(8, 39))
func _draw() -> void:
	draw_rect(Rect2(-4, -39, 8, 39), Color(0.2, 0.5, 1.0, 0.8))
"""
const DIR := "res://assets/enemies/boss_dra3"
var f := 0
var m: DraculaForm3
var pl: Node2D
var stage := Node2D.new()
var pre := "user://dracula3"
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
	stage.position = Vector2(100, -150)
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
	_make()
	var t := 20
	var plan := [
		[DraculaForm3.S_START, 520, 1.0, [10, 40, 80]],
		[DraculaForm3.S_IDLE, 520, 1.0, [20]],
		[DraculaForm3.S_CLAWS, 420, 1.0, [10, 30, 60, 100, 160, 220]],
		[DraculaForm3.S_WEB, 520, 1.0, [20, 60, 100, 200, 340, 420]],
		[DraculaForm3.S_STRAFE_R, 520, 1.0, [70, 100, 130, 160]],
		[DraculaForm3.S_STRAFE_L, 520, 1.0, [70, 100, 130, 160]],
		[DraculaForm3.S_CHARM, 520, 1.0, [60, 120, 150, 170, 190, 220, 260, 330]],
		[DraculaForm3.S_MEGIDDO, 520, 1.0, [60, 120, 160, 200, 240, 300, 380]],
		[DraculaForm3.S_MEGIDDO, 520, 0.9, [140, 200, 240, 300]],
		[DraculaForm3.S_S8, 520, 1.0, [100, 200, 260, 300, 330, 380, 440, 520]],
		[DraculaForm3.S_FIRE, 520, 1.0, [90, 130, 170, 220, 280]],
		[DraculaForm3.S_FIRE, 520, 0.9, [90, 120, 140, 170, 200, 230, 260, 280, 330, 380]],
		[DraculaForm3.S_HUNT, 420, 1.0, [150, 300, 420, 520]],
		[DraculaForm3.S_IMMUNE, 520, 1.0, [30, 60, 100]],
	]
	for e in plan:
		sched.append([t, "force", e])
		for o in e[3]:
			sched.append([t + o, "snap", "%s_%d" % [str(e[0]), o]])
		t += int(e[3][-1]) + 60
	sched.append([t, "kill", null])
	for o in [30, 100, 200, 300, 400, 500, 600, 700, 800, 900, 1000, 1100, 1300]:
		sched.append([t + o, "snap", "death_%d" % o])
	sched.append([t + 1400, "quit", null])

func _make() -> void:
	if m != null:
		m.queue_free()
	m = DraculaForm3.new()
	m.position = Vector2(320, 420)
	stage.add_child(m)
	m.is_solid = func(p: Vector2) -> bool: return p.y >= 700.0 or p.x <= 20.0   # floor y = 700, a left wall at x = 20 (the Hard S9 pillar row needs it)
	m.room_at = func(_p: Vector2) -> int: return 1
	m.players = [pl]
	m.spawn_shot = func(n: Node) -> void: stage.add_child(n)
	m.clear_hook = func() -> Array: return []
	m.setup(DIR, JSON.parse_string(FileAccess.get_file_as_string(DIR + "/enemy.json")), pl)
	m._ensure_init()
	m.active = true
	m.visible = true
	m.clock_a = -1e9
	m.clock_b = -1e9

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
					if c is DraculaWeb or c is DraculaCharm or c is DraculaHeart or c is DraculaRayFan or c is DraculaMegiddo or c is DraculaThor or c is DraculaThorHammer or c is DraculaThorSpark or c is ThunderDemonArc or c is DraculaGust or c is DraculaCastFireball or c is FinalGuardShot or c is DraculaPillarCtl or c is DraculaPillarCtl.DraculaPillar:
						c.queue_free()
				_make()
				m.modulate.a = 1.0
				pl.position = Vector2(e[1], 700)
				m.hard = e[2] < 1.0
				m._to(e[0])
			"snap": _snap(s[2])
			"kill":
				_make()
				m.modulate.a = 1.0
				m.hp = 0.0
				m.kill()
			"quit":
				quit()
	return false
